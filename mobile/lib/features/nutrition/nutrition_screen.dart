import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../domain/engines/search_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key});

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _debouncedQuery = '';
  String _stateFilter = 'All';
  String _categoryFilter = 'All';
  String _sortBy = 'relevance';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 90), () {
      if (mounted) setState(() => _debouncedQuery = val);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);

    final todayMeals = state.nutritionLogs.where((m) => m.logDate == dateStr).toList();
    final totalCal = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.caloriesKcal), 0);
    final totalProt = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.proteinG), 1);
    final totalCarbs = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.carbsG), 1);
    final totalFat = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.fatG), 1);

    final soyaGramsToday = todayMeals
        .where((m) => m.foodName.toLowerCase().contains('soya') && m.foodName.toLowerCase().contains('chunk'))
        .fold(0.0, (s, e) => s + e.gramsResolved);
    final soyaCapExceeded = soyaGramsToday > state.config.soyaChunksMaxG;

    final categories = <String>{'All', ...state.foods.map((f) => f.categoryTag)}.take(12).toList();
    final engine = ref.watch(foodSearchEngineProvider);
    final searchRes = engine.search(
      query: _debouncedQuery,
      state: _stateFilter == 'All' ? null : _stateFilter.toUpperCase(),
      category: _categoryFilter == 'All' ? null : _categoryFilter,
      sortBy: _sortBy,
      limit: 30,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nutrition & Food Library'),
        actions: [
          PopupMenuButton<String>(
            initialValue: _sortBy,
            icon: const Icon(Icons.sort),
            onSelected: (v) => setState(() => _sortBy = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'relevance', child: Text('Sort: Search Relevance')),
              PopupMenuItem(value: 'protein_density', child: Text('Sort: Protein Density (P/kcal)')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Today's Nutritional Balance Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Today\'s Balance • $dateStr', style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (soyaCapExceeded)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Soya > ${state.config.soyaChunksMaxG.truncate()}g',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.warning),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _MacroBar(
                      label: 'Calories',
                      current: totalCal,
                      target: state.config.kcalTarget,
                      unit: 'kcal',
                      color: AppColors.primaryAccent,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _MacroBar(
                            label: 'Protein',
                            current: totalProt,
                            target: state.config.proteinTargetG,
                            unit: 'g',
                            color: AppColors.optimal,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MacroBar(
                            label: 'Carbs',
                            current: totalCarbs,
                            target: state.config.carbsTargetG,
                            unit: 'g',
                            color: AppColors.primaryAccent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MacroBar(
                            label: 'Fat',
                            current: totalFat,
                            target: state.config.fatTargetG,
                            unit: 'g',
                            color: AppColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Instant Search Input
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search 1,300+ foods (e.g. Bri, Chkn, Murgh Makhani)...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _debouncedQuery = '');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // State & Category Filters
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                for (final st in const ['All', 'Cooked', 'Raw'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(st),
                      selected: _stateFilter == st,
                      onSelected: (_) => setState(() => _stateFilter = st),
                    ),
                  ),
                const VerticalDivider(width: 12),
                for (final cat in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: _categoryFilter == cat,
                      onSelected: (_) => setState(() => _categoryFilter = cat),
                    ),
                  ),
              ],
            ),
          ),

          // Did You Mean & Fallback Banners
          if (searchRes.didYouMean != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: InkWell(
                onTap: () {
                  _searchCtrl.text = searchRes.didYouMean!;
                  setState(() => _debouncedQuery = searchRes.didYouMean!);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryAccent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Did you mean: "${searchRes.didYouMean}"? Tap to search',
                    style: const TextStyle(color: AppColors.primaryAccent, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),

          if (searchRes.fallbackAllCategories)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'No matches in $_categoryFilter — showing matches across All Foods',
                  style: const TextStyle(fontSize: 12, color: AppColors.warning, fontWeight: FontWeight.w600),
                ),
              ),
            ),

          // Search Results + Today's Meals
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              children: [
                if (todayMeals.isNotEmpty && _debouncedQuery.isEmpty) ...[
                  const Text("Today's Logged Meals", style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (final meal in todayMeals)
                    Dismissible(
                      key: ValueKey(meal.clientEntryId),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        color: AppColors.danger,
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (_) => ref.read(fitnessControllerProvider.notifier).deleteMeal(meal),
                      child: Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          dense: true,
                          title: Text(meal.foodName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${meal.slot} • ${meal.quantity} ${meal.unitKey} (${meal.gramsResolved}g)'),
                          trailing: Text(
                            '${meal.caloriesKcal.truncate()} kcal\n${CalcEngine.formatMetric(meal.proteinG, "macro")}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                ],

                Text(
                  _debouncedQuery.isEmpty ? 'Quick Picks & Staples' : 'Search Results (${searchRes.results.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                if (searchRes.results.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No foods matched. Try another term.')),
                  )
                else
                  for (final hit in searchRes.results)
                    _FoodHitTile(
                      hit: hit,
                      units: state.foodUnitsByFood[hit.food.foodId] ?? const [],
                      onTap: () => _openPortionSheet(context, hit.food, state.foodUnitsByFood[hit.food.foodId] ?? const [], selectedDate),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openPortionSheet(
    BuildContext context,
    FoodItem food,
    List<FoodUnitItem> foodUnits,
    DateTime logDate,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PortionUnitSheet(
        food: food,
        foodUnits: foodUnits,
        onLog: (slot, qty, unitKey) async {
          await ref.read(fitnessControllerProvider.notifier).logMeal(
                date: logDate,
                slot: slot,
                food: food,
                quantity: qty,
                unitKey: unitKey,
              );
        },
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double current;
  final double target;
  final String unit;
  final Color color;

  const _MacroBar({
    required this.label,
    required this.current,
    required this.target,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ${current == current.truncateToDouble() ? current.truncate() : current}/${target.truncate()} $unit',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            color: color,
            backgroundColor: context.sem.border,
          ),
        ),
      ],
    );
  }
}

class _FoodHitTile extends StatelessWidget {
  final SearchHit hit;
  final List<FoodUnitItem> units;
  final VoidCallback onTap;

  const _FoodHitTile({
    required this.hit,
    required this.units,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final f = hit.food;
    final isVerified = f.verificationStatus.startsWith('VERIFIED');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        title: _HighlightedName(text: f.foodName, ranges: hit.highlightRanges),
        subtitle: Text(
          '${f.categoryTag} • ${f.caloriesKcal.truncate()} kcal • P ${f.proteinG}g / C ${f.carbsG}g / F ${f.fatG}g${units.isNotEmpty ? " • ${units.length} units" : ""}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: (isVerified ? AppColors.optimal : AppColors.warning).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            isVerified ? 'Verified Ref' : 'Recipe Est.',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isVerified ? AppColors.optimal : AppColors.warning,
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightedName extends StatelessWidget {
  final String text;
  final List<List<int>> ranges;

  const _HighlightedName({required this.text, required this.ranges});

  @override
  Widget build(BuildContext context) {
    if (ranges.isEmpty) {
      return Text(text, style: const TextStyle(fontWeight: FontWeight.w600));
    }
    final spans = <TextSpan>[];
    int cursor = 0;
    for (final r in ranges) {
      final start = r[0].clamp(0, text.length);
      final end = r[1].clamp(0, text.length);
      if (start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, start)));
      }
      if (end > start) {
        spans.add(TextSpan(
          text: text.substring(start, end),
          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryAccent),
        ));
      }
      cursor = end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return RichText(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style.copyWith(fontWeight: FontWeight.w600),
        children: spans,
      ),
    );
  }
}

class _PortionUnitSheet extends StatefulWidget {
  final FoodItem food;
  final List<FoodUnitItem> foodUnits;
  final Future<void> Function(String slot, double qty, String unitKey) onLog;

  const _PortionUnitSheet({
    required this.food,
    required this.foodUnits,
    required this.onLog,
  });

  @override
  State<_PortionUnitSheet> createState() => _PortionUnitSheetState();
}

class _PortionUnitSheetState extends State<_PortionUnitSheet> {
  String _slot = 'Breakfast';
  late String _selectedUnitKey;
  double _qty = 1.0;
  final _qtyCtrl = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _selectedUnitKey = widget.foodUnits.isNotEmpty ? widget.foodUnits.first.unitKey : 'g';
    if (_selectedUnitKey == 'g') {
      _qty = 100.0;
      _qtyCtrl.text = '100';
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unitMap = <String, double>{
      for (final u in widget.foodUnits) u.unitKey.toLowerCase(): u.gramsPerUnit,
    };
    final unitChoices = <({String key, String label})>[
      for (final u in widget.foodUnits) (key: u.unitKey, label: u.unitLabel),
      (key: 'g', label: 'Grams (g)'),
      (key: 'kg', label: 'Kilograms (kg)'),
    ];

    ScaledFoodMacros? preview;
    try {
      if (_qty > 0) {
        preview = CalcEngine.calculateFoodMacros(widget.food, _qty, _selectedUnitKey, unitMap);
      }
    } catch (_) {}

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.food.foodName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _slot,
                  decoration: const InputDecoration(labelText: 'Meal Slot'),
                  items: const ['Pre-Workout', 'Breakfast', 'Lunch', 'Snack', 'Dinner']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setState(() => _slot = v ?? 'Breakfast'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedUnitKey,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: unitChoices
                      .map((u) => DropdownMenuItem(value: u.key, child: Text(u.label)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedUnitKey = v ?? 'g'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Quantity'),
            onChanged: (v) => setState(() => _qty = double.tryParse(v) ?? 0.0),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (final chip in const [
                (label: '0.5x', qty: 0.5, forceG: false),
                (label: '1x', qty: 1.0, forceG: false),
                (label: '1.5x', qty: 1.5, forceG: false),
                (label: '2x', qty: 2.0, forceG: false),
                (label: '100g', qty: 100.0, forceG: true),
                (label: '150g', qty: 150.0, forceG: true),
              ])
                ActionChip(
                  label: Text(chip.label),
                  onPressed: () {
                    setState(() {
                      if (chip.forceG) _selectedUnitKey = 'g';
                      _qty = chip.qty;
                      _qtyCtrl.text = chip.qty.toString();
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (preview != null)
            Card(
              color: context.sem.subtleSurface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text(
                      '${preview.gramsResolved == preview.gramsResolved.truncateToDouble() ? preview.gramsResolved.truncate() : preview.gramsResolved}g',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text('${preview.caloriesKcal.truncate()} kcal', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryAccent)),
                    Text('P ${preview.proteinG}g', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.optimal)),
                    Text('C ${preview.carbsG}g'),
                    Text('F ${preview.fatG}g'),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: preview == null
                  ? null
                  : () async {
                      await widget.onLog(_slot, _qty, _selectedUnitKey);
                      if (context.mounted) Navigator.of(context).pop();
                    },
              child: const Text('Log Meal Item'),
            ),
          ),
        ],
      ),
    );
  }
}
