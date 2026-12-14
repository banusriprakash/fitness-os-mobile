// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

class TodaysMealsModule extends ConsumerWidget {
  const TodaysMealsModule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dietMatrix = ref.watch(fitnessControllerProvider.select((s) => s.dietMatrix));
    final foods = ref.watch(fitnessControllerProvider.select((s) => s.foods));
    final controller = ref.read(fitnessControllerProvider.notifier);

    final verifiedNames = <String>{
      for (final f in foods)
        if (f.verificationStatus.toUpperCase().startsWith('VERIFIED'))
          f.foodName.trim().toLowerCase(),
    };

    bool isVerifiedFood(String name) {
      final norm = name.trim().toLowerCase();
      if (verifiedNames.contains(norm)) return true;
      for (final vn in verifiedNames) {
        if (vn.contains(norm) || norm.contains(vn)) return true;
      }
      return false;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Today's Meals", style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    Text(
                      'Planned Blueprint Matrix with live swap ideas & macro estimates',
                      style: TextStyle(fontSize: 12, color: context.sem.textSecondary),
                    ),
                  ],
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Meal Item'),
                  onPressed: () => _openEditDialog(context, ref, null, dietMatrix.length + 1),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (dietMatrix.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Tap Sync Now in the top bar to load your Diet Matrix items.')),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  dataRowMinHeight: 52,
                  dataRowMaxHeight: double.infinity,
                  columnSpacing: 20,
                  columns: const [
                    DataColumn(label: Text('MEAL')),
                    DataColumn(label: Text('FOOD')),
                    DataColumn(label: Text('QUANTITY')),
                    DataColumn(label: Text('TYPE')),
                    DataColumn(label: Text('PROTEIN (G)')),
                    DataColumn(label: Text('CALORIES')),
                    DataColumn(label: Text('ALTERNATIVE SWAP IDEA')),
                    DataColumn(label: Text('ACTIONS')),
                  ],
                  rows: [
                    for (final item in dietMatrix)
                      () {
                        final verified = isVerifiedFood(item.foodName);
                        return DataRow(cells: [
                          DataCell(Text(item.mealSlot, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryAccent))),
                          DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 160, maxWidth: 260),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(item.foodName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (verified ? AppColors.optimal : AppColors.warning).withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        verified ? 'Verified' : 'Est.',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: verified ? AppColors.optimal : AppColors.warning,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          DataCell(Text(item.quantityLabel)),
                          DataCell(Text(item.prepType)),
                          DataCell(Text('${item.proteinG}g')),
                          DataCell(Text('${item.caloriesKcal.truncate()}')),
                          DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 160, maxWidth: 280),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  (item.swapIdea != null && item.swapIdea!.isNotEmpty) ? item.swapIdea! : '-',
                                  softWrap: true,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ),
                          DataCell(Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (item.swapIdea != null && item.swapIdea!.isNotEmpty)
                                IconButton(
                                  tooltip: 'Swap with Alternative',
                                  icon: const Icon(Icons.swap_horiz, size: 18, color: AppColors.optimal),
                                  onPressed: () {
                                    controller.updateDietMatrixItem(DietMatrixEntry(
                                      id: item.id,
                                      itemOrder: item.itemOrder,
                                      mealSlot: item.mealSlot,
                                      foodName: item.swapIdea!,
                                      quantityLabel: item.quantityLabel,
                                      prepType: item.prepType,
                                      proteinG: item.proteinG,
                                      caloriesKcal: item.caloriesKcal,
                                      swapIdea: item.foodName,
                                    ));
                                  },
                                ),
                              IconButton(
                                tooltip: 'Edit Meal Item',
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () => _openEditDialog(context, ref, item, item.itemOrder),
                              ),
                              IconButton(
                                tooltip: 'Delete Meal Item',
                                icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.danger),
                                onPressed: item.id == null ? null : () => controller.deleteDietMatrixItem(item.id!),
                              ),
                            ],
                          )),
                        ]);
                      }(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditDialog(BuildContext context, WidgetRef ref, DietMatrixEntry? existing, int order) async {
    final foodCtrl = TextEditingController(text: existing?.foodName ?? '');
    final qtyCtrl = TextEditingController(text: existing?.quantityLabel ?? '100g');
    final protCtrl = TextEditingController(text: (existing?.proteinG ?? 20).toString());
    final calCtrl = TextEditingController(text: (existing?.caloriesKcal ?? 200).toString());
    final swapCtrl = TextEditingController(text: existing?.swapIdea ?? '');
    try {
      String slot = existing?.mealSlot ?? 'Breakfast';
      String prep = existing?.prepType ?? 'Cooked';

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text(existing == null ? 'Add Meal Item' : 'Edit Meal Item'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: slot,
                    decoration: const InputDecoration(labelText: 'Meal Slot'),
                    items: const ['Pre-Workout', 'Breakfast', 'Lunch', 'Snack', 'Dinner']
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => setLocal(() => slot = v ?? 'Breakfast'),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: foodCtrl, decoration: const InputDecoration(labelText: 'Food')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: qtyCtrl, decoration: const InputDecoration(labelText: 'Quantity'))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: prep,
                          decoration: const InputDecoration(labelText: 'Type'),
                          items: const ['Raw', 'Cooked', 'Food'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                          onChanged: (v) => setLocal(() => prep = v ?? 'Raw'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: protCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Protein (g)'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: calCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calories'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: swapCtrl, decoration: const InputDecoration(labelText: 'Alternative Swap Idea')),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
            ],
          ),
        ),
      );

      if (ok == true && foodCtrl.text.trim().isNotEmpty) {
        final entry = DietMatrixEntry(
          id: existing?.id,
          itemOrder: order,
          mealSlot: slot,
          foodName: foodCtrl.text.trim(),
          quantityLabel: qtyCtrl.text.trim(),
          prepType: prep,
          proteinG: double.tryParse(protCtrl.text) ?? 0.0,
          caloriesKcal: double.tryParse(calCtrl.text) ?? 0.0,
          swapIdea: swapCtrl.text.trim().isEmpty ? null : swapCtrl.text.trim(),
        );
        final ctrl = ref.read(fitnessControllerProvider.notifier);
        if (existing == null) {
          await ctrl.addDietMatrixItem(entry);
        } else {
          await ctrl.updateDietMatrixItem(entry);
        }
      }
    } finally {
      foodCtrl.dispose();
      qtyCtrl.dispose();
      protCtrl.dispose();
      calCtrl.dispose();
      swapCtrl.dispose();
    }
  }
}
