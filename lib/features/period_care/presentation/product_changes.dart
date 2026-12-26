import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/presentation/calendar_day_sheet.dart' show dayTitle;
import '../application/period_products_controller.dart';
import 'product_widgets.dart';

/// Every change by day, newest first. A tap corrects one.
class ProductChangesScreen extends ConsumerWidget {
  const ProductChangesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wears =
        ref.watch(periodProductsProvider).valueOrNull?.wears ??
        const <ProductWear>[];
    final today = ref.watch(todayProvider);
    final byDay = <DateTime, List<ProductWear>>{};
    for (final wear in wears) {
      (byDay[calendarDay(wear.on)] ??= []).add(wear);
    }
    final days = byDay.keys.toList();
    if (days.isEmpty) {
      return const GlassPageScaffold(
        title: 'All changes',
        children: [
          EmptyState(
            icon: AppIcons.flow,
            title: 'Nothing noted yet',
            message: 'Each change you log is listed here by day.',
          ),
        ],
      );
    }
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: const GlassAppBar(title: Text('All changes')),
      body: LayoutBuilder(
        builder: (context, box) {
          final side =
              AppLayout.pageGutterFor(box.maxWidth) +
              ((box.maxWidth - AppLayout.maxContentWidth) / 2).clamp(0, 999);
          return ListView.separated(
            padding: EdgeInsets.fromLTRB(
              side,
              media.padding.top + kGlassTopBarHeight + AppSpacing.sm,
              side,
              AppSpacing.xxxl + media.padding.bottom,
            ),
            itemCount: days.length,
            separatorBuilder: (_, __) => const SectionGap(),
            itemBuilder: (context, i) => GlassGroup(
              title: dayTitle(days[i], today),
              children: [
                for (final wear in byDay[days[i]]!) _row(context, ref, wear),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, ProductWear wear) {
    final now = ref.read(clockProvider)();
    return ListRow(
      key: ValueKey(wear.id),
      leading: AppSymbol(
        wear.fullness?.symbolOn(wear.product) ?? wear.product.symbol,
        size: 44,
      ),
      title: wear.label,
      subtitle: [
        wear.off == null
            ? 'From ${clockTime(context, wear.on, wear.on)}'
                  '${wear.isWorn ? '' : ', end not known'}'
            : '${clockTime(context, wear.on, wear.on)} to '
                  '${clockTime(context, wear.off!, wear.off!)}, '
                  '${wornFor(wear.wornAt(now))}',
        [
          if (wear.fullness != null) wear.fullness!.label.toLowerCase(),
          if (wear.ml != null) '${wear.ml} ml',
          if (wear.leaked) 'leaked',
          if (wear.clots != null) wear.clots!.label.toLowerCase(),
          if (wear.faint) 'faint or dizzy',
        ].join(', '),
      ].where((line) => line.isNotEmpty).join('\n'),
      onTap: () => showAppSheet<void>(
        context: context,
        title: wear.label,
        child: _WearEditor(id: wear.id),
      ),
    );
  }
}

class _WearEditor extends ConsumerWidget {
  const _WearEditor({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wear = ref
        .watch(periodProductsProvider)
        .valueOrNull
        ?.wears
        .where((w) => w.id == id)
        .firstOrNull;
    if (wear == null) return const SizedBox.shrink();
    final notifier = ref.read(periodProductsProvider.notifier);
    final now = ref.read(clockProvider)();
    Future<void> save(ProductWear next) =>
        trySave(context, () => notifier.save(next));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProductPicker(
          product: wear.product,
          size: wear.size,
          onChanged: (product, size) =>
              save(wear.copyWith(product: product, size: size)),
        ),
        const SizedBox(height: AppSpacing.lg),
        ListRow(
          title: 'Put on',
          value: clockTime(context, wear.on, now),
          onTap: () async {
            final at = await _pickTime(context, wear.on, now, 'Put on');
            if (at == null || !context.mounted) return;
            if (wear.off != null && at.isAfter(wear.off!)) {
              _refuse(context);
              return;
            }
            await save(wear.copyWith(on: at));
          },
        ),
        if (!wear.isWorn)
          ListRow(
            title: 'Came off',
            value: wear.off == null
                ? 'Not known'
                : clockTime(context, wear.off!, now),
            onTap: () async {
              var at = await _pickTime(
                context,
                wear.off ?? wear.on,
                now,
                'Came off',
              );
              if (at == null || !context.mounted) return;
              // Put on at night, off in the morning.
              if (at.isBefore(wear.on)) {
                at = DateTime(
                  at.year,
                  at.month,
                  at.day + 1,
                  at.hour,
                  at.minute, //
                );
              }
              if (at.isAfter(now)) {
                _refuse(context);
                return;
              }
              await save(wear.copyWith(off: at, gone: false));
            },
          ),
        if (!wear.isWorn) ...[
          const SizedBox(height: AppSpacing.lg),
          Text('How full was it?', style: careTitle(context)),
          const SizedBox(height: AppSpacing.sm),
          WearDetails(wear: wear, onChanged: save),
        ],
        const SizedBox(height: AppSpacing.lg),
        GlassButton(
          label: 'Delete this change',
          kind: GlassButtonKind.destructiveGlass,
          expand: true,
          onPressed: () async {
            final before = ref.read(periodProductsProvider).requireValue;
            final page = Navigator.of(context);
            if (!await trySave(context, () => notifier.remove(id))) return;
            if (!page.mounted) return;
            page.pop();
            if (page.context.mounted) {
              showUndoToast(
                page.context,
                message: 'Change deleted',
                onUndo: () => notifier.restore(before),
              );
            }
          },
        ),
      ],
    );
  }

  static void _refuse(BuildContext context) => showAppToast(
    context,
    message: 'It has to come off after it went on, and not in the future.',
    kind: ToastKind.warning,
  );

  /// A time on the day of [from]. Never later than [now].
  static Future<DateTime?> _pickTime(
    BuildContext context,
    DateTime from,
    DateTime now,
    String help,
  ) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(from),
      helpText: help,
    );
    if (time == null) return null;
    final at = DateTime(
      from.year,
      from.month,
      from.day,
      time.hour,
      time.minute, //
    );
    return at.isAfter(now) ? now : at;
  }
}
