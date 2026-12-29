import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../core/widgets/icon_picker.dart';

/// Manage categories in two tabs: Expenses and Income.
///
/// Default and user-defined categories can be changed and deleted; shift row
/// to the left to delete. The tabs are separated so that there are no two types of categories
/// mixed into one long list.
class CategoryPage extends ConsumerStatefulWidget {
  const CategoryPage({super.key});

  @override
  ConsumerState<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends ConsumerState<CategoryPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  /// The currently active tab determines the new category type.
  String get _typeActive =>
      _tab.index == 0 ? TransactionType.expense : TransactionType.income;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kategori'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Pengeluaran'),
            Tab(text: 'Pemasukan'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSheet(context, _typeActive),
        icon: const Icon(Icons.add),
        label: const Text('Kategori'),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _ListCategory(type: TransactionType.expense),
          _ListCategory(type: TransactionType.income),
        ],
      ),
    );
  }

  void _openSheet(BuildContext context, String type, {Category? start}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        top: false,
        child: _SheetCategory(type: type, start: start),
      ),
    );
  }
}

/// Opens the "New category" sheet for [type] and returns the category id.
///
/// Use the Add Transaction page: users who don't have a category can
/// create it on the spot, then the category is immediately selected.
Future<String?> addCategory(BuildContext context, {required String type}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SafeArea(top: false, child: _SheetCategory(type: type)),
  );
}

/// List of categories for a single type, complete with swipe-to-delete.
///
/// Rows are staged 20 at a time and built lazily so a heavily customized
/// category list does not accumulate every card on screen.
class _ListCategory extends ConsumerStatefulWidget {
  const _ListCategory({required this.type});

  final String type;

  @override
  ConsumerState<_ListCategory> createState() => _ListCategoryState();
}

class _ListCategoryState extends ConsumerState<_ListCategory> {
  static const int _stage = 20;

  int _limit = _stage;

  Future<void> _edit(BuildContext context, Category k) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => SafeArea(
          top: false,
          child: _SheetCategory(type: k.type, start: k),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final category = ref.watch(categoryAllProvider);
    final themeData = Theme.of(context);

    return category.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) =>
          const Center(child: Text('Kategori tidak dapat dimuat.')),
      data: (all) {
        final list = all.where((k) => k.type == widget.type).toList();
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(Spacing.lg),
            child: EmptySection(
              icon: Icons.category_outlined,
              title: 'Belum ada kategori',
              description: 'Tekan tombol Kategori untuk menambah.',
            ),
          );
        }

        final visible = list.take(_limit).toList();
        final hasMore = list.length > visible.length;

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.lg,
            Spacing.lg,
            96,
          ),
          itemCount: 1 + visible.length + (hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: Spacing.md),
                child: Text(
                  'Geser baris ke kiri untuk menghapus.',
                  style: themeData.textTheme.bodySmall,
                ),
              );
            }
            final itemIndex = index - 1;
            if (itemIndex >= visible.length) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: Spacing.sm),
                  child: TextButton.icon(
                    onPressed: () => setState(() => _limit += _stage),
                    icon: const Icon(Icons.expand_more, size: 18),
                    label: Text('Muat $_stage kategori lagi'),
                  ),
                ),
              );
            }
            final k = visible[itemIndex];
            return Padding(
              padding: const EdgeInsets.only(bottom: Spacing.sm),
              child: SwipeDelete(
                itemKey: ValueKey('kategori-${k.id}'),
                confirm: () => confirmSimple(
                  context,
                  title: 'Hapus kategori?',
                  message:
                      'Transaksi lama tetap tersimpan, tetapi "${k.name}" '
                      'hilang dari pilihan baru.',
                ),
                delete: () async {
                  final repo = await ref.read(
                    categoryRepositoryProvider.future,
                  );
                  await repo.delete(k.id);
                },
                child: _RowCategory(
                  k: k,
                  onEdit: (ctx, _, {start}) => _edit(ctx, start ?? k),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// A row of card-shaped categories with colored icon badges.
class _RowCategory extends StatelessWidget {
  const _RowCategory({required this.k, required this.onEdit});

  final Category k;
  final void Function(BuildContext, String, {Category? start}) onEdit;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final color = Color(k.color);

    return SoftCard(
      padding: const EdgeInsets.all(Spacing.md),
      onTap: () => onEdit(context, k.type, start: k),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(iconFrom(k.icon), size: 20, color: color),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k.name, style: themeData.textTheme.bodyLarge),
                if (k.defaultValue)
                  Text('Bawaan', style: themeData.textTheme.bodySmall),
              ],
            ),
          ),
          Icon(
            Icons.edit_outlined,
            size: 18,
            color: themeData.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _SheetCategory extends ConsumerStatefulWidget {
  const _SheetCategory({required this.type, this.start});

  final String type;
  final Category? start;

  @override
  ConsumerState<_SheetCategory> createState() => _SheetCategoryState();
}

class _SheetCategoryState extends ConsumerState<_SheetCategory> {
  late final TextEditingController _name;
  late String _icon;
  late int _color;
  bool _colorOpen = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.start?.name ?? '');
    _icon = widget.start?.icon ?? 'more_horiz';
    _color = widget.start?.color ?? colorAvailable.first;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;

    final repo = await ref.read(categoryRepositoryProvider.future);
    final used = await repo.nameUsed(
      name,
      widget.type,
      exceptId: widget.start?.id,
    );
    if (used) {
      setState(() => _error = 'Nama kategori sudah dipakai.');
      return;
    }

    final id = await repo.save(
      id: widget.start?.id,
      name: name,
      type: widget.type,
      icon: _icon,
      color: _color,
    );
    // The ID is returned so that the transaction form can immediately select the category
    // new ones are created without reopening the list.
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.start == null ? 'Kategori baru' : 'Ubah kategori',
              style: themeData.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _name,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: 'Nama kategori',
                errorText: _error,
              ),
            ),
            const SizedBox(height: Spacing.md),
            IconPickerField(
              icon: _icon,
              onChanged: (name) => setState(() => _icon = name),
            ),
            const SizedBox(height: Spacing.md),
            PartFold(
              title: 'Warna',
              summary: hexColor(_color),
              preview: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Color(_color),
                  shape: BoxShape.circle,
                  border: Border.all(color: themeData.colorScheme.outline),
                ),
              ),
              open: _colorOpen,
              onToggle: () => setState(() => _colorOpen = !_colorOpen),
              child: SelectorColor(
                active: _color,
                onSelect: (color) => setState(() {
                  _color = color;
                  _colorOpen = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.xl),
            FilledButton(onPressed: _save, child: const Text('Simpan')),
            if (widget.start != null)
              TextButton(
                onPressed: () async {
                  final yakin = await confirmSimple(
                    context,
                    title: 'Hapus kategori?',
                    message:
                        'Transaksi lama tetap tersimpan, tetapi kategori ini '
                        'hilang dari pilihan baru.',
                  );
                  if (!yakin || !context.mounted) return;
                  final repo = await ref.read(
                    categoryRepositoryProvider.future,
                  );
                  await repo.delete(widget.start!.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(
                  'Hapus kategori',
                  style: TextStyle(color: themeData.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
