// screens/Products.jsx: product list, brand chips, add/edit dialog.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/models/invoice.dart' show numOf;
import '../core/models/product.dart';
import '../core/services/gst.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/modal.dart';
import '../core/widgets/shell.dart';
import '../core/widgets/ui.dart';
import '../state/store.dart';

const _packs = <String, List<int>>{
  'Litre': [1, 4, 10, 20],
  'ML': [100, 200, 500],
  'Kg': [1, 5, 10, 20, 40],
  'Piece': [1, 6, 12],
  'Tin': [1, 4, 10],
  'Bucket': [10, 20],
  'Carton': [6, 12, 24],
};
const _hsnCodes = ['3208', '3209', '3210', '3214', '3814'];

String _numText(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

final _decimalOnly = FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'));

Widget _cell(int flex, Widget child, {bool right = false}) => Expanded(
  flex: flex,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.sm),
    child: Align(alignment: right ? Alignment.centerRight : Alignment.centerLeft, heightFactor: 1, child: child),
  ),
);

/// Column widths of `.tbl--products` at the 1072 column, and the actions cell.
double _actionsWidth(BuildContext context) {
  final width = PageWidth.maybeOf(context) ?? 1072;
  final minWidth = 2 * (isCoarsePointer ? 48.0 : 40.0) + 2 * Space.sm;
  return (width * 172 / 1072).clamp(minWidth, double.infinity);
}

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsState();
}

class _ProductsState extends ConsumerState<ProductsScreen> {
  String? _openEdit;

  void _syncDialog(String editId, Product? editing) {
    if (editId == _openEdit) return;
    if (editId.isEmpty || (editId != 'new' && editing == null)) {
      _openEdit = null;
      return;
    }
    _openEdit = editId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _openDialog(editId, editing));
  }

  Future<void> _openDialog(String editId, Product? editing) async {
    if (!mounted) return;
    final current = GoRouterState.of(context).uri.queryParameters['edit'] ?? '';
    if (current != editId) {
      _openEdit = null;
      return;
    }
    final store = ref.read(storeProvider.notifier);
    final nav = ref.read(navProvider);
    await showAppModal<void>(
      context,
      builder: (ctx) => ProductDialog(
        key: ValueKey(editId),
        initial: editing,
        isNew: editId == 'new',
        onClose: () => Navigator.of(ctx).pop(),
        onSave: (product) {
          store.update((s) => s.saveProduct(product));
          Navigator.of(ctx).pop();
        },
      ),
    );
    _openEdit = null;
    if (mounted && nav.location.contains('edit=')) nav.setQuery({'edit': ''});
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(storeProvider.select((s) => s.shop.products));
    final query = GoRouterState.of(context).uri.queryParameters;
    final nav = ref.read(navProvider);
    final store = ref.read(storeProvider.notifier);
    final toast = ToastHost.of(context);

    final q = (query['q'] ?? '').toLowerCase();
    final brand = query['brand'] ?? '';
    final editId = query['edit'] ?? '';
    Product? editing;
    if (editId.isNotEmpty && editId != 'new') {
      editing = products.where((p) => p.id == editId).firstOrNull;
    }
    _syncDialog(editId, editing);

    final brands = <String>{for (final p in products) if (p.brand.isNotEmpty) p.brand}.toList();
    final rows = [
      for (final p in products)
        if ((brand.isEmpty || p.brand == brand) &&
            (q.isEmpty || [p.name, p.brand, p.hsn, p.shade].any((v) => v.toLowerCase().contains(q))))
          p,
    ];

    final screen = MediaQuery.sizeOf(context).width;
    final stacked = (screen - 2 * wrapInset(screen)) <= Breakpoints.tableStack;

    void remove(Product p) {
      store.update((s) => s.deleteProduct(p.id));
      toast.show('Deleted ${p.name}', action: (label: 'Undo', run: () => store.update((s) => s.restoreProduct(p))));
    }

    final head = <Widget>[
      PageHead(
        title: 'Products',
        action: AppButton(
          label: 'Add product',
          icon: AppIcons.plus,
          variant: ButtonVariant.ink,
          onPressed: () => nav.setQuery({'edit': 'new'}),
        ),
      ),
      AppToolbar(
        search: SearchInput(
          value: query['q'] ?? '',
          placeholder: 'Name, brand, HSN or shade',
          onChanged: (v) => nav.setQuery({'q': v}),
        ),
        trailing: brands.length > 1
            ? Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: [
                  AppChip(label: 'All brands', selected: brand.isEmpty, onPressed: () => nav.setQuery({'brand': ''})),
                  for (final b in brands)
                    AppChip(label: b, selected: brand == b, onPressed: () => nav.setQuery({'brand': b})),
                ],
              )
            : null,
      ),
      if (products.isEmpty)
        EmptyState(
          title: 'No products yet',
          message: 'Add each paint with its HSN code, pack size and price. GST is added when you make a bill.',
          actions: [
            AppButton(
              label: 'Add your first product',
              icon: AppIcons.plus,
              variant: ButtonVariant.ink,
              onPressed: () => nav.setQuery({'edit': 'new'}),
            ),
          ],
        )
      else if (rows.isEmpty)
        const EmptyState(title: 'No match', message: 'Try another name, brand or HSN.'),
    ];

    return PageScroll(
      slivers: [
        SliverList.list(children: head),
        if (rows.isNotEmpty)
          SliverList.builder(
            itemCount: rows.length + (stacked ? 0 : 1),
            itemBuilder: (context, i) {
              if (!stacked && i == 0) return const _ProductsHeader();
              final p = rows[stacked ? i : i - 1];
              return _ProductRow(
                key: ValueKey(p.id),
                product: p,
                stacked: stacked,
                onEdit: () => nav.setQuery({'edit': p.id}),
                onDelete: () => remove(p),
              );
            },
          ),
      ],
    );
  }
}

class _ProductsHeader extends StatelessWidget {
  const _ProductsHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget th(String label) => Text(
      label,
      maxLines: 1,
      style: AppText.body(c.muted, size: FontSizes.sm, weight: FontWeight.w500),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.rule2)),
      ),
      child: Row(
        children: [
          _cell(407, th('Product')),
          _cell(103, th('HSN')),
          _cell(167, th('Pack')),
          _cell(223, th('Price before GST'), right: true),
          SizedBox(width: _actionsWidth(context)),
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    super.key,
    required this.product,
    required this.stacked,
    required this.onEdit,
    required this.onDelete,
  });

  final Product product;
  final bool stacked;
  final VoidCallback onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = product;
    final sub = [p.brand, p.shade].where((v) => v.isNotEmpty).join(', ');
    final pack = p.pack.isNotEmpty ? '${p.pack} ${p.unit}' : p.unit;
    final hsn = p.hsn.isEmpty ? 'None' : p.hsn;
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton(variant: ButtonVariant.bare, icon: AppIcons.edit, semanticLabel: 'Edit ${p.name}', onPressed: onEdit),
        AppButton(variant: ButtonVariant.bare, icon: AppIcons.trash, semanticLabel: 'Delete ${p.name}', onPressed: onDelete),
      ],
    );

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(p.name, style: AppText.body(c.ink, weight: FontWeight.w500)),
        if (sub.isNotEmpty) Text(sub, style: AppText.body(c.muted, size: FontSizes.sm)),
      ],
    );
    final amount = Text('₹${inr(p.price)}', maxLines: 1, style: AppText.mono(c.gain));

    if (stacked) {
      Widget labelled(String label, String value, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: Space.x3s,
        children: [
          Text(label, style: AppText.mono(c.muted, size: FontSizes.xs)),
          Text(value, style: AppText.mono(color, size: FontSizes.sm)),
        ],
      );
      return Container(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 80 + Space.md + 112, child: main),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topRight, child: amount),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(width: 80, child: labelled('HSN', hsn, c.info)),
                const SizedBox(width: Space.md),
                SizedBox(width: 112, child: labelled('Pack', pack, c.wait)),
                const SizedBox(width: Space.md),
                Expanded(child: Align(alignment: Alignment.centerRight, child: actions)),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule))),
      child: Row(
        children: [
          _cell(407, main),
          _cell(103, Text(hsn, maxLines: 1, style: AppText.mono(c.info))),
          _cell(167, Text(pack, maxLines: 1, style: AppText.mono(c.wait))),
          _cell(223, amount, right: true),
          SizedBox(
            width: _actionsWidth(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.sm),
              child: Align(alignment: Alignment.centerRight, heightFactor: 1, child: actions),
            ),
          ),
        ],
      ),
    );
  }
}

class ProductDialog extends StatefulWidget {
  const ProductDialog({
    super.key,
    required this.initial,
    required this.isNew,
    required this.onSave,
    required this.onClose,
  });

  final Product? initial;
  final bool isNew;
  final ValueChanged<Product> onSave;
  final VoidCallback onClose;

  @override
  State<ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<ProductDialog> {
  late final String _id = widget.initial?.id ?? uid('prd');
  late String _name = widget.initial?.name ?? '';
  late String _brand = widget.initial?.brand ?? '';
  late String _hsn = widget.initial?.hsn ?? '';
  late String _unit = widget.initial?.unit ?? 'Litre';
  late String _pack = widget.initial?.pack ?? '';
  late String _price = widget.initial == null ? '' : _numText(widget.initial!.price);
  late String _shade = widget.initial?.shade ?? '';
  Map<String, String> _err = {};

  final _nameFocus = FocusNode(), _priceFocus = FocusNode(), _hsnFocus = FocusNode();

  @override
  void dispose() {
    _nameFocus.dispose();
    _priceFocus.dispose();
    _hsnFocus.dispose();
    super.dispose();
  }

  double get _priceValue => numOf(_price);

  void _submit() {
    final price = _priceValue;
    final err = <String, String>{
      if (_name.trim().isEmpty) 'name': 'Enter the product name',
      if (_hsn.isNotEmpty && !RegExp(r'^\d{4,8}$').hasMatch(_hsn)) 'hsn': 'HSN is 4 to 8 digits',
      if (!(price > 0)) 'price': 'Enter the price of one pack',
    };
    setState(() => _err = err);
    if (err.isNotEmpty) {
      if (err.containsKey('name')) {
        _nameFocus.requestFocus();
      } else if (err.containsKey('price')) {
        _priceFocus.requestFocus();
      } else if (err.containsKey('hsn')) {
        _hsnFocus.requestFocus();
      }
      return;
    }
    widget.onSave(
      Product(
        id: _id,
        name: _name.trim(),
        brand: _brand,
        hsn: _hsn,
        unit: _unit,
        pack: _pack,
        price: price,
        shade: _shade,
        gst: widget.initial?.gst,
        sample: widget.initial?.sample ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final price = _priceValue;
    final packs = _packs[_unit] ?? const <int>[];
    final summaryName = _name.trim().isEmpty ? 'New product' : _name.trim();

    final packQuick = Wrap(
      spacing: Space.xs,
      runSpacing: Space.xs,
      children: [
        for (final n in packs)
          AppChip(
            label: '$n $_unit',
            small: true,
            selected: _pack == '$n',
            onPressed: () => setState(() => _pack = '$n'),
          ),
      ],
    );

    return AppModal(
      title: widget.isNew ? 'Add a product' : 'Edit product',
      onClose: widget.onClose,
      actions: [
        AppButton(label: 'Cancel', onPressed: widget.onClose),
        AppButton(label: widget.isNew ? 'Save product' : 'Save changes', variant: ButtonVariant.ink, onPressed: _submit),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          FormSection(
            number: 1,
            title: 'What is it?',
            children: [
              AppField(
                label: 'Product name',
                error: _err['name'],
                child: AppInput(
                  value: _name,
                  placeholder: 'Interior emulsion, bright white',
                  autofocus: widget.isNew,
                  focusNode: _nameFocus,
                  invalid: _err.containsKey('name'),
                  onChanged: (v) => setState(() => _name = v),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.sm,
                children: [
                  Expanded(
                    child: AppField(
                      label: 'Brand (optional)',
                      child: AppInput(value: _brand, onChanged: (v) => setState(() => _brand = v)),
                    ),
                  ),
                  Expanded(
                    child: AppField(
                      label: 'Shade or batch (optional)',
                      child: AppInput(value: _shade, onChanged: (v) => setState(() => _shade = v)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          FormSection(
            number: 2,
            title: 'How is it sold?',
            children: [
              Choice<String>(
                label: 'Unit',
                value: _unit,
                options: [for (final u in kUnits) Option(u, u)],
                onChanged: (u) => setState(() => _unit = u),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Pack size'),
                  const SizedBox(height: Space.x2s),
                  Row(
                    children: [
                      SizedBox(
                        width: 128,
                        child: AppInput(
                          value: _pack,
                          mono: true,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [_decimalOnly],
                          onChanged: (v) => setState(() => _pack = v),
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      Text(_unit, style: AppText.body(c.muted)),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                  packQuick,
                ],
              ),
              AppField(
                label: 'Price of one pack (before GST)',
                hint: 'GST is added when you make the bill',
                error: _err['price'],
                // .money: the rupee sign sits at the left padding, the value starts at space-lg.
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    AppInput(
                      value: _price,
                      placeholder: '0.00',
                      mono: true,
                      fontSize: FontSizes.lg,
                      minHeight: 48,
                      focusNode: _priceFocus,
                      invalid: _err.containsKey('price'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [_decimalOnly],
                      prefix: const SizedBox(width: Space.lg - Space.sm - Space.xs),
                      onChanged: (v) => setState(() => _price = v),
                    ),
                    IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.only(left: Space.sm),
                        child: Text('₹', style: AppText.body(c.muted)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          FormSection(
            number: 3,
            title: 'HSN code',
            last: true,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppField(
                    label: 'HSN code (optional)',
                    error: _err['hsn'],
                    hint: 'Tap a common paint code, or type your own',
                    child: AppInput(
                      value: _hsn,
                      mono: true,
                      focusNode: _hsnFocus,
                      invalid: _err.containsKey('hsn'),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        TextInputFormatter.withFunction((_, value) {
                          final t = value.text.replaceAll(RegExp(r'\D'), '');
                          final s = t.length > 8 ? t.substring(0, 8) : t;
                          return value.copyWith(text: s, selection: TextSelection.collapsed(offset: s.length));
                        }),
                      ],
                      onChanged: (v) => setState(() => _hsn = v),
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                  Wrap(
                    spacing: Space.xs,
                    runSpacing: Space.xs,
                    children: [
                      for (final h in _hsnCodes)
                        AppChip(
                          label: h,
                          small: true,
                          mono: true,
                          selected: _hsn == h,
                          onPressed: () => setState(() => _hsn = h),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          _DashedBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: Space.x3s,
              children: [
                Text(
                  '$summaryName${_pack.isNotEmpty ? ', $_pack $_unit' : ''}',
                  style: AppText.body(c.ink, size: FontSizes.sm, weight: FontWeight.w600),
                ),
                Text(
                  price > 0 ? '₹${inr(price)} before GST' : 'GST is added on the bill',
                  style: AppText.mono(c.ink, size: FontSizes.sm),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `.pform__sum`: a dashed card with the live product summary.
class _DashedBox extends StatelessWidget {
  const _DashedBox({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DashedPainter(context.colors.rule2),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
      child: child,
    ),
  );
}

class _DashedPainter extends CustomPainter {
  const _DashedPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(Radii.card)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    const dash = 4.0, gap = 3.0;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash > metric.length ? metric.length : d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) => old.color != color;
}
