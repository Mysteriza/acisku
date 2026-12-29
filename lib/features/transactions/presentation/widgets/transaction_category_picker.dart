import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/format/icons.dart';
import '../../../../core/theme/metrics.dart';

/// Two-column category grid with a bounded first page and searchable "all"
/// sheet when the user has many categories.
class TransactionCategoryGrid extends StatelessWidget {
  const TransactionCategoryGrid({
    super.key,
    required this.category,
    required this.type,
    required this.activeId,
    required this.onChoose,
    required this.onMore,
    required this.onCreate,
  });

  final AsyncValue<List<Category>> category;
  final String type;
  final String? activeId;
  final ValueChanged<String> onChoose;
  final VoidCallback onMore;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return category.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const Text('Kategori tidak dapat dimuat.'),
      data: (all) {
        final options = [
          for (final k in all)
            if (k.type == type) k,
        ];
        const visibleLimit = 8;
        final visible = options.take(visibleLimit).toList();
        final hasMore = options.length > visible.length;
        final itemCount = visible.length + (hasMore ? 1 : 0) + 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: itemCount,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: Spacing.sm,
            crossAxisSpacing: Spacing.sm,
            childAspectRatio: 3.4,
          ),
          itemBuilder: (context, index) {
            if (index < visible.length) {
              final k = visible[index];
              return _PlotCategory(
                category: k,
                active: activeId == k.id,
                onTap: () => onChoose(k.id),
              );
            }
            if (hasMore && index == visible.length) {
              return _PlotMoreCategory(count: options.length, onTap: onMore);
            }
            return _PlotNewCategory(onTap: onCreate);
          },
        );
      },
    );
  }
}

/// Opens the searchable sheet containing every category of the active type.
Future<String?> showCategoryPickerSheet(
  BuildContext context, {
  required List<Category> list,
  required String? active,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SafeArea(
      top: false,
      child: _SheetCategoryPicker(list: list, active: active),
    ),
  );
}

/// Searchable sheet showing every category of the active type.
class _SheetCategoryPicker extends StatefulWidget {
  const _SheetCategoryPicker({required this.list, required this.active});

  final List<Category> list;
  final String? active;

  @override
  State<_SheetCategoryPicker> createState() => _SheetCategoryPickerState();
}

class _SheetCategoryPickerState extends State<_SheetCategoryPicker> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final query = _query.trim().toLowerCase();
    final results = [
      for (final k in widget.list)
        if (query.isEmpty || k.name.toLowerCase().contains(query)) k,
    ];
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final sheetHeight = (availableHeight * 0.68).clamp(0.0, 680.0);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: sheetHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            0,
            Spacing.lg,
            Spacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Semua kategori',
                      style: themeData.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              TextField(
                controller: _search,
                decoration: InputDecoration(
                  hintText: 'Cari kategori',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Bersihkan pencarian',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: Spacing.sm),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Text(
                          'Tidak ada kategori yang cocok.',
                          style: themeData.textTheme.bodySmall,
                        ),
                      )
                    : ListView.builder(
                        itemCount: results.length,
                        itemBuilder: (_, i) {
                          final k = results[i];
                          final color = Color(k.color);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                iconFrom(k.icon),
                                size: 18,
                                color: color,
                              ),
                            ),
                            title: Text(k.name),
                            trailing: widget.active == k.id
                                ? Icon(
                                    Icons.check_circle,
                                    color: themeData.colorScheme.primary,
                                  )
                                : null,
                            onTap: () => Navigator.of(context).pop(k.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tile that opens the full searchable category list.
class _PlotMoreCategory extends StatelessWidget {
  const _PlotMoreCategory({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.control),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: themeData.colorScheme.outline),
        ),
        child: Row(
          children: [
            Icon(
              Icons.apps,
              size: 18,
              color: themeData.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                'Semua ($count)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: themeData.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two-column category grid with icon badges and select marks.
class _PlotCategory extends StatelessWidget {
  const _PlotCategory({
    required this.category,
    required this.active,
    required this.onTap,
  });

  final Category category;
  final bool active;

  /// `null` means the plot cannot be used yet; the plot appears dim.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final color = Color(category.color);

    return Opacity(
      // Plots that have not been used appear dim, not just silent.
      opacity: onTap == null ? 0.45 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.control),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
          decoration: BoxDecoration(
            color: active
                ? themeData.colorScheme.primaryContainer
                : themeData.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(Radii.control),
            border: Border.all(
              color: active
                  ? themeData.colorScheme.primary
                  : themeData.colorScheme.outline,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(iconFrom(category.icon), size: 15, color: color),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: themeData.textTheme.bodySmall,
                ),
              ),
              if (active)
                Icon(
                  Icons.check,
                  size: 16,
                  color: themeData.colorScheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "New category" tile at the end of the category list.
class _PlotNewCategory extends StatelessWidget {
  const _PlotNewCategory({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.control),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: themeData.colorScheme.outline),
        ),
        child: Row(
          children: [
            Icon(
              Icons.add,
              size: 18,
              color: themeData.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                'Kategori baru',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: themeData.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
