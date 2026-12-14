import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

class MacroBuilderModule extends ConsumerStatefulWidget {
  const MacroBuilderModule({super.key});

  @override
  ConsumerState<MacroBuilderModule> createState() => _MacroBuilderModuleState();
}

class _MacroBuilderModuleState extends ConsumerState<MacroBuilderModule> {
  final _searchCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '100');
  Timer? _debounce;
  String _debouncedQuery = '';
  bool _showDropdown = false;
  String _categoryFilter = 'All';
  String _stateFilter = 'All';
  String _selectedSlot = 'Lunch';
  FoodItem? _selectedFood;
  String _selectedUnitKey = 'g';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() {
          _debouncedQuery = val;
          _showDropdown = val.trim().isNotEmpty;
        });
      }
    });
  }

  void _selectFood(FoodItem food, Map<String, List<FoodUnitItem>> foodUnitsByFood) {
    final uList = foodUnitsByFood[food.foodId] ?? const [];
    setState(() {
      _selectedFood = food;
      _searchCtrl.text = food.foodName;
      _showDropdown = false;
      if (uList.isNotEmpty) {
        _selectedUnitKey = uList.first.unitKey.toLowerCase();
        _qtyCtrl.text = '1';
      } else {
        _selectedUnitKey = 'g';
        _qtyCtrl.text = '100';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final engine = ref.watch(foodSearchEngineProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final startDate = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final dayNum = (selectedDate.difference(startDate).inDays + 1).clamp(1, 365);

    final todayLogs = state.nutritionLogs.where((m) => m.logDate == dateStr).toList();
    final totalCal = CalcEngine.roundExact(todayLogs.fold(0.0, (s, e) => s + e.caloriesKcal), 0);
    final totalProt = CalcEngine.roundExact(todayLogs.fold(0.0, (s, e) => s + e.proteinG), 1);
    final effCalTarget = state.effectiveCalorieTargetForDate(dateStr);
    final watchBonus = CalcEngine.roundExact(effCalTarget - state.config.kcalTarget, 0).truncate();

    final categories = <String>{'All', ...state.foods.map((f) => f.categoryTag)}.take(10).toList();
    final searchRes = engine.search(
      query: _debouncedQuery,
      state: _stateFilter == 'All' ? null : _stateFilter.toUpperCase(),
      category: _categoryFilter == 'All' ? null : _categoryFilter,
      limit: 20,
    );

    final activeFood = _selectedFood;
    final units = activeFood == null
        ? const <FoodUnitItem>[]
        : (state.foodUnitsByFood[activeFood.foodId] ?? const <FoodUnitItem>[]);
    final unitMap = <String, double>{
      for (final u in units) u.unitKey.toLowerCase(): u.gramsPerUnit,
    };

    const placeholderFood = FoodItem(
      foodId: '_default',
      foodName: 'Default Food',
      carbsG: 0,
      fatG: 0,
      proteinG: 0,
      caloriesKcal: 0,
      categoryTag: 'General',
    );
    final unitOptions = CalcEngine.unitOptionsForFood(activeFood ?? placeholderFood, units);
    final validUnitKeys = {for (final o in unitOptions) o.key};
    if (!validUnitKeys.contains(_selectedUnitKey)) {
      _selectedUnitKey = 'g';
    }

    ScaledFoodMacros? preview;
    ScaledFoodMacros? per100Preview;
    ScaledFoodMacros? oneUnitPreview;
    double? oneUnitGrams;
    double? protDensity;

    final qtyVal = double.tryParse(_qtyCtrl.text) ?? 0.0;
    if (activeFood != null) {
      per100Preview = CalcEngine.calculateFoodMacros(activeFood, 100, 'g', unitMap, allowStandardUnits: true);
      oneUnitGrams = CalcEngine.resolveSingleUnitWeight(activeFood, unitMap);
      oneUnitPreview = CalcEngine.calculateFoodMacros(activeFood, oneUnitGrams, 'g', unitMap, allowStandardUnits: true);
      protDensity = CalcEngine.proteinDensityPer100Kcal(activeFood);
      if (qtyVal > 0) {
        try {
          preview = CalcEngine.calculateFoodMacros(
            activeFood,
            qtyVal,
            _selectedUnitKey,
            unitMap,
            allowStandardUnits: true,
          );
        } catch (_) {}
      }
    }

    const slots = ['Pre-Workout', 'Breakfast', 'Lunch', 'Snack', 'Dinner'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Caloric Balance Banner
        Card(
          color: AppColors.primaryIndigo.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.local_fire_department, color: AppColors.primaryIndigo),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Caloric Deficit & Macro Builder Zone', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        '${totalCal.truncate()} / ${effCalTarget.truncate()} kcal'
                        '${watchBonus > 0 ? " (+$watchBonus watch)" : ""} • '
                        'Protein ${totalProt}g / ${state.config.proteinTargetG.truncate()}g',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: context.sem.card, borderRadius: BorderRadius.circular(8), border: Border.all(color: context.sem.border)),
                  child: Text('Day $dayNum', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Quick Ingredient Weigher & Food Formula Card (matches Reference Image 2!)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Quick Ingredient Weigher & Food Formula', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    AppPill(
                      icon: Icons.sync,
                      label: 'Auto-sync 365 Meal Log',
                      selected: true,
                      activeColor: AppColors.optimal,
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await ref.read(fitnessControllerProvider.notifier).autoFillMealChecklist(dayNum, selectedDate);
                        messenger.showSnackBar(SnackBar(content: Text('Synced Day $dayNum Meal Log')));
                      },
                    ),
                    OutlinedButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {
                          _debouncedQuery = '';
                          _selectedFood = null;
                          _showDropdown = false;
                        });
                      },
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Category & State Pills
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final st in const ['All', 'Cooked', 'Raw'])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: AppPill(label: st, selected: _stateFilter == st, onTap: () => setState(() => _stateFilter = st)),
                        ),
                      const VerticalDivider(width: 12),
                      for (final cat in categories)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: AppPill(label: cat, selected: _categoryFilter == cat, onTap: () => setState(() => _categoryFilter = cat)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Target Meal Section Selector
                Text('Target Meal Section to Log', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.sem.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in slots)
                      AppPill(label: s, selected: _selectedSlot == s, onTap: () => setState(() => _selectedSlot = s)),
                  ],
                ),
                const SizedBox(height: 12),

                // Food Search Input + Portion Weight + Unit Type + Log Button
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: 310,
                      child: TextField(
                        controller: _searchCtrl,
                        onTap: () => setState(() => _showDropdown = true),
                        onChanged: _onQueryChanged,
                        decoration: InputDecoration(
                          labelText: 'Food Item (${state.foods.length} available)',
                          hintText: 'Search (e.g. Biryani, Chkn, Murgh Makhani)...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _debouncedQuery = '';
                                      _selectedFood = null;
                                      _showDropdown = false;
                                    });
                                  },
                                )
                              : null,
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: _qtyCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Portion / Qty', isDense: true),
                      ),
                    ),
                    SizedBox(
                      width: 225,
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedUnitKey,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Unit Type (11 Units)', isDense: true),
                        items: [
                          for (final opt in unitOptions)
                            DropdownMenuItem(
                              value: opt.key,
                              child: Text(opt.label, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) {
                          final nextKey = v ?? 'g';
                          setState(() {
                            _selectedUnitKey = nextKey;
                            if (nextKey == 'g' && (double.tryParse(_qtyCtrl.text) ?? 0) <= 5) {
                              _qtyCtrl.text = '100';
                            } else if (nextKey != 'g' && (double.tryParse(_qtyCtrl.text) ?? 0) >= 20) {
                              _qtyCtrl.text = '1';
                            }
                          });
                        },
                      ),
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: Text('Log to $_selectedSlot'),
                      onPressed: (activeFood == null || preview == null)
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await ref.read(fitnessControllerProvider.notifier).logMeal(
                                    date: selectedDate,
                                    slot: _selectedSlot,
                                    food: activeFood,
                                    quantity: qtyVal,
                                    unitKey: _selectedUnitKey,
                                  );
                              messenger.showSnackBar(
                                SnackBar(content: Text('Logged ${activeFood.foodName} to $_selectedSlot')),
                              );
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Portion Scale:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.sem.textSecondary)),
                    for (final mult in const [0.5, 1.0, 1.5, 2.0])
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text('${mult == mult.truncateToDouble() ? mult.truncate() : mult}x'),
                        onPressed: () {
                          final base = _selectedUnitKey == 'g' ? 100.0 : 1.0;
                          final next = CalcEngine.roundExact(base * mult, 2);
                          _qtyCtrl.text = next == next.truncateToDouble() ? next.truncate().toString() : next.toString();
                          setState(() {});
                        },
                      ),
                  ],
                ),

                if (searchRes.didYouMean != null) ...[
                  const SizedBox(height: 6),
                  ActionChip(
                    label: Text('Did you mean: "${searchRes.didYouMean}"?'),
                    onPressed: () {
                      _searchCtrl.text = searchRes.didYouMean!;
                      setState(() {
                        _debouncedQuery = searchRes.didYouMean!;
                        _showDropdown = true;
                      });
                    },
                  ),
                ],
                if (searchRes.fallbackAllCategories)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'No matches in $_categoryFilter — showing matches across All Foods',
                      style: const TextStyle(fontSize: 12, color: AppColors.warning, fontWeight: FontWeight.w600),
                    ),
                  ),

                // LIVE FOOD DB RESULTS DROPDOWN (matches Reference Image 2!)
                if (_showDropdown) ...[
                  const SizedBox(height: 8),
                  Material(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(12),
                    elevation: 4,
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 320),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primaryIndigo.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'LIVE FOOD DB RESULTS (${searchRes.results.length})',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.sem.textSecondary),
                              ),
                              InkWell(
                                onTap: () => setState(() => _showDropdown = false),
                                child: Text('Close ✕', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.sem.accent)),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        if (searchRes.results.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('No foods matched your query.'),
                          )
                        else
                          Flexible(
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: searchRes.results.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, idx) {
                                final hit = searchRes.results[idx];
                                final f = hit.food;
                                final isVerified = f.verificationStatus.startsWith('VERIFIED');
                                final fUnits = state.foodUnitsByFood[f.foodId] ?? const [];
                                final fUnitMap = <String, double>{
                                  for (final u in fUnits) u.unitKey.toLowerCase(): u.gramsPerUnit,
                                };
                                final p100 = CalcEngine.calculateFoodMacros(f, 100, 'g', fUnitMap, allowStandardUnits: true);
                                final uW = CalcEngine.resolveSingleUnitWeight(f, fUnitMap);
                                final pUnit = CalcEngine.calculateFoodMacros(f, uW, 'g', fUnitMap, allowStandardUnits: true);
                                final density = CalcEngine.proteinDensityPer100Kcal(f);
                                final uWLabel = uW == uW.truncateToDouble() ? uW.truncate().toString() : uW.toString();
                                return ListTile(
                                  dense: true,
                                  onTap: () => _selectFood(f, state.foodUnitsByFood),
                                  title: Row(
                                    children: [
                                      Flexible(child: _RichFoodTitle(text: f.foodName, ranges: hit.highlightRanges)),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: (isVerified ? AppColors.optimal : AppColors.warning).withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          isVerified ? 'Verified' : 'Est.',
                                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: isVerified ? AppColors.optimal : AppColors.warning),
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: Text(
                                    'Per 100g: ${p100.proteinG}g P • ${p100.caloriesKcal.truncate()} kcal • '
                                    '1 Unit ($uWLabel g): ${pUnit.proteinG}g P • ${pUnit.caloriesKcal.truncate()} kcal • '
                                    '${density}g P / 100 kcal',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  trailing: FilledButton.tonal(
                                    onPressed: () => _selectFood(f, state.foodUnitsByFood),
                                    child: const Text('Select'),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                    ),
                  ),
                ],

                // Live Selected Food Preview (Per-100g + 1-Unit Serving + Protein Density + Scaled Log Amount)
                if (activeFood != null && preview != null && per100Preview != null && oneUnitPreview != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryIndigo.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.primaryIndigo.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              'Selected: ${activeFood.foodName} (${preview.gramsResolved == preview.gramsResolved.truncateToDouble() ? preview.gramsResolved.truncate() : preview.gramsResolved}g)',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${preview.caloriesKcal.truncate()} kcal • P ${preview.proteinG}g • C ${preview.carbsG}g • F ${preview.fatG}g',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryIndigo),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Per 100g: ${per100Preview.caloriesKcal.truncate()} kcal (${per100Preview.proteinG}g P / ${per100Preview.carbsG}g C / ${per100Preview.fatG}g F)',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Text(
                              '1 Unit (${oneUnitGrams == oneUnitGrams!.truncateToDouble() ? oneUnitGrams.truncate() : oneUnitGrams}g): ${oneUnitPreview.caloriesKcal.truncate()} kcal • ${oneUnitPreview.proteinG}g P',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.optimal.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${protDensity ?? 0}g P / 100 kcal',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.optimal),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. Five Meal Slot Cards with tinted headers (matches Reference Image 2!)
        for (int i = 0; i < slots.length; i++)
          _MealSlotCard(
            slot: slots[i],
            tintColor: _slotColors[i],
            items: todayLogs.where((m) => m.slot == slots[i]).toList(),
            isMarkedEaten: _isSlotMarked(state.mealChecklist, dayNum, slots[i]),
            onToggleEaten: () {
              final cur = _isSlotMarked(state.mealChecklist, dayNum, slots[i]);
              final c = ref.read(fitnessControllerProvider.notifier);
              if (slots[i] == 'Pre-Workout') c.toggleMealChecklist(dayNum, preWorkout: !cur);
              if (slots[i] == 'Breakfast') c.toggleMealChecklist(dayNum, breakfast: !cur);
              if (slots[i] == 'Lunch') c.toggleMealChecklist(dayNum, lunch: !cur);
              if (slots[i] == 'Snack') c.toggleMealChecklist(dayNum, snack: !cur);
              if (slots[i] == 'Dinner') c.toggleMealChecklist(dayNum, dinner: !cur);
            },
            onScaleSlot: (mult) => ref.read(fitnessControllerProvider.notifier).scaleMealSlot(selectedDate, slots[i], mult),
            onAddTap: () => setState(() {
              _selectedSlot = slots[i];
              _showDropdown = true;
            }),
          ),
      ],
    );
  }

  static const List<Color> _slotColors = [
    Color(0xFF6366F1), // Pre-Workout
    Color(0xFFD97706), // Breakfast
    Color(0xFF4F46E5), // Lunch
    Color(0xFF059669), // Snack
    Color(0xFF0284C7), // Dinner
  ];

  bool _isSlotMarked(List<MealChecklistRow> list, int dayNum, String slot) {
    final m = list.where((x) => x.dayNumber == dayNum);
    if (m.isEmpty) return false;
    final row = m.first;
    switch (slot) {
      case 'Pre-Workout':
        return row.preWorkout;
      case 'Breakfast':
        return row.breakfast;
      case 'Lunch':
        return row.lunch;
      case 'Snack':
        return row.snack;
      case 'Dinner':
        return row.dinner;
      default:
        return false;
    }
  }
}

class _RichFoodTitle extends StatelessWidget {
  final String text;
  final List<List<int>> ranges;

  const _RichFoodTitle({required this.text, required this.ranges});

  @override
  Widget build(BuildContext context) {
    if (ranges.isEmpty) {
      return Text(text, style: const TextStyle(fontWeight: FontWeight.w600));
    }
    final spans = <TextSpan>[];
    int cursor = 0;
    for (final r in ranges) {
      final s = r[0].clamp(0, text.length);
      final e = r[1].clamp(0, text.length);
      if (s > cursor) spans.add(TextSpan(text: text.substring(cursor, s)));
      if (e > s) {
        spans.add(TextSpan(
          text: text.substring(s, e),
          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryIndigo),
        ));
      }
      cursor = e;
    }
    if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
    return RichText(
      text: TextSpan(style: DefaultTextStyle.of(context).style.copyWith(fontWeight: FontWeight.w600), children: spans),
    );
  }
}

class _MealSlotCard extends ConsumerWidget {
  final String slot;
  final Color tintColor;
  final List<NutritionLogEntry> items;
  final bool isMarkedEaten;
  final VoidCallback onToggleEaten;
  final ValueChanged<double> onScaleSlot;
  final VoidCallback onAddTap;

  const _MealSlotCard({
    required this.slot,
    required this.tintColor,
    required this.items,
    required this.isMarkedEaten,
    required this.onToggleEaten,
    required this.onScaleSlot,
    required this.onAddTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cal = CalcEngine.roundExact(items.fold(0.0, (s, e) => s + e.caloriesKcal), 0).truncate();
    final prot = CalcEngine.roundExact(items.fold(0.0, (s, e) => s + e.proteinG), 1);
    final carbs = CalcEngine.roundExact(items.fold(0.0, (s, e) => s + e.carbsG), 1);
    final fat = CalcEngine.roundExact(items.fold(0.0, (s, e) => s + e.fatG), 1);
    final state = ref.watch(fitnessControllerProvider);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: tintColor.withValues(alpha: 0.08),
              border: Border(bottom: BorderSide(color: tintColor.withValues(alpha: 0.16))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: tintColor,
                          child: Text(slot[0], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(slot.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text('Macro Weight: ${prot}g P • ${carbs}g C • ${fat}g F', style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('$prot g P • $cal kcal', style: TextStyle(fontWeight: FontWeight.w800, color: tintColor)),
                        AppPill(
                          icon: isMarkedEaten ? Icons.check_circle : Icons.check_circle_outline,
                          label: isMarkedEaten ? 'Eaten' : 'Mark Eaten',
                          selected: isMarkedEaten,
                          activeColor: AppColors.optimal,
                          onTap: onToggleEaten,
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.add, size: 15),
                          label: const Text('Add Item'),
                          onPressed: onAddTap,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('SCALE MEAL:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: context.sem.textSecondary)),
                    for (final mult in const [0.5, 1.0, 1.5, 2.0])
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text('${mult == mult.truncateToDouble() ? mult.truncate() : mult}x', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        onPressed: items.isEmpty ? null : () => onScaleSlot(mult),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('0 ingredients logged for $slot yet.', style: Theme.of(context).textTheme.bodySmall),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, idx) {
                final item = items[idx];
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.foodName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${item.quantity} ${item.unitKey} (${item.gramsResolved}g) • P ${item.proteinG}g / C ${item.carbsG}g / F ${item.fatG}g'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${item.caloriesKcal.truncate()} kcal', style: const TextStyle(fontWeight: FontWeight.w700)),
                      IconButton(
                        tooltip: 'Edit logged item',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _openEditLoggedItemDialog(context, ref, state, item),
                      ),
                      IconButton(
                        tooltip: 'Delete logged item',
                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.danger),
                        onPressed: () => ref.read(fitnessControllerProvider.notifier).deleteMeal(item),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _openEditLoggedItemDialog(
    BuildContext context,
    WidgetRef ref,
    FitnessState state,
    NutritionLogEntry item,
  ) async {
    final qtyCtrl = TextEditingController(text: item.quantity.toString());
    try {
      String editSlot = item.slot;
      String editUnit = item.unitKey.toLowerCase();
      final foodMatch = state.foods.where((f) => f.foodId == item.foodId);
      final foodObj = foodMatch.isNotEmpty
          ? foodMatch.first
          : FoodItem(
              foodId: item.foodId,
              foodName: item.foodName,
              carbsG: item.gramsResolved > 0 ? item.carbsG * 100 / item.gramsResolved : item.carbsG,
              fatG: item.gramsResolved > 0 ? item.fatG * 100 / item.gramsResolved : item.fatG,
              proteinG: item.gramsResolved > 0 ? item.proteinG * 100 / item.gramsResolved : item.proteinG,
              caloriesKcal: item.gramsResolved > 0 ? item.caloriesKcal * 100 / item.gramsResolved : item.caloriesKcal,
              categoryTag: 'Custom',
            );
      final units = state.foodUnitsByFood[item.foodId] ?? const <FoodUnitItem>[];
      final options = CalcEngine.unitOptionsForFood(foodObj, units);
      if (!options.any((o) => o.key == editUnit)) {
        editUnit = 'g';
      }

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text('Edit ${item.foodName}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: editSlot,
                  decoration: const InputDecoration(labelText: 'Meal Slot', isDense: true),
                  items: const ['Pre-Workout', 'Breakfast', 'Lunch', 'Snack', 'Dinner']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setLocal(() => editSlot = v ?? editSlot),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Quantity', isDense: true),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: editUnit,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Unit Type', isDense: true),
                  items: [
                    for (final o in options)
                      DropdownMenuItem(value: o.key, child: Text(o.label, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setLocal(() => editUnit = v ?? editUnit),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
            ],
          ),
        ),
      );

      if (ok == true) {
        final nextQty = double.tryParse(qtyCtrl.text) ?? 0.0;
        if (nextQty > 0) {
          await ref.read(fitnessControllerProvider.notifier).updateMeal(
                item,
                slot: editSlot,
                quantity: nextQty,
                unitKey: editUnit,
              );
        }
      }
    } finally {
      qtyCtrl.dispose();
    }
  }
}
