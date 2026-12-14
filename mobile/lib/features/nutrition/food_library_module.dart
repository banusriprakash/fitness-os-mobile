import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

class FoodLibraryModule extends ConsumerStatefulWidget {
  const FoodLibraryModule({super.key});

  @override
  ConsumerState<FoodLibraryModule> createState() => _FoodLibraryModuleState();
}

class _FoodLibraryModuleState extends ConsumerState<FoodLibraryModule> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _debounce;
  String _debouncedQuery = '';
  String _statusFilter = 'All'; // 'All', 'Verified', 'Needs Review'
  bool _tableView = false;
  String _categoryFilter = 'All';
  String _quickTag = 'All';
  String _sortBy = 'protein_density';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final foods = ref.watch(fitnessControllerProvider.select((s) => s.foods));
    final foodUnitsByFood = ref.watch(fitnessControllerProvider.select((s) => s.foodUnitsByFood));
    final engine = ref.watch(foodSearchEngineProvider);
    final selectedDate = ref.watch(selectedDateProvider);

    final effectiveQuery = _debouncedQuery.isNotEmpty
        ? _debouncedQuery
        : (_quickTag == 'Chicken'
            ? 'Chicken'
            : (_quickTag == 'Soya & Veg' ? 'Soya' : (_quickTag == 'South Indian' ? 'Dosa' : '')));

    final res = engine.search(
      query: effectiveQuery,
      category: _categoryFilter == 'All' ? null : _categoryFilter,
      sortBy: _sortBy,
      limit: foods.isEmpty ? 50 : foods.length,
    );

    final hits = res.results.where((h) {
      final isVerified = h.food.verificationStatus.toUpperCase().startsWith('VERIFIED');
      if (_statusFilter == 'Verified' && !isVerified) return false;
      if (_statusFilter == 'Needs Review' && isVerified) return false;
      if (_quickTag == 'High Protein' && h.food.proteinG < 15) return false;
      if (_quickTag == 'Low Calorie' && h.food.caloriesKcal > 150) return false;
      return true;
    }).toList();

    final categories = <String>{'All', ...foods.map((f) => f.categoryTag)}.take(14).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero Header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(colors: [context.sem.heroGradientStart, context.sem.heroGradientEnd]),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Food Library', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              const Text(
                'Verified Reference Data: IFCT 2017 • Open Food Facts India • USDA • Recipe Calc',
                style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final st in const ['All', 'Verified', 'Needs Review'])
                    AppPill(
                      label: st,
                      selected: _statusFilter == st,
                      activeColor: st == 'Verified'
                          ? AppColors.optimal
                          : (st == 'Needs Review' ? AppColors.warning : AppColors.primaryIndigo),
                      onTap: () => setState(() => _statusFilter = st),
                    ),
                  Chip(label: Text('${hits.length} / ${foods.length} Foods')),
                  AppPill(
                    icon: _tableView ? Icons.grid_view : Icons.table_rows_outlined,
                    label: _tableView ? 'Table View' : 'Card Grid (3-Col)',
                    selected: true,
                    activeColor: AppColors.primaryAccent,
                    onTap: () => setState(() => _tableView = !_tableView),
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Custom Food'),
                    onPressed: () => _openAddFoodDialog(context, isRecipe: false),
                  ),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.restaurant_menu, size: 16),
                    label: const Text('+ Custom Recipe'),
                    onPressed: () => _openAddFoodDialog(context, isRecipe: true),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Filter & Search Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final cat in categories)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: AppPill(
                            label: cat,
                            selected: _categoryFilter == cat,
                            onTap: () => setState(() => _categoryFilter = cat),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 260,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) {
                          _debounce?.cancel();
                          _debounce = Timer(const Duration(milliseconds: 250), () {
                            if (mounted) setState(() => _debouncedQuery = v);
                          });
                        },
                        decoration: InputDecoration(
                          hintText: 'Search all foods...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _debouncedQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                        ),
                      ),
                    ),
                    for (final qtag in const ['All', 'High Protein', 'Low Calorie', 'Soya & Veg', 'Chicken', 'South Indian'])
                      AppPill(
                        label: qtag,
                        selected: _quickTag == qtag,
                        onTap: () => setState(() => _quickTag = qtag),
                      ),
                    SizedBox(
                      width: 195,
                      child: DropdownButtonFormField<String>(
                        initialValue: _sortBy,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Sort By', isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'protein_density', child: Text('Highest Protein Density')),
                          DropdownMenuItem(value: 'relevance', child: Text('Search Relevance')),
                        ],
                        onChanged: (v) => setState(() => _sortBy = v ?? 'protein_density'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Virtualized Card Grid (3-Col) OR Virtualized Table View
        if (hits.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No foods match the active filters.')),
            ),
          )
        else if (_tableView)
          Card(
            child: SizedBox(
              height: 620,
              child: ListView.separated(
                controller: _scrollCtrl,
                itemCount: hits.length + 1,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  if (idx == 0) {
                    return Container(
                      color: context.sem.tableHeaderBg,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: const Row(
                        children: [
                          Expanded(flex: 3, child: Text('FOOD / STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                          Expanded(flex: 2, child: Text('PER 100G / 100ML', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                          Expanded(flex: 2, child: Text('1-UNIT SERVING', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                          Expanded(flex: 1, child: Text('DENSITY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                          SizedBox(width: 96, child: Text('LOG', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                        ],
                      ),
                    );
                  }
                  final f = hits[idx - 1].food;
                  final fUnits = foodUnitsByFood[f.foodId] ?? const <FoodUnitItem>[];
                  final uMap = <String, double>{for (final u in fUnits) u.unitKey.toLowerCase(): u.gramsPerUnit};
                  final per100 = CalcEngine.calculateFoodMacros(f, 100, 'g', uMap, allowStandardUnits: true);
                  final unitW = CalcEngine.resolveSingleUnitWeight(f, uMap);
                  final perUnit = CalcEngine.calculateFoodMacros(f, unitW, 'g', uMap, allowStandardUnits: true);
                  final density = CalcEngine.proteinDensityPer100Kcal(f);
                  final isVerified = f.verificationStatus.toUpperCase().startsWith('VERIFIED');
                  final uWLabel = unitW == unitW.truncateToDouble() ? unitW.truncate().toString() : unitW.toString();

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f.foodName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 4,
                                children: [
                                  _Badge(text: isVerified ? 'Verified' : 'Needs Review', color: isVerified ? AppColors.optimal : AppColors.warning),
                                  _Badge(text: f.categoryTag, color: AppColors.primaryAccent),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            '${per100.caloriesKcal.truncate()} kcal\nP ${per100.proteinG}g • C ${per100.carbsG}g • F ${per100.fatG}g',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            '1 unit (${uWLabel}g)\n${perUnit.caloriesKcal.truncate()} kcal • P ${perUnit.proteinG}g',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text('${density}g/100', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.optimal)),
                        ),
                        SizedBox(
                          width: 96,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonal(
                              onPressed: () => _quickLogFood(context, selectedDate, f),
                              child: const Text('+ Log'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 980 ? 3 : (constraints.maxWidth >= 620 ? 2 : 1);
              return SizedBox(
                height: 660,
                child: GridView.builder(
                  controller: _scrollCtrl,
                  itemCount: hits.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 288,
                  ),
                  itemBuilder: (context, idx) {
                    final f = hits[idx].food;
                    final fUnits = foodUnitsByFood[f.foodId] ?? const <FoodUnitItem>[];
                    return _FoodGridCard(
                      food: f,
                      foodUnits: fUnits,
                      onLog: () => _quickLogFood(context, selectedDate, f),
                    );
                  },
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _quickLogFood(BuildContext context, DateTime selectedDate, FoodItem food) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(fitnessControllerProvider.notifier).logMeal(
          date: selectedDate,
          slot: 'Lunch',
          food: food,
          quantity: 100,
          unitKey: 'g',
        );
    messenger.showSnackBar(
      SnackBar(content: Text('Logged 100g ${food.foodName} to Lunch')),
    );
  }

  Future<void> _openAddFoodDialog(BuildContext context, {required bool isRecipe}) async {
    final nameCtrl = TextEditingController();
    final baseWCtrl = TextEditingController(text: isRecipe ? '150' : '100');
    final cCtrl = TextEditingController(text: '20');
    final fCtrl = TextEditingController(text: '5');
    final pCtrl = TextEditingController(text: '10');
    final kCtrl = TextEditingController(text: '165');
    final catCtrl = TextEditingController(text: isRecipe ? 'Custom Recipes' : 'Custom');
    String prep = 'COOKED';

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text(isRecipe ? 'Add Custom Recipe (Per 100g Reference)' : 'Add Custom Food (Atwater Validated)'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(labelText: isRecipe ? 'Recipe Name' : 'Food Name'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Category'))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: baseWCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: '1 Unit Weight (g)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: prep,
                    decoration: const InputDecoration(labelText: 'Prep State'),
                    items: const ['RAW / READY', 'COOKED', 'RAW', 'ROASTED / BAKED']
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => setLocal(() => prep = v ?? 'COOKED'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: cCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Carbs /100g'))),
                      const SizedBox(width: 6),
                      Expanded(child: TextField(controller: fCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fat /100g'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: pCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Protein /100g'))),
                      const SizedBox(width: 6),
                      Expanded(child: TextField(controller: kCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calories /100g'))),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(isRecipe ? 'Save Recipe' : 'Save Food')),
            ],
          ),
        ),
      );

      if (ok == true && nameCtrl.text.trim().isNotEmpty) {
        final c = double.tryParse(cCtrl.text) ?? 0.0;
        final f = double.tryParse(fCtrl.text) ?? 0.0;
        final p = double.tryParse(pCtrl.text) ?? 0.0;
        final kcal = double.tryParse(kCtrl.text) ?? 0.0;
        final baseW = double.tryParse(baseWCtrl.text) ?? 100.0;
        final expKcal = 4 * c + 9 * f + 4 * p;
        final tol = (expKcal * 0.35) > 45 ? (expKcal * 0.35) : 45.0;
        if ((c + f + p) > 100.5 || (kcal - expKcal).abs() > tol) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Failed physical bounds (C+F+P <= 100.5g) or Atwater energy check')),
            );
          }
          return;
        }

        final safeBaseW = baseW > 0 ? baseW : 100.0;
        final wLabel = safeBaseW == safeBaseW.truncateToDouble() ? safeBaseW.truncate().toString() : safeBaseW.toString();
        await ref.read(fitnessControllerProvider.notifier).addCustomFood(
              FoodItem(
                foodId: '${isRecipe ? "RECIPE" : "CUSTOM"}_${DateTime.now().microsecondsSinceEpoch}',
                foodName: nameCtrl.text.trim(),
                defaultUnit: '100g (1 unit = ${wLabel}g)',
                carbsG: c,
                fatG: f,
                proteinG: p,
                caloriesKcal: kcal,
                baseGramWeight: safeBaseW,
                categoryTag: catCtrl.text.trim().isEmpty ? 'Custom' : catCtrl.text.trim(),
                prepTag: prep,
                verificationStatus: 'ESTIMATED_HOMEMADE',
                dataSource: isRecipe ? 'RECIPE_CALC' : 'LABEL',
              ),
            );
      }
    } finally {
      nameCtrl.dispose();
      baseWCtrl.dispose();
      cCtrl.dispose();
      fCtrl.dispose();
      pCtrl.dispose();
      kCtrl.dispose();
      catCtrl.dispose();
    }
  }
}

class _FoodGridCard extends StatelessWidget {
  final FoodItem food;
  final List<FoodUnitItem> foodUnits;
  final VoidCallback onLog;

  const _FoodGridCard({
    required this.food,
    required this.foodUnits,
    required this.onLog,
  });

  @override
  Widget build(BuildContext context) {
    final isVerified = food.verificationStatus.toUpperCase().startsWith('VERIFIED');
    final uMap = <String, double>{
      for (final u in foodUnits) u.unitKey.toLowerCase(): u.gramsPerUnit,
    };
    final per100 = CalcEngine.calculateFoodMacros(food, 100, 'g', uMap, allowStandardUnits: true);
    final unitW = CalcEngine.resolveSingleUnitWeight(food, uMap);
    final perUnit = CalcEngine.calculateFoodMacros(food, unitW, 'g', uMap, allowStandardUnits: true);
    final density = CalcEngine.proteinDensityPer100Kcal(food);
    final uWLabel = unitW == unitW.truncateToDouble() ? unitW.truncate().toString() : unitW.toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                _Badge(text: isVerified ? 'Verified Ref' : 'Needs Review', color: isVerified ? AppColors.optimal : AppColors.warning),
                _Badge(text: food.prepTag, color: AppColors.primaryAccent),
                _Badge(text: '${density}g P/100', color: AppColors.primaryIndigo),
              ],
            ),
            const SizedBox(height: 6),
            Text(food.foodName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Text('${food.categoryTag} • ${uWLabel}g base weight', style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Text('PER 100G / 100ML', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: context.sem.textSecondary)),
            const SizedBox(height: 4),
            Row(
              children: [
                _MiniMacro(label: 'C', val: '${per100.carbsG}g'),
                _MiniMacro(label: 'F', val: '${per100.fatG}g'),
                _MiniMacro(label: 'P', val: '${per100.proteinG}g', highlight: AppColors.optimal),
                _MiniMacro(label: 'Kcal', val: '${per100.caloriesKcal.truncate()}', highlight: AppColors.primaryAccent),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: context.sem.badgeTint,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.sem.accent.withValues(alpha: 0.25)),
              ),
              child: Text(
                '1 Unit (${uWLabel}g): ${perUnit.caloriesKcal.truncate()} kcal • P ${perUnit.proteinG}g • C ${perUnit.carbsG}g • F ${perUnit.fatG}g',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.sem.accent),
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.optimal),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Log to Meal (100g)'),
                onPressed: onLog,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;

  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _MiniMacro extends StatelessWidget {
  final String label;
  final String val;
  final Color? highlight;

  const _MiniMacro({required this.label, required this.val, this.highlight});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: context.sem.textSecondary)),
            Text(val, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: highlight)),
          ],
        ),
      ),
    );
  }
}
