import 'dart:math' as math;

import '../models/domain_models.dart';

class SearchHit {
  final FoodItem food;
  final double score;
  final List<List<int>> highlightRanges;
  final String matchedVia;

  const SearchHit({
    required this.food,
    required this.score,
    required this.highlightRanges,
    required this.matchedVia,
  });
}

class FoodSearchResult {
  final List<SearchHit> results;
  final String? didYouMean;
  final bool fallbackAllCategories;
  final int totalMatches;

  const FoodSearchResult({
    required this.results,
    this.didYouMean,
    required this.fallbackAllCategories,
    required this.totalMatches,
  });
}

class _IndexedFood {
  final FoodItem raw;
  final String titleCore;
  final List<String> titleCoreTokens;
  final List<String> qualifierTokens;
  final List<String> aliasTokens;
  final List<String> attrTokens;
  final Set<String> allTokenSet;
  final List<String> aliasPhrases;
  final double proteinDensity;

  const _IndexedFood({
    required this.raw,
    required this.titleCore,
    required this.titleCoreTokens,
    required this.qualifierTokens,
    required this.aliasTokens,
    required this.attrTokens,
    required this.allTokenSet,
    required this.aliasPhrases,
    required this.proteinDensity,
  });
}

class FoodSearchEngine {
  static const Set<String> _massNouns = {
    'oats', 'peas', 'hummus', 'chips', 'fries', 'noodles', 'beans', 'lentils',
    'sprouts', 'greens', 'poha', 'samosa', 'dosa', 'idli', 'vada', 'upma',
    'halwa', 'raita', 'chana', 'masala', 'rice', 'curd', 'milk', 'cheese',
    'eggs', 'almonds', 'cashews', 'walnuts', 'raisins', 'dates', 'cornflakes',
  };

  static const Map<String, List<String>> _builtinTokenSynonyms = {
    'dahi': ['curd', 'yogurt'],
    'thayir': ['curd', 'yogurt'],
    'bhindi': ['okra', 'ladies finger'],
    'vendakkai': ['okra', 'ladies finger'],
    'baingan': ['brinjal', 'eggplant'],
    'chole': ['chana', 'chickpea'],
    'phulka': ['roti', 'chapati'],
    'chapathi': ['chapati', 'roti'],
    'sadam': ['rice'],
    'chawal': ['rice'],
    'kozhi': ['chicken'],
    'murgh': ['chicken'],
    'daal': ['dal', 'lentil'],
    'gosht': ['mutton'],
    'anda': ['egg'],
    'muttai': ['egg'],
    'paneer': ['cottage cheese'],
  };

  static final RegExp _nonAlnumRe = RegExp(r'[^a-z0-9\s]+');
  static final RegExp _alnumSplitRe = RegExp(r'(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])');
  static final RegExp _parenRe = RegExp(r'\(([^)]+)\)');
  static final RegExp _multiSpaceRe = RegExp(r'\s+');
  static final RegExp _biryaniEndRe = RegExp(r'b[iy]?r[iy]+a?n([iy]+)$');
  static final RegExp _biryanStemRe = RegExp(r'b[iy]?r[iy]+a?n$');
  static final RegExp _yaPlusRe = RegExp(r'ya+');
  static final RegExp _consecutiveDupRe = RegExp(r'(.)\1+');
  static final RegExp _stripNonAlnumRe = RegExp(r'[^a-z0-9]');
  static final RegExp _vowelsRe = RegExp(r'[aeiouy]');
  static final RegExp _wordTokenRe = RegExp(r'[a-z0-9]+');

  final List<_IndexedFood> _docs = [];
  final Map<String, List<String>> _dishSynonyms = {};
  final Map<String, List<String>> _tokenSynonyms = {};
  final Map<String, double> _behavioralBoost = {};
  final Map<String, double> _idf = {};
  final Map<String, double> _avgLen = {'core': 1.0, 'alias': 1.0, 'qual': 1.0, 'attr': 1.0};

  FoodSearchEngine({
    required Iterable<FoodItem> foods,
    Iterable<FoodSynonymItem> synonyms = const [],
    Iterable<NutritionLogEntry> nutritionLogs = const [],
    DateTime? referenceDate,
  }) {
    for (final e in _builtinTokenSynonyms.entries) {
      _tokenSynonyms[e.key] = List<String>.from(e.value);
    }

    final aliasByTarget = <String, List<String>>{};
    for (final syn in synonyms) {
      final term = normalizeText(syn.synonymTerm);
      final target = syn.targetCanonical.trim();
      final scope = syn.scope.trim().toUpperCase();
      if (term.isEmpty || target.isEmpty) continue;
      if (scope == 'DISH_ID') {
        _dishSynonyms.putIfAbsent(target, () => []).add(term);
        aliasByTarget.putIfAbsent(target, () => []).add(term);
      } else {
        _tokenSynonyms.putIfAbsent(term, () => []).add(normalizeText(target));
        for (final tok in tokenize(term)) {
          _tokenSynonyms.putIfAbsent(tok, () => []).add(normalizeText(target));
        }
      }
    }

    final dfCounts = <String, int>{};
    int sumCore = 0, sumAlias = 0, sumQual = 0, sumAttr = 0;

    for (final f in foods) {
      final quals = <String>[];
      for (final m in _parenRe.allMatches(f.foodName)) {
        quals.addAll(tokenize(m.group(1) ?? ''));
      }
      final coreStr = f.foodName.replaceAll(_parenRe, ' ').trim();
      final coreTokens = tokenize(coreStr);

      final aliasPhrases = <String>[
        ...?aliasByTarget[f.foodId],
        ...?aliasByTarget[f.foodName],
      ];
      final aliasTokens = <String>[];
      for (final ap in aliasPhrases) {
        aliasTokens.addAll(tokenize(ap));
      }

      final attrTokens = <String>[
        ...tokenize(f.categoryTag),
        ...tokenize(f.prepTag),
        ...tokenize(f.state ?? ''),
      ];
      final tokSet = <String>{...coreTokens, ...aliasTokens, ...quals, ...attrTokens};
      for (final t in tokSet) {
        dfCounts[t] = (dfCounts[t] ?? 0) + 1;
      }

      sumCore += math.max(1, coreTokens.length);
      sumAlias += math.max(1, aliasTokens.length);
      sumQual += math.max(1, quals.length);
      sumAttr += math.max(1, attrTokens.length);

      final pDensity = f.caloriesKcal > 0 ? (f.proteinG / f.caloriesKcal) : f.proteinG;

      _docs.add(_IndexedFood(
        raw: f,
        titleCore: normalizeText(coreStr),
        titleCoreTokens: coreTokens,
        qualifierTokens: quals,
        aliasTokens: aliasTokens,
        attrTokens: attrTokens,
        allTokenSet: tokSet,
        aliasPhrases: aliasPhrases,
        proteinDensity: pDensity,
      ));
    }

    final nDocs = math.max(1, _docs.length);
    _avgLen['core'] = math.max(1.0, sumCore / nDocs);
    _avgLen['alias'] = math.max(1.0, sumAlias / nDocs);
    _avgLen['qual'] = math.max(1.0, sumQual / nDocs);
    _avgLen['attr'] = math.max(1.0, sumAttr / nDocs);

    for (final entry in dfCounts.entries) {
      _idf[entry.key] = math.log(1.0 + (nDocs - entry.value + 0.5) / (entry.value + 0.5));
    }

    updateBehavioralHistory(nutritionLogs, referenceDate: referenceDate);
  }

  void updateBehavioralHistory(
    Iterable<NutritionLogEntry> logs, {
    DateTime? referenceDate,
  }) {
    _behavioralBoost.clear();
    final ref = referenceDate ?? DateTime.now();
    final scores = <String, double>{};
    for (final log in logs) {
      final dt = DateTime.tryParse(log.logDate) ?? ref;
      final ageDays = math.max(0, ref.difference(dt).inDays);
      final decay = math.pow(0.5, ageDays / 30.0);
      scores[log.foodId] = (scores[log.foodId] ?? 0.0) + (15.0 * decay);
    }
    for (final e in scores.entries) {
      _behavioralBoost[e.key] = math.min(60.0, e.value);
    }
  }

  static String normalizeText(String text) {
    var s = text.toLowerCase().replaceAll("'", '').replaceAll('\u2019', '');
    s = s.replaceAll(_nonAlnumRe, ' ');
    s = s.replaceAll(_alnumSplitRe, ' ');
    return s.trim().replaceAll(_multiSpaceRe, ' ');
  }

  static String singularize(String token) {
    if (token.length <= 3 || _massNouns.contains(token)) return token;
    if (token.endsWith('ies') && token.length > 4) {
      return '${token.substring(0, token.length - 3)}y';
    }
    for (final suf in const ['ches', 'shes', 'xes', 'zes', 'sses']) {
      if (token.endsWith(suf) && token.length > suf.length + 1) {
        return token.substring(0, token.length - 2);
      }
    }
    if (token.endsWith('s') && !token.endsWith('ss')) {
      return token.substring(0, token.length - 1);
    }
    return token;
  }

  static List<String> tokenize(String text) {
    final norm = normalizeText(text);
    if (norm.isEmpty) return const [];
    return norm.split(' ').where((t) => t.isNotEmpty).map(singularize).toList();
  }

  static String phoneticFold(String token) {
    var t = singularize(token.toLowerCase());
    if (t.isEmpty) return '';
    t = t.replaceAll(_biryaniEndRe, 'biryani');
    t = t.replaceAll(_biryanStemRe, 'biryan');
    const replacements = [
      ('chh', 'ch'), ('bh', 'b'), ('dh', 'd'), ('gh', 'g'), ('kh', 'k'),
      ('ph', 'f'), ('th', 't'), ('zh', 'z'), ('sh', 's'), ('q', 'k'), ('w', 'v'),
      ('aa', 'a'), ('ee', 'i'), ('ii', 'i'), ('ei', 'i'), ('ie', 'i'),
      ('oo', 'u'), ('uu', 'u'), ('iy', 'y'),
    ];
    for (final (src, dst) in replacements) {
      t = t.replaceAll(src, dst);
    }
    t = t.replaceAll(_yaPlusRe, 'ya');
    t = t.replaceAllMapped(_consecutiveDupRe, (m) => m.group(1)!);
    if (t.length > 3) {
      t = t[0] + t.substring(1, t.length - 1).replaceAll('e', 'i') + t[t.length - 1];
    }
    return t;
  }

  static String consonantSkeleton(String token) {
    final t = token.toLowerCase().replaceAll(_stripNonAlnumRe, '').replaceAll('ck', 'k');
    if (t.isEmpty) return '';
    final head = t[0];
    final rest = t.substring(1).replaceAll(_vowelsRe, '');
    return (head + rest).replaceAllMapped(_consecutiveDupRe, (m) => m.group(1)!);
  }

  static int damerauLevenshteinOsa(String a, String b) {
    final la = a.length;
    final lb = b.length;
    if (la == 0) return lb;
    if (lb == 0) return la;
    final dp = List.generate(la + 1, (_) => List<int>.filled(lb + 1, 0));
    for (int i = 0; i <= la; i++) {
      dp[i][0] = i;
    }
    for (int j = 0; j <= lb; j++) {
      dp[0][j] = j;
    }
    for (int i = 1; i <= la; i++) {
      for (int j = 1; j <= lb; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        var val = math.min(dp[i - 1][j] + 1, math.min(dp[i][j - 1] + 1, dp[i - 1][j - 1] + cost));
        if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
          val = math.min(val, dp[i - 2][j - 2] + 1);
        }
        dp[i][j] = val;
      }
    }
    return dp[la][lb];
  }

  static int _editTolerance(int len) {
    if (len <= 2) return 0;
    if (len <= 5) return 1;
    if (len <= 10) return 2;
    return 3;
  }

  static (double, bool) matchToken5Layer(String qTok, String docTok) {
    if (qTok.isEmpty || docTok.isEmpty) return (0.0, false);
    if (qTok == docTok) return (1.0, false);
    if (docTok.startsWith(qTok)) return (0.90, false);

    final pq = phoneticFold(qTok);
    final pd = phoneticFold(docTok);
    if (pq.isNotEmpty && pd.isNotEmpty) {
      if (pq == pd) return (0.88, true);
      if (pd.startsWith(pq)) return (0.86, true);
    }

    final l = qTok.length;
    final tau = _editTolerance(l);

    double skeletonScore = 0.0;
    if (l >= 3 && docTok.length >= l) {
      final skQ = consonantSkeleton(qTok);
      final skD = consonantSkeleton(docTok);
      if (skQ.length >= 2) {
        if (skD == skQ) {
          skeletonScore = 0.85;
        } else if (skD.startsWith(skQ)) {
          skeletonScore = 0.80;
        }
      }
    }

    double dlScore = 0.0;
    if (tau > 0 && docTok.length >= math.max(2, l - 1)) {
      final firstOk = (qTok[0] == docTok[0]) || (docTok.length > 1 && qTok[0] == docTok[1]);
      if (firstOk) {
        int bestD = 999;
        String bestSlice = '';
        for (final k in [l - 1, l, l + 1]) {
          if (k >= 1 && k <= docTok.length) {
            final sl = docTok.substring(0, k);
            final d = damerauLevenshteinOsa(qTok, sl);
            if (d < bestD) {
              bestD = d;
              bestSlice = sl;
            }
          }
        }
        var effTau = bestSlice.isNotEmpty ? math.min(tau, _editTolerance(bestSlice.length)) : tau;
        if (bestD > effTau && pq.isNotEmpty && pd.isNotEmpty && pd.length >= math.max(2, pq.length - 1)) {
          for (final k in [pq.length - 1, pq.length, pq.length + 1]) {
            if (k >= 1 && k <= pd.length) {
              final sl = pd.substring(0, k);
              final d = damerauLevenshteinOsa(pq, sl);
              if (d < bestD) {
                bestD = d;
                bestSlice = sl;
                effTau = math.min(_editTolerance(pq.length), _editTolerance(sl.length));
              }
            }
          }
        }
        if (bestD <= effTau) {
          final qChars = (qTok.split('')..sort()).join();
          final sChars = (bestSlice.split('')..sort()).join();
          if (bestD == 1 && qChars == sChars) {
            dlScore = 0.84;
          } else if (bestD == 1) {
            dlScore = 0.72;
          } else {
            dlScore = math.max(0.60, 0.72 - 0.06 * (bestD - 1));
          }
        }
      }
    }

    final bestFuzzy = math.max(skeletonScore, dlScore);
    if (bestFuzzy > 0.0) return (bestFuzzy, true);

    if (l >= 3 && docTok[0] == qTok[0]) {
      int qi = 0;
      for (int di = 0; di < docTok.length; di++) {
        if (docTok[di] == qTok[qi]) {
          qi++;
          if (qi == l) {
            if (di + 1 <= l + 3) return (0.68, true);
            break;
          }
        }
      }
    }

    return (0.0, false);
  }

  static List<List<int>> _computeHighlightRanges(
    String foodName,
    Set<String> matchedDocTokens,
    List<String> rawQueryTokens,
  ) {
    final ranges = <List<int>>[];
    final lower = foodName.toLowerCase();
    for (final m in _wordTokenRe.allMatches(lower)) {
      final word = m.group(0)!;
      final sword = singularize(word);
      bool matched = matchedDocTokens.contains(word) || matchedDocTokens.contains(sword);
      if (!matched) {
        for (final qt in rawQueryTokens) {
          final (sc, _) = matchToken5Layer(qt, sword);
          if (sc >= 0.68) {
            matched = true;
            break;
          }
        }
      }
      if (matched) ranges.add([m.start, m.end]);
    }
    return ranges;
  }

  FoodSearchResult search({
    String query = '',
    String? state,
    String? category,
    String sortBy = 'relevance',
    int limit = 25,
  }) {
    final normQ = normalizeText(query);
    final qTokens = tokenize(query);

    bool matchesFilters(_IndexedFood doc, String? catFilter) {
      if (state != null && state.toUpperCase() != 'ALL') {
        final st = state.toUpperCase();
        if (st == 'COOKED' && !doc.raw.prepTag.contains('COOKED')) return false;
        if (st == 'RAW' && !doc.raw.prepTag.contains('RAW')) return false;
      }
      if (catFilter != null && catFilter.toLowerCase() != 'all') {
        if (doc.raw.categoryTag.toLowerCase() != catFilter.toLowerCase()) return false;
      }
      return true;
    }

    if (qTokens.isEmpty) {
      var candidates = _docs.where((d) => matchesFilters(d, category)).toList();
      var fallback = false;
      if (candidates.isEmpty && category != null && category.toLowerCase() != 'all') {
        candidates = _docs.where((d) => matchesFilters(d, null)).toList();
        fallback = true;
      }

      candidates.sort((a, b) {
        final ba = _behavioralBoost[a.raw.foodId] ?? 0.0;
        final bb = _behavioralBoost[b.raw.foodId] ?? 0.0;
        if (ba != bb) return bb.compareTo(ba);
        if (sortBy == 'protein_density' && a.proteinDensity != b.proteinDensity) {
          return b.proteinDensity.compareTo(a.proteinDensity);
        }
        final va = (a.raw.verificationStatus == 'VERIFIED' || a.raw.verificationStatus == 'VERIFIED_REF') ? 1 : 0;
        final vb = (b.raw.verificationStatus == 'VERIFIED' || b.raw.verificationStatus == 'VERIFIED_REF') ? 1 : 0;
        if (va != vb) return vb.compareTo(va);
        return a.raw.foodName.compareTo(b.raw.foodName);
      });

      final hits = candidates.take(limit).map((d) {
        final boost = _behavioralBoost[d.raw.foodId] ?? 0.0;
        return SearchHit(
          food: d.raw,
          score: boost,
          highlightRanges: const [],
          matchedVia: boost > 0 ? 'frequent' : 'popular',
        );
      }).toList();

      return FoodSearchResult(
        results: hits,
        didYouMean: null,
        fallbackAllCategories: fallback,
        totalMatches: candidates.length,
      );
    }

    // Expand synonyms
    final weightedTokens = <({String token, double weight})>[
      for (final t in qTokens) (token: t, weight: 1.0),
    ];
    final seenToks = qTokens.toSet();
    final dishTargetIds = <String>{};

    for (final e in _dishSynonyms.entries) {
      for (final p in e.value) {
        if (p == normQ || (p.startsWith(normQ) && normQ.length >= 4)) {
          dishTargetIds.add(e.key);
        }
      }
    }
    for (final t in qTokens) {
      for (final syn in _tokenSynonyms[t] ?? const <String>[]) {
        for (final st in tokenize(syn)) {
          if (seenToks.add(st)) {
            weightedTokens.add((token: st, weight: 0.92));
          }
        }
      }
    }

    (List<SearchHit>, String?) runPass(String? catFilter) {
      final scored = <({
        double score,
        double tieVal,
        _IndexedFood doc,
        Set<String> matchedToks,
        String? suggestion,
        String via,
      })>[];
      final maxMissing = qTokens.length ~/ 2;

      for (final doc in _docs) {
        if (!matchesFilters(doc, catFilter)) continue;

        double score = 0.0;
        int matchedOrig = 0;
        final matchedDocTokens = <String>{};
        final fuzzySuggestionTokens = <String>[];
        bool anyFuzzy = false;

        if (doc.titleCore == normQ) {
          score += 1000.0;
        } else if (dishTargetIds.contains(doc.raw.foodId) ||
            doc.aliasPhrases.any((ap) => ap == normQ)) {
          score += 940.0;
        } else if (doc.titleCore.startsWith(normQ)) {
          final extra = math.max(0, doc.titleCoreTokens.length - qTokens.length);
          score += 860.0 - (5.0 * extra);
        } else if (doc.titleCore.contains(normQ)) {
          final extra = math.max(0, doc.titleCoreTokens.length - qTokens.length);
          score += 680.0 - (5.0 * extra);
        }

        final origPositions = <int>[];
        double minTokScore = 1.0;
        final tokQualityMap = <String, double>{};

        for (final qt in qTokens) {
          double bestTokScore = 0.0;
          String bestDocTok = '';
          bool bestFuzzy = false;
          for (final dt in doc.allTokenSet) {
            final (s, wasF) = matchToken5Layer(qt, dt);
            if (s > bestTokScore) {
              bestTokScore = s;
              bestDocTok = dt;
              bestFuzzy = wasF;
            }
          }
          if (bestTokScore > 0.0) {
            matchedOrig++;
            minTokScore = math.min(minTokScore, bestTokScore);
            matchedDocTokens.add(bestDocTok);
            tokQualityMap[bestDocTok] = math.max(tokQualityMap[bestDocTok] ?? 0.0, bestTokScore);
            if (bestFuzzy) {
              anyFuzzy = true;
              fuzzySuggestionTokens.add(bestDocTok);
            } else {
              fuzzySuggestionTokens.add(qt);
            }
            final pos = doc.titleCoreTokens.indexOf(bestDocTok);
            if (pos >= 0) {
              origPositions.add(pos);
              score += 40.0 * bestTokScore;
            }
            score += 240.0 * bestTokScore;
          } else {
            score -= 180.0;
          }
        }

        int synMatched = 0;
        for (final wt in weightedTokens) {
          if (wt.weight >= 1.0) continue;
          for (final dt in doc.allTokenSet) {
            final (s, _) = matchToken5Layer(wt.token, dt);
            if (s >= 0.85) {
              score += 140.0 * wt.weight * s;
              matchedDocTokens.add(dt);
              synMatched++;
              break;
            }
          }
        }

        final missingCount = qTokens.length - matchedOrig - math.min(qTokens.length - matchedOrig, synMatched);
        if (missingCount > maxMissing && !dishTargetIds.contains(doc.raw.foodId)) continue;
        if (matchedOrig == 0 && synMatched == 0 && !dishTargetIds.contains(doc.raw.foodId)) continue;

        if (matchedOrig == qTokens.length) {
          final extra = math.max(0, doc.titleCoreTokens.length - qTokens.length);
          score += (420.0 * minTokScore) - (5.0 * extra);
          bool inOrder = origPositions.length >= 2;
          for (int i = 0; i < origPositions.length - 1; i++) {
            if (origPositions[i] > origPositions[i + 1]) {
              inOrder = false;
              break;
            }
          }
          if (inOrder) {
            score += 35.0;
            for (int i = 0; i < origPositions.length - 1; i++) {
              if (origPositions[i + 1] == origPositions[i] + 1) score += 25.0;
            }
          }
        }

        const k1 = 1.2;
        const b = 0.75;
        double bm25f = 0.0;
        for (final tok in matchedDocTokens) {
          final idf = _idf[tok] ?? 1.0;
          final qw = math.pow(tokQualityMap[tok] ?? 0.85, 2).toDouble();
          final coreCount = doc.titleCoreTokens.where((t) => t == tok).length;
          final aliasCount = doc.aliasTokens.where((t) => t == tok).length;
          final qualCount = doc.qualifierTokens.where((t) => t == tok).length;
          final attrCount = doc.attrTokens.where((t) => t == tok).length;

          final tfWeighted = 3.0 * (coreCount / (1.0 - b + b * math.max(1, doc.titleCoreTokens.length) / _avgLen['core']!)) +
              2.4 * (aliasCount / (1.0 - b + b * math.max(1, doc.aliasTokens.length) / _avgLen['alias']!)) +
              1.6 * (qualCount / (1.0 - b + b * math.max(1, doc.qualifierTokens.length) / _avgLen['qual']!)) +
              1.0 * (attrCount / (1.0 - b + b * math.max(1, doc.attrTokens.length) / _avgLen['attr']!));
          if (tfWeighted > 0) {
            bm25f += qw * idf * ((tfWeighted * (k1 + 1.0)) / (tfWeighted + k1));
          }
        }
        score += bm25f * 8.0;
        score += _behavioralBoost[doc.raw.foodId] ?? 0.0;
        if (doc.raw.verificationStatus == 'VERIFIED' || doc.raw.verificationStatus == 'VERIFIED_REF') {
          score += 6.0;
        }

        if (score < 240.0) continue;

        final sug = (anyFuzzy && fuzzySuggestionTokens.length == qTokens.length)
            ? fuzzySuggestionTokens.join(' ')
            : null;
        final via = dishTargetIds.contains(doc.raw.foodId)
            ? 'synonym'
            : (anyFuzzy ? 'fuzzy' : 'exact');
        scored.add((
          score: score,
          tieVal: sortBy == 'protein_density' ? doc.proteinDensity : 0.0,
          doc: doc,
          matchedToks: matchedDocTokens,
          suggestion: sug,
          via: via,
        ));
      }

      scored.sort((a, b) {
        if (a.score != b.score) return b.score.compareTo(a.score);
        if (a.tieVal != b.tieVal) return b.tieVal.compareTo(a.tieVal);
        if (a.doc.raw.foodName.length != b.doc.raw.foodName.length) {
          return a.doc.raw.foodName.length.compareTo(b.doc.raw.foodName.length);
        }
        return a.doc.raw.foodName.compareTo(b.doc.raw.foodName);
      });

      String? dym;
      if (scored.isNotEmpty && scored.first.suggestion != null) {
        if (normalizeText(scored.first.suggestion!) != normQ) {
          dym = scored.first.suggestion;
        }
      }

      final hits = scored.take(limit).map((s) {
        return SearchHit(
          food: s.doc.raw,
          score: double.parse(s.score.toStringAsFixed(2)),
          highlightRanges: _computeHighlightRanges(s.doc.raw.foodName, s.matchedToks, qTokens),
          matchedVia: s.via,
        );
      }).toList();

      return (hits, dym);
    }

    var (hits, dym) = runPass(category);
    var fallback = false;
    if (hits.isEmpty && category != null && category.toLowerCase() != 'all') {
      final fb = runPass(null);
      hits = fb.$1;
      dym = fb.$2;
      fallback = hits.isNotEmpty;
    }

    return FoodSearchResult(
      results: hits,
      didYouMean: dym,
      fallbackAllCategories: fallback,
      totalMatches: hits.length,
    );
  }
}
