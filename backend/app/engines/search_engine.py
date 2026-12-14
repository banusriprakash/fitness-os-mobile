"""Multi-stage prefix-fuzzy + Indic phonetic + BM25F FoodSearchEngine.

Implements specs/06_scripts_and_ui.md.
"""

from __future__ import annotations

import math
import re
from dataclasses import dataclass, field
from datetime import date, datetime
from typing import Any, Iterable, Mapping

MASS_NOUNS: frozenset[str] = frozenset({
    "oats", "peas", "hummus", "chips", "fries", "noodles", "beans", "lentils",
    "sprouts", "greens", "poha", "samosa", "dosa", "idli", "vada", "upma",
    "halwa", "raita", "chana", "masala", "rice", "curd", "milk", "cheese",
    "eggs", "almonds", "cashews", "walnuts", "raisins", "dates", "cornflakes",
})

BUILTIN_TOKEN_SYNONYMS: dict[str, list[str]] = {
    "dahi": ["curd", "yogurt"],
    "thayir": ["curd", "yogurt"],
    "bhindi": ["okra", "ladies finger"],
    "vendakkai": ["okra", "ladies finger"],
    "baingan": ["brinjal", "eggplant"],
    "chole": ["chana", "chickpea"],
    "phulka": ["roti", "chapati"],
    "chapathi": ["chapati", "roti"],
    "sadam": ["rice"],
    "chawal": ["rice"],
    "kozhi": ["chicken"],
    "murgh": ["chicken"],
    "daal": ["dal", "lentil"],
    "gosht": ["mutton"],
    "anda": ["egg"],
    "muttai": ["egg"],
    "paneer": ["cottage cheese"],
}

NON_ALNUM_RE = re.compile(r"[^a-z0-9\s]+")
ALNUM_SPLIT_RE = re.compile(r"(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])")
PAREN_RE = re.compile(r"\(([^)]+)\)")


def normalize_text(text: str) -> str:
    s = (text or "").lower().replace("'", "").replace("\u2019", "")
    s = NON_ALNUM_RE.sub(" ", s)
    s = ALNUM_SPLIT_RE.sub(" ", s)
    return " ".join(s.split())


def singularize(token: str) -> str:
    if len(token) <= 3 or token in MASS_NOUNS:
        return token
    if token.endswith("ies") and len(token) > 4:
        return token[:-3] + "y"
    for suffix in ("ches", "shes", "xes", "zes", "sses"):
        if token.endswith(suffix) and len(token) > len(suffix) + 1:
            return token[:-2]
    if token.endswith("s") and not token.endswith("ss"):
        return token[:-1]
    return token


def tokenize(text: str) -> list[str]:
    norm = normalize_text(text)
    if not norm:
        return []
    return [singularize(t) for t in norm.split() if t]


def phonetic_fold(token: str) -> str:
    """Indic phonetic folding (Flipkart pattern)."""
    t = singularize(token.lower())
    if not t:
        return ""
    # Biryani / briyani / briyan clusters (preserve prefix relationship)
    t = re.sub(r"b[iy]?r[iy]+a?n([iy]+)$", "biryani", t)
    t = re.sub(r"b[iy]?r[iy]+a?n$", "biryan", t)
    # Aspirated consonants
    for src, dst in (
        ("chh", "ch"),
        ("bh", "b"),
        ("dh", "d"),
        ("gh", "g"),
        ("kh", "k"),
        ("ph", "f"),
        ("th", "t"),
        ("zh", "z"),
        ("sh", "s"),
        ("q", "k"),
        ("w", "v"),
    ):
        t = t.replace(src, dst)
    # Vowel length drift
    for src, dst in (
        ("aa", "a"),
        ("ee", "i"),
        ("ii", "i"),
        ("ei", "i"),
        ("ie", "i"),
        ("oo", "u"),
        ("uu", "u"),
        ("iy", "y"),
    ):
        t = t.replace(src, dst)
    t = re.sub(r"ya+", "ya", t)
    # Collapse consecutive duplicates (nn -> n, tt -> t, etc.)
    t = re.sub(r"(.)\1+", r"\1", t)
    # Medial e -> i for length > 3
    if len(t) > 3:
        t = t[0] + t[1:-1].replace("e", "i") + t[-1]
    return t


def consonant_skeleton(token: str) -> str:
    """Retain first char, strip vowels from remainder, collapse duplicate consonants."""
    t = re.sub(r"[^a-z0-9]", "", token.lower()).replace("ck", "k")
    if not t:
        return ""
    head = t[0]
    rest = "".join(ch for ch in t[1:] if ch not in "aeiouy")
    combined = head + rest
    return re.sub(r"(.)\1+", r"\1", combined)


def damerau_levenshtein_osa(a: str, b: str) -> int:
    """Optimal String Alignment distance (adjacent transpositions cost 1)."""
    la, lb = len(a), len(b)
    if la == 0:
        return lb
    if lb == 0:
        return la
    dp = [[0] * (lb + 1) for _ in range(la + 1)]
    for i in range(la + 1):
        dp[i][0] = i
    for j in range(lb + 1):
        dp[0][j] = j
    for i in range(1, la + 1):
        for j in range(1, lb + 1):
            cost = 0 if a[i - 1] == b[j - 1] else 1
            val = min(
                dp[i - 1][j] + 1,
                dp[i][j - 1] + 1,
                dp[i - 1][j - 1] + cost,
            )
            if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
                val = min(val, dp[i - 2][j - 2] + 1)
            dp[i][j] = val
    return dp[la][lb]


def edit_tolerance(length: int) -> int:
    if length <= 2:
        return 0
    if length <= 5:
        return 1
    if length <= 10:
        return 2
    return 3


def match_token_5layer(q_tok: str, doc_tok: str) -> tuple[float, bool]:
    """5-layer universal token matcher. Returns (score, was_fuzzy_corrected)."""
    if not q_tok or not doc_tok:
        return 0.0, False

    # Layer 0: Exact
    if q_tok == doc_tok:
        return 1.0, False

    # Layer 1: Prefix
    if doc_tok.startswith(q_tok):
        return 0.90, False

    # Layer 2: Phonetic Prefix / Exact
    pq = phonetic_fold(q_tok)
    pd = phonetic_fold(doc_tok)
    if pq and pd:
        if pq == pd:
            return 0.88, True
        if pd.startswith(pq):
            return 0.86, True

    L = len(q_tok)
    tau = edit_tolerance(L)

    # Layer 4 (checked before substitution): Consonant Skeleton ("Chkn" -> Chicken, "Pnr" -> Paneer)
    skeleton_score = 0.0
    if L >= 3 and len(doc_tok) >= L:
        sk_q = consonant_skeleton(q_tok)
        sk_d = consonant_skeleton(doc_tok)
        if len(sk_q) >= 2:
            if sk_d == sk_q:
                skeleton_score = 0.85
            elif sk_d.startswith(sk_q):
                skeleton_score = 0.80

    # Layer 3: Prefix Damerau-Levenshtein (checks prefix slices L-1, L, L+1)
    dl_score = 0.0
    if tau > 0 and len(doc_tok) >= max(2, L - 1):
        first_ok = (q_tok[0] == doc_tok[0]) or (len(doc_tok) > 1 and q_tok[0] == doc_tok[1])
        if first_ok:
            best_d = 999
            best_slice = ""
            for k in (L - 1, L, L + 1):
                if 1 <= k <= len(doc_tok):
                    sl = doc_tok[:k]
                    d = damerau_levenshtein_osa(q_tok, sl)
                    if d < best_d:
                        best_d = d
                        best_slice = sl
            eff_tau = min(tau, edit_tolerance(len(best_slice))) if best_slice else tau
            # Also compare phonetic forms if raw didn't match closely
            if best_d > eff_tau and pq and pd and len(pd) >= max(2, len(pq) - 1):
                for k in (len(pq) - 1, len(pq), len(pq) + 1):
                    if 1 <= k <= len(pd):
                        sl = pd[:k]
                        d = damerau_levenshtein_osa(pq, sl)
                        if d < best_d:
                            best_d = d
                            best_slice = sl
                            eff_tau = min(edit_tolerance(len(pq)), edit_tolerance(len(sl)))
            if best_d <= eff_tau:
                if best_d == 1 and sorted(q_tok) == sorted(best_slice):
                    dl_score = 0.84  # Transposition bonus
                elif best_d == 1:
                    dl_score = 0.72
                else:
                    dl_score = max(0.60, 0.72 - 0.06 * (best_d - 1))

    best_fuzzy_score = max(skeleton_score, dl_score)
    if best_fuzzy_score > 0.0:
        return best_fuzzy_score, True

    # Layer 5: Ordered Subsequence Fallback
    if L >= 3 and doc_tok[0] == q_tok[0]:
        qi = 0
        for di, ch in enumerate(doc_tok):
            if ch == q_tok[qi]:
                qi += 1
                if qi == L:
                    if (di + 1) <= L + 3:
                        return 0.68, True
                    break

    return 0.0, False


def _attr(obj: Any, key: str, default: Any = None) -> Any:
    if isinstance(obj, Mapping):
        return obj.get(key, default)
    return getattr(obj, key, default)


@dataclass
class IndexedFood:
    raw: Any
    food_id: str
    food_name: str
    category_tag: str
    prep_tag: str
    verification_status: str
    protein_density: float
    title_core: str
    title_core_tokens: list[str]
    qualifier_tokens: list[str]
    alias_tokens: list[str]
    attr_tokens: list[str]
    all_tokens: list[str]
    all_token_set: set[str]
    alias_phrases: list[str] = field(default_factory=list)


def _compute_highlight_ranges(food_name: str, matched_doc_tokens: set[str], raw_query_tokens: list[str]) -> list[list[int]]:
    ranges: list[list[int]] = []
    lower_name = food_name.lower()
    for m in re.finditer(r"[a-z0-9]+", lower_name):
        word = m.group(0)
        sword = singularize(word)
        matched = word in matched_doc_tokens or sword in matched_doc_tokens
        if not matched:
            for qt in raw_query_tokens:
                sc, _ = match_token_5layer(qt, sword)
                if sc >= 0.68:
                    matched = True
                    break
        if matched:
            ranges.append([m.start(), m.end()])
    return ranges


class FoodSearchEngine:
    """In-memory multi-stage search engine over 1,300+ Food DB entries."""

    def __init__(
        self,
        foods: Iterable[Any],
        synonyms: Iterable[Any] = (),
        nutrition_logs: Iterable[Any] = (),
        reference_date: date | None = None,
    ) -> None:
        self.docs: list[IndexedFood] = []
        self.doc_by_id: dict[str, IndexedFood] = {}
        self.dish_synonyms: dict[str, list[str]] = {}
        self.token_synonyms: dict[str, list[str]] = {k: list(v) for k, v in BUILTIN_TOKEN_SYNONYMS.items()}
        self.behavioral_boost: dict[str, float] = {}
        self._idf: dict[str, float] = {}
        self._avg_len: dict[str, float] = {"core": 1.0, "alias": 1.0, "qual": 1.0, "attr": 1.0}

        # Index synonyms first
        alias_by_target: dict[str, list[str]] = {}
        for syn in synonyms:
            term = normalize_text(str(_attr(syn, "synonym_term", "")))
            target = str(_attr(syn, "target_canonical", "")).strip()
            scope = str(_attr(syn, "scope", "DISH_ID")).strip().upper()
            if not term or not target:
                continue
            if scope == "DISH_ID":
                self.dish_synonyms.setdefault(target, []).append(term)
                alias_by_target.setdefault(target, []).append(term)
            else:
                self.token_synonyms.setdefault(term, []).append(normalize_text(target))
                for tok in tokenize(term):
                    self.token_synonyms.setdefault(tok, []).append(normalize_text(target))

        df_counts: dict[str, int] = {}
        sum_lens = {"core": 0, "alias": 0, "qual": 0, "attr": 0}

        for f in foods:
            fid = str(_attr(f, "food_id", ""))
            name = str(_attr(f, "food_name", ""))
            cat = str(_attr(f, "category_tag", ""))
            prep = str(_attr(f, "prep_tag", ""))
            verif = str(_attr(f, "verification_status", ""))
            kcal = float(_attr(f, "calories_kcal", 0.0) or 0.0)
            prot = float(_attr(f, "protein_g", 0.0) or 0.0)
            p_density = (prot / kcal) if kcal > 0 else prot

            quals: list[str] = []
            for m in PAREN_RE.finditer(name):
                quals.extend(tokenize(m.group(1)))
            core_str = PAREN_RE.sub(" ", name).strip()
            core_tokens = tokenize(core_str)

            alias_phrases = list(alias_by_target.get(fid, [])) + list(alias_by_target.get(name, []))
            alias_tokens: list[str] = []
            for ap in alias_phrases:
                alias_tokens.extend(tokenize(ap))

            attr_tokens = tokenize(cat) + tokenize(prep) + tokenize(str(_attr(f, "state", "") or ""))
            all_toks = core_tokens + alias_tokens + quals + attr_tokens
            tok_set = set(all_toks)

            for t in tok_set:
                df_counts[t] = df_counts.get(t, 0) + 1

            sum_lens["core"] += max(1, len(core_tokens))
            sum_lens["alias"] += max(1, len(alias_tokens))
            sum_lens["qual"] += max(1, len(quals))
            sum_lens["attr"] += max(1, len(attr_tokens))

            idx_doc = IndexedFood(
                raw=f,
                food_id=fid,
                food_name=name,
                category_tag=cat,
                prep_tag=prep,
                verification_status=verif,
                protein_density=p_density,
                title_core=normalize_text(core_str),
                title_core_tokens=core_tokens,
                qualifier_tokens=quals,
                alias_tokens=alias_tokens,
                attr_tokens=attr_tokens,
                all_tokens=all_toks,
                all_token_set=tok_set,
                alias_phrases=alias_phrases,
            )
            self.docs.append(idx_doc)
            if fid:
                self.doc_by_id[fid] = idx_doc
            self.doc_by_id[name.lower()] = idx_doc

        n_docs = max(1, len(self.docs))
        for k in sum_lens:
            self._avg_len[k] = max(1.0, sum_lens[k] / n_docs)
        for tok, df in df_counts.items():
            self._idf[tok] = math.log(1.0 + (n_docs - df + 0.5) / (df + 0.5))

        self.update_behavioral_history(nutrition_logs, reference_date=reference_date)

    def update_behavioral_history(
        self,
        nutrition_logs: Iterable[Any],
        reference_date: date | None = None,
    ) -> None:
        """Compute 30-day half-life behavioral boost strictly capped at +60."""
        ref = reference_date or date.today()
        scores: dict[str, float] = {}
        for log in nutrition_logs:
            fid = str(_attr(log, "food_id", "") or "")
            fname = str(_attr(log, "food_name", "") or "").lower()
            key = fid or fname
            if not key:
                continue
            dt_raw = _attr(log, "log_date", ref)
            if isinstance(dt_raw, datetime):
                dt = dt_raw.date()
            elif isinstance(dt_raw, str):
                dt = date.fromisoformat(dt_raw[:10])
            else:
                dt = dt_raw
            age_days = max(0, (ref - dt).days)
            decay = 0.5 ** (age_days / 30.0)
            scores[key] = scores.get(key, 0.0) + (15.0 * decay)

        self.behavioral_boost = {k: min(60.0, round(v, 2)) for k, v in scores.items()}

    def _expand_query_tokens(self, q_tokens: list[str], norm_query: str) -> tuple[list[tuple[str, float]], set[str]]:
        weighted: list[tuple[str, float]] = [(t, 1.0) for t in q_tokens]
        seen = set(q_tokens)
        synonym_target_ids: set[str] = set()

        # Whole-phrase DISH_ID synonym lookup
        for target_id, phrases in self.dish_synonyms.items():
            for p in phrases:
                if p == norm_query or p.startswith(norm_query) and len(norm_query) >= 4:
                    synonym_target_ids.add(target_id)

        # Token-level synonym expansion
        for t in q_tokens:
            for syn in self.token_synonyms.get(t, []):
                for st in tokenize(syn):
                    if st not in seen:
                        weighted.append((st, 0.92))
                        seen.add(st)
        return weighted, synonym_target_ids

    def search(
        self,
        query: str = "",
        state: str | None = None,
        category: str | None = None,
        sort_by: str = "relevance",
        limit: int = 25,
    ) -> dict[str, Any]:
        norm_q = normalize_text(query)
        q_tokens = tokenize(query)

        def matches_filters(doc: IndexedFood, cat_filter: str | None) -> bool:
            if state and state.upper() != "ALL":
                st = state.upper()
                if st == "COOKED" and "COOKED" not in doc.prep_tag:
                    return False
                elif st == "RAW" and "RAW" not in doc.prep_tag:
                    return False
                elif st not in ("COOKED", "RAW") and st not in doc.prep_tag:
                    return False
            if cat_filter and cat_filter.lower() != "all":
                if doc.category_tag.lower() != cat_filter.lower():
                    return False
            return True

        # Empty query -> return frequent/recent picks (or verified staples)
        if not q_tokens:
            candidates = [d for d in self.docs if matches_filters(d, category)]
            fallback = False
            if not candidates and category and category.lower() != "all":
                candidates = [d for d in self.docs if matches_filters(d, None)]
                fallback = True

            def empty_sort_key(d: IndexedFood) -> tuple[float, float, int, str]:
                b = self.behavioral_boost.get(d.food_id, self.behavioral_boost.get(d.food_name.lower(), 0.0))
                ver = 1 if d.verification_status in ("VERIFIED", "VERIFIED_REF") else 0
                pd_val = d.protein_density if sort_by == "protein_density" else 0.0
                return (-b, -pd_val, -ver, d.food_name)

            candidates.sort(key=empty_sort_key)
            results = [
                {
                    "food": d.raw,
                    "score": self.behavioral_boost.get(d.food_id, 0.0),
                    "highlight_ranges": [],
                    "matched_via": "frequent" if self.behavioral_boost.get(d.food_id, 0.0) > 0 else "popular",
                }
                for d in candidates[:limit]
            ]
            return {
                "results": results,
                "did_you_mean": None,
                "fallback_all_categories": fallback,
                "total_matches": len(candidates),
            }

        weighted_tokens, dish_target_ids = self._expand_query_tokens(q_tokens, norm_q)

        def run_pass(cat_filter: str | None) -> tuple[list[dict[str, Any]], str | None]:
            scored: list[tuple[float, float, IndexedFood, set[str], str | None, str]] = []
            max_missing = len(q_tokens) // 2

            for doc in self.docs:
                if not matches_filters(doc, cat_filter):
                    continue

                score = 0.0
                matched_orig = 0
                matched_doc_tokens: set[str] = set()
                fuzzy_suggestion_tokens: list[str] = []
                any_fuzzy = False

                # Tier 1: Exact titleCore / exact synonym match
                if doc.title_core == norm_q:
                    score += 1000.0
                elif doc.food_id in dish_target_ids or any(ap == norm_q for ap in doc.alias_phrases):
                    score += 940.0
                elif doc.title_core.startswith(norm_q):
                    extra = max(0, len(doc.title_core_tokens) - len(q_tokens))
                    score += 860.0 - (5.0 * extra)
                elif norm_q in doc.title_core:
                    extra = max(0, len(doc.title_core_tokens) - len(q_tokens))
                    score += 680.0 - (5.0 * extra)

                # Per-token 5-layer evaluation on original query tokens
                orig_positions: list[int] = []
                min_tok_score = 1.0
                tok_quality_map: dict[str, float] = {}
                for qt in q_tokens:
                    best_tok_score = 0.0
                    best_doc_tok = ""
                    best_fuzzy = False
                    for dt in doc.all_token_set:
                        s, was_f = match_token_5layer(qt, dt)
                        if s > best_tok_score:
                            best_tok_score = s
                            best_doc_tok = dt
                            best_fuzzy = was_f
                    if best_tok_score > 0.0:
                        matched_orig += 1
                        min_tok_score = min(min_tok_score, best_tok_score)
                        matched_doc_tokens.add(best_doc_tok)
                        tok_quality_map[best_doc_tok] = max(
                            tok_quality_map.get(best_doc_tok, 0.0), best_tok_score
                        )
                        if best_fuzzy:
                            any_fuzzy = True
                            fuzzy_suggestion_tokens.append(best_doc_tok)
                        else:
                            fuzzy_suggestion_tokens.append(qt)
                        if best_doc_tok in doc.title_core_tokens:
                            orig_positions.append(doc.title_core_tokens.index(best_doc_tok))
                            score += 40.0 * best_tok_score
                        # Direct token match reward scaled by match quality
                        score += 240.0 * best_tok_score
                    else:
                        score -= 180.0

                # Synonym-expanded token matches (only if original token didn't match directly)
                syn_matched = 0
                for st, weight in weighted_tokens:
                    if weight >= 1.0:
                        continue
                    for dt in doc.all_token_set:
                        s, _ = match_token_5layer(st, dt)
                        if s >= 0.85:
                            score += 140.0 * weight * s
                            matched_doc_tokens.add(dt)
                            syn_matched += 1
                            break

                missing_count = len(q_tokens) - matched_orig - min(len(q_tokens) - matched_orig, syn_matched)
                if missing_count > max_missing and doc.food_id not in dish_target_ids:
                    continue
                if matched_orig == 0 and syn_matched == 0 and doc.food_id not in dish_target_ids:
                    continue

                if matched_orig == len(q_tokens):
                    extra = max(0, len(doc.title_core_tokens) - len(q_tokens))
                    score += (420.0 * min_tok_score) - (5.0 * extra)
                    # In-order bonus + contiguous bigram bonus
                    if len(orig_positions) >= 2 and orig_positions == sorted(orig_positions):
                        score += 35.0
                        for i in range(len(orig_positions) - 1):
                            if orig_positions[i + 1] == orig_positions[i] + 1:
                                score += 25.0

                # Field-weighted BM25F scaled by token match quality
                k1, b = 1.2, 0.75
                bm25f = 0.0
                for tok in matched_doc_tokens:
                    idf = self._idf.get(tok, 1.0)
                    q_weight = tok_quality_map.get(tok, 0.85) ** 2
                    tf_weighted = (
                        3.0 * (doc.title_core_tokens.count(tok) / (1.0 - b + b * len(doc.title_core_tokens) / self._avg_len["core"]))
                        + 2.4 * (doc.alias_tokens.count(tok) / (1.0 - b + b * max(1, len(doc.alias_tokens)) / self._avg_len["alias"]))
                        + 1.6 * (doc.qualifier_tokens.count(tok) / (1.0 - b + b * max(1, len(doc.qualifier_tokens)) / self._avg_len["qual"]))
                        + 1.0 * (doc.attr_tokens.count(tok) / (1.0 - b + b * max(1, len(doc.attr_tokens)) / self._avg_len["attr"]))
                    )
                    bm25f += q_weight * idf * ((tf_weighted * (k1 + 1.0)) / (tf_weighted + k1)) if tf_weighted > 0 else 0.0
                score += bm25f * 8.0

                # Behavioral + quality boosts
                score += self.behavioral_boost.get(doc.food_id, self.behavioral_boost.get(doc.food_name.lower(), 0.0))
                if doc.verification_status in ("VERIFIED", "VERIFIED_REF"):
                    score += 6.0

                if score < 240.0:
                    continue

                tie_val = doc.protein_density if sort_by == "protein_density" else 0.0
                sug = " ".join(fuzzy_suggestion_tokens) if (any_fuzzy and len(fuzzy_suggestion_tokens) == len(q_tokens)) else None
                via = "synonym" if doc.food_id in dish_target_ids else ("fuzzy" if any_fuzzy else "exact")
                scored.append((score, tie_val, doc, matched_doc_tokens, sug, via))

            scored.sort(key=lambda x: (-x[0], -x[1], len(x[2].food_name), x[2].food_name))

            did_you_mean = None
            if scored and scored[0][4] and normalize_text(scored[0][4]) != norm_q:
                did_you_mean = scored[0][4]

            out = [
                {
                    "food": doc.raw,
                    "score": round(sc, 2),
                    "highlight_ranges": _compute_highlight_ranges(doc.food_name, mtoks, q_tokens),
                    "matched_via": via,
                }
                for sc, _, doc, mtoks, _, via in scored[:limit]
            ]
            return out, did_you_mean

        results, dym = run_pass(category)
        fallback = False
        if not results and category and category.lower() != "all":
            results, dym = run_pass(None)
            fallback = len(results) > 0

        return {
            "results": results,
            "did_you_mean": dym,
            "fallback_all_categories": fallback,
            "total_matches": len(results),
        }
