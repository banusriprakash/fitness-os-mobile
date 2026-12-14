import 'dart:math' as math;

import '../models/domain_models.dart';

const double lbsToKg = 0.45359237;
const double _epsilon = 1e-12;
final RegExp _base100Regex = RegExp(r'^100\s*(g|ml)\b', caseSensitive: false);
final RegExp _unitHintRegex = RegExp(
  r'1\s*(?:unit|pc|pcs|piece|scoop|serving)\s*=\s*([0-9]+(?:\.[0-9]+)?)\s*(?:g|ml)?',
  caseSensitive: false,
);

const Map<String, double> _standardHouseholdGrams = {
  'katori': 150.0,
  'bowl': 150.0,
  'davara': 135.0,
  'tumbler': 135.0,
  'plate': 250.0,
  'plates': 250.0,
  'cup': 175.0,
  'cups': 175.0,
  'tbsp': 14.0,
  'tablespoon': 14.0,
  'tsp': 5.0,
  'teaspoon': 5.0,
};

class FoodUnitOption {
  final String key;
  final String label;
  final double gramsPerUnit;
  final bool isFoodSpecific;

  const FoodUnitOption({
    required this.key,
    required this.label,
    required this.gramsPerUnit,
    this.isFoodSpecific = false,
  });
}

class ScaledFoodMacros {
  final double gramsResolved;
  final double rawCalories;
  final double rawProteinG;
  final double rawCarbsG;
  final double rawFatG;
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  const ScaledFoodMacros({
    required this.gramsResolved,
    required this.rawCalories,
    required this.rawProteinG,
    required this.rawCarbsG,
    required this.rawFatG,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });
}

class MealTotalsResult {
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  const MealTotalsResult({
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });
}

class WeightProgressResult {
  final int trackedDays;
  final double? startingWeight;
  final double? latestWeight;
  final double netProgress;
  final double lifetimeAvgWeekly;
  final double weeklyTrendOls;

  const WeightProgressResult({
    required this.trackedDays,
    required this.startingWeight,
    required this.latestWeight,
    required this.netProgress,
    required this.lifetimeAvgWeekly,
    required this.weeklyTrendOls,
  });
}

class NutritionAveragesResult {
  final int loggedDays;
  final int avgCalories;
  final double avgProtein;

  const NutritionAveragesResult({
    required this.loggedDays,
    required this.avgCalories,
    required this.avgProtein,
  });
}

class ReadinessResult {
  final double score;
  final String status;
  final bool deloadRecommended;
  final String reason;

  const ReadinessResult({
    required this.score,
    required this.status,
    required this.deloadRecommended,
    required this.reason,
  });
}

class BudgetSummaryResult {
  final double capInr;
  final double totalSpentInr;
  final double nonSupplementSpentInr;
  final double wheySpentInr;
  final double remainingInr;
  final double utilizationPct;
  final String status;
  final Map<String, double> byCategory;

  const BudgetSummaryResult({
    required this.capInr,
    required this.totalSpentInr,
    required this.nonSupplementSpentInr,
    required this.wheySpentInr,
    required this.remainingInr,
    required this.utilizationPct,
    required this.status,
    required this.byCategory,
  });
}

class BodyMetricsResult {
  final double? vTaperRatio;
  final double? bodyFatPct;

  const BodyMetricsResult({this.vTaperRatio, this.bodyFatPct});
}

class MacroStrategy {
  final String name;
  final int kcalDelta;
  final int caloriesKcal;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final double estimatedWeeklyChangeKg;

  const MacroStrategy({
    required this.name,
    required this.kcalDelta,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.estimatedWeeklyChangeKg = 0.0,
  });
}

class BmiResult {
  final double bmi;
  final String classification;
  final double idealMinKg;
  final double idealMaxKg;

  const BmiResult({
    required this.bmi,
    required this.classification,
    required this.idealMinKg,
    required this.idealMaxKg,
  });
}

class BmrTdeeResult {
  final int bmrKcal;
  final int tdeeKcal;
  final MacroStrategy cutting;
  final MacroStrategy maintenance;
  final MacroStrategy leanBulk;

  const BmrTdeeResult({
    required this.bmrKcal,
    required this.tdeeKcal,
    required this.cutting,
    required this.maintenance,
    required this.leanBulk,
  });
}

class CalcEngine {
  /// Exact decimal half-up rounding with epsilon snap (<1e-12 -> 0) and no -0.0.
  static double roundExact(double val, [int decimals = 1]) {
    if (val.isNaN || val.isInfinite || val.abs() < _epsilon) {
      return 0.0;
    }
    final isNeg = val < 0;
    final cleanStr = val.abs().toStringAsPrecision(14);
    final parts = cleanStr.split('e');
    final mantissa = parts[0];
    final exp = parts.length > 1 ? int.parse(parts[1]) : 0;

    final dotIdx = mantissa.indexOf('.');
    final digits = mantissa.replaceAll('.', '');
    final fracLen = dotIdx == -1 ? 0 : mantissa.length - dotIdx - 1;
    // Value = int(digits) * 10^(exp - fracLen)
    final totalExp = exp - fracLen;
    final shift = totalExp + decimals;

    BigInt scaled;
    if (shift >= 0) {
      scaled = BigInt.parse(digits) * BigInt.from(10).pow(shift);
    } else {
      final divShift = -shift;
      final divisor = BigInt.from(10).pow(divShift);
      final bigDigits = BigInt.parse(digits);
      final q = bigDigits ~/ divisor;
      final rem = bigDigits % divisor;
      final half = divisor ~/ BigInt.two;
      scaled = rem >= half ? q + BigInt.one : q;
    }

    if (scaled == BigInt.zero) return 0.0;
    final res = scaled.toDouble() / math.pow(10, decimals);
    final signed = isNeg ? -res : res;
    if (signed.abs() < _epsilon || signed == 0.0) return 0.0;
    return signed;
  }

  static String _stripTrailingZeros(double val, int decimals) {
    final r = roundExact(val, decimals);
    if (decimals <= 0 || r == r.truncateToDouble()) {
      return r.truncate().toString();
    }
    var s = r.toStringAsFixed(decimals);
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return (s == '-0' || s.isEmpty) ? '0' : s;
  }

  static String formatMetric(double? val, String metricType) {
    if (val == null) return '-';
    final mtype = metricType.trim().toLowerCase();
    switch (mtype) {
      case 'weight':
        return '${_stripTrailingZeros(val, 1)} kg';
      case 'weight_delta':
        final r = roundExact(val, 2);
        if (r == 0.0) return '0 kg';
        final sign = r > 0 ? '+' : '-';
        return '$sign${_stripTrailingZeros(r.abs(), 2)} kg';
      case 'weekly_trend':
        final r = roundExact(val, 2);
        if (r == 0.0) return '0 kg/wk';
        final sign = r > 0 ? '+' : '-';
        return '$sign${_stripTrailingZeros(r.abs(), 2)} kg/wk';
      case 'calories':
        return '${roundExact(val, 0).truncate()} kcal';
      case 'macro':
        return '${_stripTrailingZeros(val, 1)} g';
      case 'currency':
        return '₹${roundExact(val, 2).toStringAsFixed(2)}';
      default:
        return _stripTrailingZeros(val, 2);
    }
  }

  static double resolveSingleUnitWeight(
    FoodItem food, [
    Map<String, double>? unitMap,
  ]) {
    final hint = _unitHintRegex.firstMatch(food.defaultUnit);
    if (hint != null) {
      final parsed = double.tryParse(hint.group(1) ?? '');
      if (parsed != null && parsed > 0) return parsed;
    }
    if (unitMap != null && unitMap.isNotEmpty) {
      final norm = <String, double>{
        for (final e in unitMap.entries) e.key.trim().toLowerCase(): e.value,
      };
      for (final k in const ['serving', 'piece', 'scoop']) {
        final v = norm[k];
        if (v != null && v > 0) return v;
      }
      final first = norm.values.firstWhere((v) => v > 0, orElse: () => 0.0);
      if (first > 0) return first;
    }
    return food.baseGramWeight > 0 ? food.baseGramWeight : 100.0;
  }

  static double proteinDensityPer100Kcal(FoodItem food) {
    if (food.proteinG <= 0 || food.caloriesKcal <= 0) return 0.0;
    return roundExact((food.proteinG / food.caloriesKcal) * 100.0, 1);
  }

  static double? _resolveStandardUnitGrams(
    String normUnit,
    FoodItem food,
    Map<String, double> normalizedMap,
  ) {
    if (_standardHouseholdGrams.containsKey(normUnit)) {
      if (normUnit == 'katori' && normalizedMap.containsKey('bowl')) {
        return normalizedMap['bowl'];
      }
      if (normUnit == 'davara' && normalizedMap.containsKey('tumbler')) {
        return normalizedMap['tumbler'];
      }
      return _standardHouseholdGrams[normUnit];
    }

    final singleWeight = resolveSingleUnitWeight(food, normalizedMap);
    if (normUnit == 'scoop' || normUnit == 'scoops') {
      return (singleWeight >= 15.0 && singleWeight <= 60.0) ? singleWeight : 30.0;
    }
    if (normUnit == 'piece' || normUnit == 'pieces' || normUnit == 'count' || normUnit == 'pcs') {
      return singleWeight > 0 ? singleWeight : 100.0;
    }
    if (normUnit == 'serving' || normUnit == 'servings' || normUnit == 'standard' || normUnit == 'standard_serving') {
      return singleWeight > 0 ? singleWeight : 100.0;
    }
    return null;
  }

  static List<FoodUnitOption> unitOptionsForFood(
    FoodItem food,
    List<FoodUnitItem> foodUnits,
  ) {
    final unitMap = <String, double>{
      for (final u in foodUnits) u.unitKey.trim().toLowerCase(): u.gramsPerUnit,
    };
    final singleW = resolveSingleUnitWeight(food, unitMap);
    final katoriG = unitMap['katori'] ?? unitMap['bowl'] ?? 150.0;
    final davaraG = unitMap['davara'] ?? unitMap['tumbler'] ?? 135.0;
    final plateG = unitMap['plate'] ?? 250.0;
    final cupG = unitMap['cup'] ?? 175.0;
    final tbspG = unitMap['tbsp'] ?? 14.0;
    final tspG = unitMap['tsp'] ?? 5.0;
    final scoopG = unitMap['scoop'] ?? ((singleW >= 15.0 && singleW <= 60.0) ? singleW : 30.0);
    final pieceG = unitMap['piece'] ?? singleW;
    final servingG = unitMap['serving'] ?? singleW;

    String fmtG(double g) => '${_stripTrailingZeros(g, 1)}g';

    final options = <FoodUnitOption>[
      const FoodUnitOption(key: 'g', label: 'Grams (g - Scale)', gramsPerUnit: 1.0),
      const FoodUnitOption(key: 'kg', label: 'Kilograms (kg)', gramsPerUnit: 1000.0),
      FoodUnitOption(
        key: 'katori',
        label: 'Katori / Bowl (${fmtG(katoriG)})',
        gramsPerUnit: katoriG,
        isFoodSpecific: unitMap.containsKey('katori') || unitMap.containsKey('bowl'),
      ),
      FoodUnitOption(
        key: 'davara',
        label: unitMap.containsKey('davara') ? 'Davara / Tumbler (${fmtG(davaraG)})' : 'Davara / Tumbler (120-150ml)',
        gramsPerUnit: davaraG,
        isFoodSpecific: unitMap.containsKey('davara') || unitMap.containsKey('tumbler'),
      ),
      FoodUnitOption(
        key: 'plate',
        label: unitMap.containsKey('plate') ? 'Plates (${fmtG(plateG)})' : 'Plates (200g-350g)',
        gramsPerUnit: plateG,
        isFoodSpecific: unitMap.containsKey('plate'),
      ),
      FoodUnitOption(
        key: 'cup',
        label: unitMap.containsKey('cup') ? 'Cups (${fmtG(cupG)})' : 'Cups (150-200ml)',
        gramsPerUnit: cupG,
        isFoodSpecific: unitMap.containsKey('cup'),
      ),
      FoodUnitOption(
        key: 'tbsp',
        label: 'Tablespoon (tbsp - ${fmtG(tbspG)})',
        gramsPerUnit: tbspG,
        isFoodSpecific: unitMap.containsKey('tbsp'),
      ),
      FoodUnitOption(
        key: 'tsp',
        label: 'Teaspoon (tsp - ${fmtG(tspG)})',
        gramsPerUnit: tspG,
        isFoodSpecific: unitMap.containsKey('tsp'),
      ),
      FoodUnitOption(
        key: 'scoop',
        label: 'Scoops (Whey/Supp • ${fmtG(scoopG)})',
        gramsPerUnit: scoopG,
        isFoodSpecific: unitMap.containsKey('scoop'),
      ),
      FoodUnitOption(
        key: 'piece',
        label: 'Pieces / Count (${fmtG(pieceG)})',
        gramsPerUnit: pieceG,
        isFoodSpecific: unitMap.containsKey('piece'),
      ),
      FoodUnitOption(
        key: 'serving',
        label: 'Standard Servings (${fmtG(servingG)})',
        gramsPerUnit: servingG,
        isFoodSpecific: unitMap.containsKey('serving'),
      ),
    ];

    const stdKeys = {
      'g', 'kg', 'katori', 'davara', 'plate', 'cup', 'tbsp', 'tsp', 'scoop', 'piece', 'serving',
    };
    for (final u in foodUnits) {
      final key = u.unitKey.trim().toLowerCase();
      if (!stdKeys.contains(key)) {
        options.add(FoodUnitOption(
          key: u.unitKey,
          label: u.unitLabel,
          gramsPerUnit: u.gramsPerUnit,
          isFoodSpecific: true,
        ));
      }
    }
    return options;
  }

  static ScaledFoodMacros calculateFoodMacros(
    FoodItem food,
    double qty,
    String unitKey,
    Map<String, double> unitMap, {
    bool allowStandardUnits = false,
  }) {
    if (qty <= 0) {
      throw ArgumentError('Quantity must be > 0 (got $qty)');
    }
    final normUnit = unitKey.trim().toLowerCase();
    final normalizedMap = <String, double>{
      for (final e in unitMap.entries) e.key.trim().toLowerCase(): e.value,
    };

    final double gramsPerUnit;
    if (const {'g', 'gram', 'grams', 'ml'}.contains(normUnit)) {
      gramsPerUnit = 1.0;
    } else if (const {'kg', 'kilogram', 'kilograms'}.contains(normUnit)) {
      gramsPerUnit = 1000.0;
    } else if (normalizedMap.containsKey(normUnit)) {
      gramsPerUnit = normalizedMap[normUnit]!;
    } else {
      final stdGrams = allowStandardUnits ? _resolveStandardUnitGrams(normUnit, food, normalizedMap) : null;
      if (stdGrams != null && stdGrams > 0) {
        gramsPerUnit = stdGrams;
      } else {
        throw ArgumentError(
          "Unmapped unit '$unitKey' for food '${food.foodName}'; volume/portion units must exist in food_units",
        );
      }
    }

    final denom = _base100Regex.hasMatch(food.defaultUnit)
        ? 100.0
        : (food.baseGramWeight > 0 ? food.baseGramWeight : 100.0);

    final gramsResolved = qty * gramsPerUnit;
    final factor = gramsResolved / denom;

    final rawKcal = food.caloriesKcal * factor;
    final rawP = food.proteinG * factor;
    final rawC = food.carbsG * factor;
    final rawF = food.fatG * factor;

    return ScaledFoodMacros(
      gramsResolved: roundExact(gramsResolved, 2),
      rawCalories: rawKcal,
      rawProteinG: rawP,
      rawCarbsG: rawC,
      rawFatG: rawF,
      caloriesKcal: roundExact(rawKcal, 0),
      proteinG: roundExact(rawP, 1),
      carbsG: roundExact(rawC, 1),
      fatG: roundExact(rawF, 1),
    );
  }

  static MealTotalsResult aggregateMealTotals(Iterable<ScaledFoodMacros> items) {
    double rawKcal = 0.0;
    double rawP = 0.0;
    double rawC = 0.0;
    double rawF = 0.0;
    for (final item in items) {
      rawKcal += item.rawCalories;
      rawP += item.rawProteinG;
      rawC += item.rawCarbsG;
      rawF += item.rawFatG;
    }
    return MealTotalsResult(
      caloriesKcal: roundExact(rawKcal, 0),
      proteinG: roundExact(rawP, 1),
      carbsG: roundExact(rawC, 1),
      fatG: roundExact(rawF, 1),
    );
  }

  static WeightProgressResult calculateWeightProgress(
    Iterable<({double dayIndex, double? weightKg})> entries, {
    int windowDays = 28,
  }) {
    final valid = <({double t, double w})>[];
    for (final e in entries) {
      final w = e.weightKg;
      if (w == null || w <= 0.0) continue;
      valid.add((t: e.dayIndex, w: w));
    }
    valid.sort((a, b) => a.t.compareTo(b.t));

    if (valid.isEmpty) {
      return const WeightProgressResult(
        trackedDays: 0,
        startingWeight: null,
        latestWeight: null,
        netProgress: 0.0,
        lifetimeAvgWeekly: 0.0,
        weeklyTrendOls: 0.0,
      );
    }

    final start = valid.first;
    final latest = valid.last;
    final netProgress = roundExact(latest.w - start.w, 2);
    final elapsed = latest.t - start.t;
    final lifetimeAvgWeekly = elapsed < 7.0
        ? 0.0
        : roundExact(((latest.w - start.w) / elapsed) * 7.0, 2);

    final subset = (windowDays > 0 && valid.length > windowDays)
        ? valid.sublist(valid.length - windowDays)
        : valid;

    double weeklyTrendOls = 0.0;
    if (subset.length >= 2) {
      final n = subset.length.toDouble();
      final tMean = subset.fold(0.0, (s, p) => s + p.t) / n;
      final wMean = subset.fold(0.0, (s, p) => s + p.w) / n;
      double num = 0.0;
      double den = 0.0;
      for (final pt in subset) {
        final dt = pt.t - tMean;
        num += dt * (pt.w - wMean);
        den += dt * dt;
      }
      if (den.abs() >= _epsilon) {
        weeklyTrendOls = roundExact((num / den) * 7.0, 2);
      }
    }

    return WeightProgressResult(
      trackedDays: valid.length,
      startingWeight: roundExact(start.w, 1),
      latestWeight: roundExact(latest.w, 1),
      netProgress: netProgress,
      lifetimeAvgWeekly: lifetimeAvgWeekly,
      weeklyTrendOls: weeklyTrendOls,
    );
  }

  static NutritionAveragesResult calculateNutritionAverages(
    Iterable<DailyLogEntry> dailyLogs, {
    int windowDays = 7,
  }) {
    final logged = <({double c, double p})>[];
    for (final log in dailyLogs) {
      final cal = log.calTaken;
      if (cal == null || cal <= 0.0) continue;
      logged.add((c: cal, p: log.proteinTakenG ?? 0.0));
    }
    if (logged.isEmpty) {
      return const NutritionAveragesResult(loggedDays: 0, avgCalories: 0, avgProtein: 0.0);
    }
    final subset = (windowDays > 0 && logged.length > windowDays)
        ? logged.sublist(logged.length - windowDays)
        : logged;
    final n = subset.length.toDouble();
    final avgC = roundExact(subset.fold(0.0, (s, x) => s + x.c) / n, 0).truncate();
    final avgP = roundExact(subset.fold(0.0, (s, x) => s + x.p) / n, 1);
    return NutritionAveragesResult(
      loggedDays: subset.length,
      avgCalories: avgC,
      avgProtein: avgP,
    );
  }

  static double estimate1RM(double weight, int reps) {
    if (weight <= 0.0 || reps <= 0) return 0.0;
    if (reps == 1) return roundExact(weight, 1);
    return roundExact(weight * (1.0 + (reps / 30.0)), 1);
  }

  static double sessionTonnageKg(Iterable<WorkoutSetInput> sets) {
    double total = 0.0;
    for (final s in sets) {
      if (s.weight <= 0.0 || s.reps <= 0) continue;
      final wKg = s.unit.toUpperCase() == 'LBS' ? s.weight * lbsToKg : s.weight;
      total += wKg * s.reps;
    }
    return roundExact(total, 2);
  }

  static String evaluateCoachCommand(double current1RM, double? prev1RM, int maxReps) {
    if (current1RM <= 0.0) return 'MAINTAIN 🛑';
    if (prev1RM != null && prev1RM > 0.0) {
      return current1RM > prev1RM ? 'UP WEIGHT 🚀' : 'MAINTAIN 🛑';
    }
    return maxReps >= 8 ? 'UP WEIGHT 🚀' : 'MAINTAIN 🛑';
  }

  static ReadinessResult evaluateReadiness(double? sleep, int? soreness, int? rhr) {
    double score = 100.0;
    final reasons = <String>[];

    if (sleep != null) {
      if (sleep < 5.5) {
        score -= 35.0;
        reasons.add('Low sleep (<5.5h)');
      } else if (sleep < 6.5) {
        score -= 18.0;
        reasons.add('Sub-optimal sleep (<6.5h)');
      } else if (sleep >= 7.5) {
        score += 5.0;
      }
    }
    if (soreness != null) {
      if (soreness >= 8) {
        score -= 35.0;
        reasons.add('High soreness (>=8/10)');
      } else if (soreness >= 6) {
        score -= 15.0;
        reasons.add('Elevated soreness (>=6/10)');
      }
    }
    if (rhr != null) {
      if (rhr >= 75) {
        score -= 20.0;
        reasons.add('Elevated resting HR (>=75 bpm)');
      } else if (rhr >= 68) {
        score -= 10.0;
        reasons.add('Slightly elevated RHR');
      }
    }

    score = roundExact(score.clamp(0.0, 100.0), 1);
    final bool deload =
        score < 50.0 || (soreness != null && soreness >= 8 && sleep != null && sleep < 6.0);
    final String status = deload
        ? 'DELOAD_OVERRIDE'
        : (score < 75.0 ? 'MODERATE' : 'OPTIMAL');

    return ReadinessResult(
      score: score,
      status: status,
      deloadRecommended: deload,
      reason: reasons.isEmpty ? 'All recovery markers optimal' : reasons.join('; '),
    );
  }

  static BudgetSummaryResult calculateBudgetSummary(
    Iterable<BudgetEntryItem> entries, {
    double cap = 6000.0,
  }) {
    double totalSpent = 0.0;
    double wheySpent = 0.0;
    final byCat = <String, double>{};

    for (final e in entries) {
      if (e.amountInr <= 0) continue;
      totalSpent += e.amountInr;
      byCat[e.category] = roundExact((byCat[e.category] ?? 0.0) + e.amountInr, 2);
      if (e.category.toLowerCase().contains('whey')) {
        wheySpent += e.amountInr;
      }
    }

    final nonSupp = totalSpent - wheySpent;
    final remaining = cap - nonSupp;
    final util = cap > 0 ? (nonSupp / cap) * 100.0 : 0.0;

    final String status;
    if (nonSupp <= 0.0 && totalSpent <= 0.0) {
      status = 'UPCOMING';
    } else if (nonSupp <= cap) {
      status = 'ON TRACK';
    } else {
      status = 'OVER BUDGET';
    }

    return BudgetSummaryResult(
      capInr: roundExact(cap, 2),
      totalSpentInr: roundExact(totalSpent, 2),
      nonSupplementSpentInr: roundExact(nonSupp, 2),
      wheySpentInr: roundExact(wheySpent, 2),
      remainingInr: roundExact(remaining, 2),
      utilizationPct: roundExact(util, 1),
      status: status,
      byCategory: byCat,
    );
  }

  static BodyMetricsResult calculateBodyMetrics({
    double? weightKg,
    double? navelIn,
    double? chestIn,
  }) {
    double? vTaper;
    if (chestIn != null && navelIn != null && chestIn > 0 && navelIn > 0) {
      vTaper = roundExact(chestIn / navelIn, 2);
    }
    double? bfPct;
    if (weightKg != null && navelIn != null && weightKg > 0 && navelIn > 0) {
      final weightLbs = weightKg / lbsToKg;
      final bfRatio = (-98.42 + (4.15 * navelIn) - (0.082 * weightLbs)) / weightLbs;
      bfPct = roundExact(bfRatio * 100.0, 1);
    }
    return BodyMetricsResult(vTaperRatio: vTaper, bodyFatPct: bfPct);
  }

  static BmiResult calculateBmi({
    required double weightKg,
    required double heightCm,
  }) {
    final safeW = weightKg > 0 ? weightKg : 80.0;
    final hM = (heightCm > 0 ? heightCm : 169.0) / 100.0;
    final bmi = roundExact(safeW / (hM * hM), 1);
    final String cls;
    if (bmi < 18.5) {
      cls = 'Underweight';
    } else if (bmi < 25.0) {
      cls = 'Normal Weight';
    } else if (bmi < 30.0) {
      cls = 'Overweight';
    } else {
      cls = 'Obese';
    }
    return BmiResult(
      bmi: bmi,
      classification: cls,
      idealMinKg: roundExact(18.5 * hM * hM, 1),
      idealMaxKg: roundExact(24.9 * hM * hM, 1),
    );
  }

  static String formatWeightInUnit(double? weightKg, String weightUnit) {
    if (weightKg == null) return '-';
    if (weightUnit.trim().toLowerCase() == 'lbs') {
      final lbs = roundExact(weightKg / lbsToKg, 1);
      return '${_stripTrailingZeros(lbs, 1)} lbs';
    }
    return formatMetric(weightKg, 'weight');
  }

  static BmrTdeeResult calculateBmrTdee({
    double weightKg = 80.0,
    double heightCm = 169.0,
    int ageYears = 23,
    String gender = 'male',
    double activityMultiplier = 1.55,
    double cuttingDelta = -500.0,
    double leanBulkDelta = 350.0,
  }) {
    final sexOffset = gender.trim().toLowerCase() == 'female' ? -161.0 : 5.0;
    final bmr = (10.0 * weightKg) + (6.25 * heightCm) - (5.0 * ageYears) + sexOffset;
    final tdee = bmr * activityMultiplier;

    MacroStrategy strat(String name, double delta, double pMult) {
      final kcal = math.max(1200, roundExact(tdee + delta, 0).truncate());
      final actualDelta = kcal - roundExact(tdee, 0).truncate();
      final prot = roundExact(weightKg * pMult, 0).truncate();
      final fat = roundExact((kcal * 0.25) / 9.0, 0).truncate();
      final carbs = math.max(50, roundExact((kcal - (prot * 4.0) - (fat * 9.0)) / 4.0, 0).truncate());
      return MacroStrategy(
        name: name,
        kcalDelta: delta.truncate(),
        caloriesKcal: kcal,
        proteinG: prot,
        carbsG: carbs,
        fatG: fat,
        estimatedWeeklyChangeKg: roundExact((actualDelta * 7.0) / 7700.0, 2),
      );
    }

    final cutLabel = cuttingDelta.truncate();
    final bulkLabel = leanBulkDelta.truncate();
    return BmrTdeeResult(
      bmrKcal: roundExact(bmr, 0).truncate(),
      tdeeKcal: roundExact(tdee, 0).truncate(),
      cutting: strat('Cutting Calories ($cutLabel kcal)', cuttingDelta, 2.0),
      maintenance: strat('Maintenance Calories (TDEE Baseline)', 0.0, 1.8),
      leanBulk: strat('Lean Bulk Calories (+$bulkLabel kcal)', leanBulkDelta, 1.8),
    );
  }
}
