import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ConsumerState, ConsumerStatefulWidget;
import 'package:material_ui/material_ui.dart';

import '../format/icons.dart';
import '../theme/metrics.dart';
import 'components.dart';

/// Field row that opens the searchable icon picker.
class IconPickerField extends StatelessWidget {
  const IconPickerField({
    super.key,
    required this.icon,
    required this.onChanged,
  });

  final String icon;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    final chosen = await showIconPicker(context, active: icon);
    if (chosen != null && chosen != icon) onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final corner = BorderRadius.circular(Radii.control);

    return Semantics(
      button: true,
      label: 'Pilih ikon, saat ini ${iconLabel(icon)}',
      excludeSemantics: true,
      onTap: () => _pick(context),
      child: Material(
        color: themeData.colorScheme.surfaceContainer,
        borderRadius: corner,
        child: InkWell(
          onTap: () => _pick(context),
          borderRadius: corner,
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.md,
              vertical: Spacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: corner,
              border: Border.all(color: themeData.colorScheme.outline),
            ),
            child: Row(
              children: [
                PlotIcon(icon: icon, active: true, onTap: () => _pick(context)),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Ikon', style: themeData.textTheme.bodyLarge),
                      Text(
                        '${iconLabel(icon)} · Ketuk untuk mencari',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: themeData.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: themeData.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the searchable, grouped icon picker sheet.
Future<String?> showIconPicker(
  BuildContext context, {
  required String active,
  String title = 'Pilih ikon',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SafeArea(
      top: false,
      child: _SheetIconPicker(active: active, title: title),
    ),
  );
}

class _SheetIconPicker extends ConsumerStatefulWidget {
  const _SheetIconPicker({required this.active, required this.title});

  final String active;
  final String title;

  @override
  ConsumerState<_SheetIconPicker> createState() => _SheetIconPickerState();
}

class _SheetIconPickerState extends ConsumerState<_SheetIconPicker> {
  final _search = TextEditingController();
  String _query = '';
  IconGroup? _group;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _group = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final results = searchIcons(_query, group: _group);
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final compact = availableHeight < 420;
    final sheetHeight = (availableHeight * (compact ? 0.95 : 0.82)).clamp(
      0.0,
      760.0,
    );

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
                      widget.title,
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
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari ikon, mis. gaji, listrik, mobil',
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
              if (!compact) ...[
                const SizedBox(height: Spacing.sm),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: Spacing.sm),
                        child: ChoiceChip(
                          label: const Text('Semua'),
                          selected: _group == null,
                          onSelected: (_) => setState(() => _group = null),
                        ),
                      ),
                      for (final group in IconGroup.values)
                        Padding(
                          padding: const EdgeInsets.only(right: Spacing.sm),
                          child: ChoiceChip(
                            label: Text(group.label),
                            selected: _group == group,
                            onSelected: (_) => setState(() => _group = group),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _query.trim().isEmpty
                            ? '${results.length} ikon tersedia'
                            : '${results.length} ikon cocok',
                        style: themeData.textTheme.bodySmall,
                      ),
                    ),
                    if (_query.trim().isNotEmpty || _group != null)
                      TextButton(
                        onPressed: _clearFilters,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: Spacing.sm,
                          ),
                        ),
                        child: const Text('Reset'),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: Spacing.xs),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(Spacing.lg),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_outlined,
                                size: 40,
                                color: themeData.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: Spacing.md),
                              Text(
                                'Tidak ada ikon yang cocok.',
                                textAlign: TextAlign.center,
                                style: themeData.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: Spacing.xs),
                              Text(
                                'Coba kata lain, misalnya "listrik", "gaji", '
                                'atau "mobil".',
                                textAlign: TextAlign.center,
                                style: themeData.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = (constraints.maxWidth / 86)
                              .floor()
                              .clamp(3, 6);
                          return GridView.builder(
                            key: ValueKey('${_group?.name}:$_query'),
                            padding: const EdgeInsets.only(bottom: Spacing.lg),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: Spacing.sm,
                                  crossAxisSpacing: Spacing.sm,
                                  childAspectRatio: 0.84,
                                ),
                            itemCount: results.length,
                            itemBuilder: (_, i) {
                              final choice = results[i];
                              return _IconTile(
                                choice: choice,
                                active: choice.name == widget.active,
                                onTap: () =>
                                    Navigator.of(context).pop(choice.name),
                              );
                            },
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

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.choice,
    required this.active,
    required this.onTap,
  });

  final IconChoice choice;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final scheme = themeData.colorScheme;
    final radius = BorderRadius.circular(Radii.control);

    return Semantics(
      button: true,
      selected: active,
      label: '${choice.label}, ${choice.group.label}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.xs,
            vertical: Spacing.xs,
          ),
          decoration: BoxDecoration(
            color: active ? scheme.primaryContainer : scheme.surfaceContainer,
            borderRadius: radius,
            border: Border.all(
              color: active ? scheme.primary : scheme.outline,
              width: active ? 2 : 1,
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      choice.icon,
                      size: 25,
                      color: active ? scheme.primary : scheme.onSurface,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      choice.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: themeData.textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                        height: 1.15,
                        color: active ? scheme.primary : scheme.onSurface,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (active)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Icon(
                    Icons.check_circle,
                    size: 14,
                    color: scheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
