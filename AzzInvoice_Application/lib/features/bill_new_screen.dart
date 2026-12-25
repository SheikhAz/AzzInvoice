// screens/BillNew.jsx: create or edit a bill in a wide glass dialog, with a live sheet preview.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/models/business.dart';
import '../core/models/invoice.dart';
import '../core/models/product.dart';
import '../core/services/gst.dart';
import '../core/services/gst_lookup.dart';
import '../core/services/quick.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/gstin_lookup.dart';
import '../core/widgets/invoice_sheet.dart';
import '../core/widgets/modal.dart';
import '../core/widgets/payment_date.dart';
import '../core/widgets/ui.dart';
import '../state/online.dart';
import '../state/store.dart';

final _decimalOnly = FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'));
final _digitsOnly = FilteringTextInputFormatter.digitsOnly;

const _modes = ['Cash', 'UPI', 'Bank', 'Cheque'];

/// JavaScript's String(number).
String _numText(num n) {
  final v = n.toDouble();
  if (!v.isFinite) return '0';
  if (v == v.truncateToDouble()) return v.toInt().toString();
  return v.toString();
}

String _isoNow() {
  final d = DateTime.now().toUtc();
  String p2(int n) => '$n'.padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${p2(d.month)}-${p2(d.day)}'
      'T${p2(d.hour)}:${p2(d.minute)}:${p2(d.second)}.${d.millisecond.toString().padLeft(3, '0')}Z';
}

Customer _cust(
  Customer c, {
  String? id,
  String? legalName,
  String? tradeName,
  String? gstin,
  String? address,
  String? stateCode,
  String? phone,
}) => Customer(
  id: id ?? c.id,
  legalName: legalName ?? c.legalName,
  tradeName: tradeName ?? c.tradeName,
  gstin: gstin ?? c.gstin,
  address: address ?? c.address,
  stateCode: stateCode ?? c.stateCode,
  phone: phone ?? c.phone,
  gstStatus: c.gstStatus,
  sample: c.sample,
);

String _statusOf(Customer c, String draftStatus) =>
    draftStatus.isNotEmpty ? draftStatus : (c.gstStatus ?? '');

class _Line {
  const _Line({
    this.key,
    required this.productId,
    required this.name,
    required this.hsn,
    required this.unit,
    required this.pack,
    required this.qty,
    required this.rate,
    required this.discount,
    required this.gst,
  });

  final String? key;
  final String productId, name, hsn, unit, pack, qty, rate, discount;
  final double gst;

  _Line copyWith({String? qty, String? rate, String? discount, double? gst}) => _Line(
    key: key,
    productId: productId,
    name: name,
    hsn: hsn,
    unit: unit,
    pack: pack,
    qty: qty ?? this.qty,
    rate: rate ?? this.rate,
    discount: discount ?? this.discount,
    gst: gst ?? this.gst,
  );

  InvoiceItem toItem() => InvoiceItem(
    key: key,
    productId: productId,
    name: name,
    hsn: hsn,
    unit: unit,
    pack: pack,
    qty: numOf(qty),
    rate: numOf(rate),
    discount: numOf(discount),
    gst: gst,
  );
}

class _Draft {
  const _Draft({
    required this.mode,
    required this.date,
    required this.vehicle,
    required this.customer,
    required this.items,
    required this.payStatus,
    required this.paidAmt,
    required this.payMode,
    required this.gstStatus,
    this.payDate = '',
  });

  /// When the money was received. Empty means today.
  final String payDate;
  final String mode, date, vehicle, payStatus, paidAmt, payMode, gstStatus;
  final Customer customer;
  final List<_Line> items;

  _Draft copyWith({
    String? mode,
    String? date,
    String? vehicle,
    Customer? customer,
    List<_Line>? items,
    String? payStatus,
    String? paidAmt,
    String? payMode,
    String? gstStatus,
    String? payDate,
  }) => _Draft(
    mode: mode ?? this.mode,
    date: date ?? this.date,
    vehicle: vehicle ?? this.vehicle,
    customer: customer ?? this.customer,
    items: items ?? this.items,
    payStatus: payStatus ?? this.payStatus,
    paidAmt: paidAmt ?? this.paidAmt,
    payMode: payMode ?? this.payMode,
    gstStatus: gstStatus ?? this.gstStatus,
    payDate: payDate ?? this.payDate,
  );
}

_Draft _initialDraft({
  required Map<String, String> query,
  required List<Invoice> invoices,
  required List<Customer> customers,
  required Business biz,
}) {
  final base = _Draft(
    mode: biz.nonGst ? 'simple' : 'gst',
    date: todayISO(),
    vehicle: '',
    customer: const Customer(),
    items: const [],
    payStatus: 'pending',
    paidAmt: '',
    payMode: 'Cash',
    gstStatus: '',
  );
  final editId = query['edit'] ?? '';
  final srcId = editId.isNotEmpty ? editId : (query['copy'] ?? '');
  final src = srcId.isEmpty ? null : invoices.where((i) => i.id == srcId).firstOrNull;
  if (src != null) {
    final paid = src.payments.fold<double>(0, (a, p) => a + p.amount);
    final items = [
      for (final i in src.items)
        _Line(
          key: i.key,
          productId: i.productId,
          name: i.name,
          hsn: i.hsn,
          unit: i.unit,
          pack: i.pack,
          qty: _numText(i.qty),
          rate: _numText(i.rate),
          discount: _numText(i.discount),
          gst: i.gst,
        ),
    ];
    if (editId.isNotEmpty) {
      return _Draft(
        mode: src.mode,
        date: src.date,
        vehicle: src.vehicle,
        customer: src.customer,
        items: items,
        payStatus: paid >= src.calc.grand ? 'paid' : (paid > 0 ? 'partial' : 'pending'),
        paidAmt: paid > 0 && paid < src.calc.grand ? _numText(paid) : '',
        payMode: src.payments.isNotEmpty ? src.payments.first.mode : 'Cash',
        gstStatus: base.gstStatus,
        payDate: src.payments.isEmpty || src.payments.first.date == todayISO() ? '' : src.payments.first.date,
      );
    }
    return base.copyWith(mode: src.mode, vehicle: src.vehicle, customer: src.customer, items: items);
  }
  final cid = query['customer'] ?? '';
  final c = cid.isEmpty ? null : customers.where((x) => x.id == cid).firstOrNull;
  return c == null ? base : base.copyWith(customer: c);
}

List<Customer> _recents(List<Customer> customers, List<Invoice> invoices) {
  final last = <String, String>{};
  for (final i in invoices) {
    final id = i.customer.id;
    if (id.isNotEmpty && !last.containsKey(id)) last[id] = i.date;
  }
  final indexed = [for (final (i, c) in customers.indexed) (i, c)];
  indexed.sort((a, b) {
    final cmp = (last[b.$2.id] ?? '').compareTo(last[a.$2.id] ?? '');
    return cmp != 0 ? cmp : a.$1 - b.$1;
  });
  return [for (final e in indexed.take(4)) e.$2];
}

class NewBillScreen extends ConsumerStatefulWidget {
  const NewBillScreen({super.key});

  @override
  ConsumerState<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends ConsumerState<NewBillScreen> {
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    if (!mounted || _opened) return;
    _opened = true;
    final q = GoRouterState.of(context).uri.queryParameters;
    final s = ref.read(storeProvider);
    if (s.business == null) {
      _opened = false;
      return;
    }
    final editId = q['edit'] ?? '';
    final editing = editId.isEmpty ? null : s.shop.invoices.where((i) => i.id == editId).firstOrNull;
    final closeTo = editing != null ? '/invoice/${editing.id}' : '/';
    final to = await showAppModal<String>(
      context,
      builder: (ctx) => BillNewDialog(
        key: ValueKey('${q['edit'] ?? ''}|${q['copy'] ?? ''}|${q['customer'] ?? ''}'),
        query: q,
        initialStep: q['step'] == '2' ? 2 : 1,
      ),
    );
    if (!mounted) return;
    ref.read(navProvider).go(to ?? closeTo);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class BillNewDialog extends ConsumerStatefulWidget {
  const BillNewDialog({super.key, required this.query, this.initialStep = 1});

  final Map<String, String> query;
  final int initialStep;

  @override
  ConsumerState<BillNewDialog> createState() => _BillNewDialogState();
}

class _BillNewDialogState extends ConsumerState<BillNewDialog> {
  late _Draft _draft;
  late int _step = widget.initialStep == 2 ? 2 : 1;
  Map<String, String> _err = {};
  bool _saving = false;
  String _cq = '';
  String _pq = '';

  final _scroll = ScrollController();
  final _legalFocus = FocusNode();
  final _gstinFocus = FocusNode();
  final _stateFocus = FocusNode();
  final _itemsErrKey = GlobalKey();
  final _paidErrKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final s = ref.read(storeProvider);
    _draft = _initialDraft(
      query: widget.query,
      invoices: s.shop.invoices,
      customers: s.shop.customers,
      biz: s.business ?? const Business(id: ''),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    _legalFocus.dispose();
    _gstinFocus.dispose();
    _stateFocus.dispose();
    super.dispose();
  }

  bool _has(String key) => (_err[key] ?? '').isNotEmpty;

  Future<GstLookupResult> _lookup(String v) =>
      lookupGstin(v, token: ref.read(storeProvider).token, online: ref.read(onlineProvider).value ?? true);

  void _clearErr(String key) {
    if (!_has(key)) return;
    setState(() => _err = {..._err}..remove(key));
  }

  void _next() {
    final c = _draft.customer;
    final gst = _draft.mode == 'gst';
    final er = <String, String>{
      if (c.legalName.trim().isEmpty) 'legalName': 'Enter the customer\u2019s legal name',
      if (gst && !checkGstin(c.gstin).ok) 'gstin': 'A GST invoice needs a valid GSTIN',
      if (c.stateCode.isEmpty) 'stateCode': 'Choose the state, it decides CGST+SGST or IGST',
    };
    setState(() => _err = er);
    if (er.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (er.containsKey('legalName')) {
          _legalFocus.requestFocus();
        } else if (er.containsKey('stateCode')) {
          _stateFocus.requestFocus();
        } else if (er.containsKey('gstin')) {
          _gstinFocus.requestFocus();
        }
      });
      return;
    }
    ref.read(navProvider).setQuery({'step': '2'});
    setState(() => _step = 2);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _back() {
    ref.read(navProvider).setQuery({'step': ''});
    setState(() => _step = 1);
  }

  InvoiceCalc _calcFor(Business biz, Customer customer) => calcInvoice(
    items: [for (final l in _draft.items) l.toItem()],
    mode: _draft.mode,
    bizState: biz.stateCode,
    custState: customer.stateCode,
  );

  void _generate(Business biz, Invoice? editing) {
    final items = [for (final l in _draft.items) l.toItem()];
    final calc = _calcFor(biz, _draft.customer);
    final er = <String, String>{
      if (items.isEmpty)
        'items': 'Add at least one product'
      else if (items.any((i) => !(i.qty > 0) || !(i.rate > 0)))
        'items': 'Every item needs a quantity and a rate above zero',
    };
    if (_draft.payStatus == 'partial') {
      final amt = numOf(_draft.paidAmt);
      if (!(amt > 0 && amt < calc.grand)) er['paid'] = 'Enter an amount below ${inr(calc.grand)}';
    }
    if (er.isNotEmpty) {
      setState(() {
        _err = er;
        _saving = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final key = er.containsKey('items') ? _itemsErrKey : _paidErrKey;
        final ctx = key.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(ctx, alignment: 0.5, duration: Motion.short, curve: Motion.easeOut);
        }
      });
      return;
    }

    setState(() => _saving = true);
    final c0 = _draft.customer;
    final gs = _statusOf(c0, _draft.gstStatus);
    final customer = Customer(
      id: c0.id.isEmpty ? uid('cus') : c0.id,
      legalName: c0.legalName,
      tradeName: c0.tradeName,
      gstin: c0.gstin,
      address: c0.address,
      stateCode: c0.stateCode,
      phone: c0.phone,
      gstStatus: gs.isEmpty ? null : gs,
      sample: c0.sample,
    );
    final amount = _draft.payStatus == 'paid'
        ? calc.grand
        : _draft.payStatus == 'partial'
        ? numOf(_draft.paidAmt)
        : 0.0;
    final inv = Invoice(
      id: editing?.id ?? uid('inv'),
      number: editing?.number ?? invoiceNumber(biz.prefix, biz.next),
      date: _draft.date,
      mode: _draft.mode,
      customer: customer,
      vehicle: _draft.vehicle,
      items: items,
      calc: calcInvoice(
        items: items,
        mode: _draft.mode,
        bizState: biz.stateCode,
        custState: customer.stateCode,
      ),
      payments: paymentsFor(
        previous: editing?.payments ?? const [],
        amount: amount,
        date: _draft.payDate.isEmpty ? todayISO() : _draft.payDate,
        mode: _draft.payMode,
      ),
      createdAt: _isoNow(),
    );
    ref.read(storeProvider.notifier).update((s) => s.saveInvoice(inv, customer: customer, bump: editing == null));
    final toast = ToastHost.of(context);
    toast.show(editing == null ? '${inv.number} created' : '${inv.number} updated');
    Navigator.of(context).pop('/invoice/${inv.id}');
  }

  void _pickCustomer(Customer x) {
    setState(() {
      _draft = _draft.copyWith(customer: x, gstStatus: x.gstStatus ?? '');
      _err = {};
      _cq = '';
    });
  }

  void _onLookup(GstLookupResult r) {
    setState(() {
      final cust = _cust(
        _draft.customer,
        stateCode: r.stateCode,
        legalName: r.legalName.isNotEmpty ? r.legalName : null,
        tradeName: r.tradeName.isNotEmpty ? r.tradeName : null,
        address: r.address.isNotEmpty ? r.address : null,
      );
      _draft = _draft.copyWith(customer: cust, gstStatus: r.status);
    });
  }

  void _addProduct(Product p) {
    setState(() {
      _draft = _draft.copyWith(
        items: [
          ..._draft.items,
          _Line(
            key: uid('ln'),
            productId: p.id,
            name: p.name,
            hsn: p.hsn,
            unit: p.unit,
            pack: p.pack,
            qty: '1',
            rate: _numText(p.price),
            discount: '0',
            gst: p.gst ?? 18,
          ),
        ],
      );
      _err = {..._err}..remove('items');
      _pq = '';
    });
  }

  void _updateLine(int i, _Line line) {
    setState(() {
      _draft = _draft.copyWith(
        items: [for (var n = 0; n < _draft.items.length; n++) n == i ? line : _draft.items[n]],
      );
    });
  }

  void _removeLine(int i) {
    setState(() {
      _draft = _draft.copyWith(items: [for (var n = 0; n < _draft.items.length; n++) if (n != i) _draft.items[n]]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final business = ref.watch(storeProvider.select((s) => s.business));
    final customers = ref.watch(storeProvider.select((s) => s.shop.customers));
    final products = ref.watch(storeProvider.select((s) => s.shop.products));
    final invoices = ref.watch(storeProvider.select((s) => s.shop.invoices));
    if (business == null) return const SizedBox.shrink();

    final editId = widget.query['edit'] ?? '';
    final editing = editId.isEmpty ? null : invoices.where((i) => i.id == editId).firstOrNull;
    final number = editing != null ? editing.number : invoiceNumber(business.prefix, business.next);
    final calc = _calcFor(business, _draft.customer);
    final closeTo = editing != null ? '/invoice/${editing.id}' : '/';
    final twoCol = MediaQuery.sizeOf(context).width >= Breakpoints.wide;
    final liveInv = Invoice(
      id: '',
      number: number,
      date: _draft.date,
      mode: _draft.mode,
      customer: _draft.customer,
      vehicle: _draft.vehicle,
      calc: calc,
      items: [for (final l in _draft.items) l.toItem()],
    );

    final form = _step == 1
        ? _step1(context, business: business, customers: customers, invoices: invoices, number: number)
        : _step2(context, products: products, calc: calc);

    final body = twoCol
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.lg,
            children: [
              Expanded(flex: 100, child: form),
              Expanded(
                flex: 105,
                child: Semantics(
                  label: 'Bill preview',
                  child: InvoiceSheet(inv: liveInv, biz: business, paper: 'a4', live: true),
                ),
              ),
            ],
          )
        : form;

    return AppModal(
      title: editing != null ? 'Edit ${editing.number}' : 'Create new bill',
      wide: true,
      bodyController: _scroll,
      onClose: () => Navigator.of(context).pop(closeTo),
      total: _step == 2 ? (label: 'Total', value: '₹${inr(calc.grand)}') : null,
      actions: _step == 1
          ? [
              AppButton(label: 'Cancel', onPressed: () => Navigator.of(context).pop(closeTo)),
              AppButton(label: 'Next: add items', variant: ButtonVariant.ink, onPressed: _next),
            ]
          : [
              AppButton(label: 'Back', onPressed: _back),
              AppButton(
                label: editing != null ? 'Save changes' : 'Generate bill',
                variant: ButtonVariant.ink,
                busy: _saving,
                onPressed: _saving ? null : () => _generate(business, editing),
              ),
            ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [_Steps(step: _step), body],
      ),
    );
  }

  Widget _step1(
    BuildContext context, {
    required Business business,
    required List<Customer> customers,
    required List<Invoice> invoices,
    required String number,
  }) {
    final c = context.colors;
    final cust = _draft.customer;
    final gst = _draft.mode == 'gst';

    Widget pickerList(List<Widget> children) => Container(
      padding: const EdgeInsets.all(Space.x2s),
      decoration: BoxDecoration(
        color: c.cotton,
        border: Border.all(color: c.rule2),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );

    Widget pickerButton(VoidCallback onPressed, Widget Function(BuildContext, bool, bool) builder) => Pressable(
      onPressed: onPressed,
      builder: (ctx, hovered, pressed) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.xs),
        decoration: BoxDecoration(
          color: pressed ? c.paper3 : (hovered ? c.paper2 : Colors.transparent),
          borderRadius: BorderRadius.circular(Radii.input),
        ),
        child: builder(ctx, hovered, pressed),
      ),
    );

    final q = _cq.toLowerCase();
    final hits = q.isEmpty
        ? const <Customer>[]
        : customers
              .where((x) => [x.legalName, x.tradeName, x.phone, x.gstin].any((v) => v.toLowerCase().contains(q)))
              .take(5)
              .toList();
    final recent = _recents(customers, invoices);

    final stateOptions = <Option<String>>[
      const Option('', 'Choose state'),
      for (final s in kStateList) Option(s.code, '${s.code} ${s.name}'),
    ];
    final stateValue = stateOptions.any((o) => o.value == cust.stateCode) ? cust.stateCode : '';
    final stateHint = cust.stateCode.isNotEmpty
        ? 'Tax on this bill: ${gst ? (cust.stateCode != business.stateCode ? 'IGST' : 'CGST + SGST') : 'none'}'
        : 'It decides CGST + SGST or IGST';

    final billNo = CustomPaint(
      painter: _DashPainter(c.rule2, Radii.input),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: Space.sm),
        child: Text(number, style: AppText.mono(c.print)),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        FormSection(
          number: 1,
          title: 'Bill details',
          children: [
            if (!business.nonGst)
              Segmented<String>(
                showLabel: true,
                label: 'Bill type',
                value: _draft.mode,
                options: const [Option('gst', 'GST invoice'), Option('simple', 'Simple bill')],
                onChanged: (v) => setState(() => _draft = _draft.copyWith(mode: v)),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.sm,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const FieldLabel('Invoice number'),
                      const SizedBox(height: Space.x2s),
                      billNo,
                    ],
                  ),
                ),
                Expanded(
                  child: AppField(
                    label: 'Date',
                    child: AppDateField(
                      value: _draft.date,
                      onChanged: (v) => setState(() => _draft = _draft.copyWith(date: v)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        FormSection(
          number: 2,
          title: 'Who is it for?',
          children: [
            if (customers.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const FieldLabel('Pick a saved customer'),
                  const SizedBox(height: Space.x2s),
                  AppInput(
                    value: _cq,
                    placeholder: 'Search by name, phone or GSTIN',
                    keyboardType: TextInputType.webSearch,
                    onChanged: (v) => setState(() => _cq = v),
                  ),
                  if (_cq.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.sm, bottom: Space.x2s),
                      child: pickerList([
                        if (hits.isNotEmpty)
                          for (final x in hits)
                            pickerButton(
                              () => _pickCustomer(x),
                              (_, _, _) => Row(
                                spacing: Space.md,
                                children: [
                                  Expanded(
                                    child: Text(
                                      x.tradeName.isNotEmpty ? x.tradeName : x.legalName,
                                      style: AppText.body(c.print),
                                    ),
                                  ),
                                  Text(
                                    x.gstin.isNotEmpty ? x.gstin : x.phone,
                                    maxLines: 1,
                                    style: AppText.mono(c.muted),
                                  ),
                                ],
                              ),
                            )
                        else
                          Padding(
                            padding: const EdgeInsets.all(Space.sm),
                            child: Text('No saved customer matches', style: AppText.body(c.muted, size: FontSizes.sm)),
                          ),
                      ]),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: Space.xs),
                      child: Semantics(
                        container: true,
                        label: 'Recent customers',
                        child: Wrap(
                          spacing: Space.xs,
                          runSpacing: Space.xs,
                          children: [
                            for (final x in recent)
                              AppChip(
                                label: x.tradeName.isNotEmpty ? x.tradeName : x.legalName,
                                small: true,
                                selected: cust.id == x.id,
                                onPressed: () => _pickCustomer(x),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            if (gst) ...[
              GstinLookup(
                label: 'Distributor GSTIN',
                value: cust.gstin,
                status: _statusOf(cust, _draft.gstStatus),
                focusNode: _gstinFocus,
                lookup: _lookup,
                onChange: (v) {
                  setState(() => _draft = _draft.copyWith(customer: _cust(cust, gstin: v)));
                  _clearErr('gstin');
                },
                onResult: _onLookup,
              ),
              if (_has('gstin')) FieldMessage(error: _err['gstin']),
            ],
            AppField(
              label: 'Legal name',
              error: _err['legalName'],
              child: AppInput(
                value: cust.legalName,
                focusNode: _legalFocus,
                invalid: _has('legalName'),
                onChanged: (v) => setState(() => _draft = _draft.copyWith(customer: _cust(cust, legalName: v))),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.sm,
              children: [
                Expanded(
                  child: AppField(
                    label: 'Trade name (optional)',
                    child: AppInput(
                      value: cust.tradeName,
                      onChanged: (v) => setState(() => _draft = _draft.copyWith(customer: _cust(cust, tradeName: v))),
                    ),
                  ),
                ),
                Expanded(
                  child: AppField(
                    label: 'Phone',
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        AppInput(
                          value: cust.phone,
                          mono: true,
                          keyboardType: TextInputType.number,
                          inputFormatters: [_digitsOnly, LengthLimitingTextInputFormatter(10)],
                          prefix: const SizedBox(width: Space.xl - Space.sm - Space.xs),
                          onChanged: (v) => setState(() => _draft = _draft.copyWith(customer: _cust(cust, phone: v))),
                        ),
                        IgnorePointer(
                          child: Padding(
                            padding: const EdgeInsets.only(left: Space.sm),
                            child: Text('+91', style: AppText.body(c.muted)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        FormSection(
          number: 3,
          title: 'Where is it going?',
          last: true,
          children: [
            AppField(
              label: 'State',
              error: _err['stateCode'],
              hint: stateHint,
              child: AppSelect<String>(
                value: stateValue,
                focusNode: _stateFocus,
                invalid: _has('stateCode'),
                options: stateOptions,
                onChanged: (v) => setState(() => _draft = _draft.copyWith(customer: _cust(cust, stateCode: v))),
              ),
            ),
            AppField(
              label: 'Address (optional)',
              child: AppInput(
                value: cust.address,
                lines: 2,
                onChanged: (v) => setState(() => _draft = _draft.copyWith(customer: _cust(cust, address: v))),
              ),
            ),
            AppField(
              label: 'Transport or vehicle number (optional)',
              child: AppInput(
                value: _draft.vehicle,
                textCapitalization: TextCapitalization.characters,
                onChanged: (v) => setState(() => _draft = _draft.copyWith(vehicle: v.toUpperCase())),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _step2(BuildContext context, {required List<Product> products, required InvoiceCalc calc}) {
    final c = context.colors;
    final gst = _draft.mode == 'gst';
    final q = _pq.toLowerCase();
    final hits = products
        .where((p) => q.isEmpty || [p.name, p.brand, p.hsn, p.shade].any((v) => v.toLowerCase().contains(q)))
        .take(5)
        .toList();
    final itemsError = _err['items'] ?? '';
    final lines = _draft.items;

    Widget pickerList(List<Widget> children) => Container(
      padding: const EdgeInsets.all(Space.x2s),
      decoration: BoxDecoration(
        color: c.cotton,
        border: Border.all(color: c.rule2),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );

    final searchField = KeyedSubtree(
      key: _itemsErrKey,
      child: AppField(
        label: 'Search your catalog',
        error: itemsError.isEmpty ? null : itemsError,
        child: AppInput(
          value: _pq,
          placeholder: 'Name, brand, HSN or shade',
          keyboardType: TextInputType.webSearch,
          invalid: itemsError.isNotEmpty,
          prefix: Padding(
            padding: const EdgeInsets.only(right: Space.x3s),
            child: AppIcon(AppIcons.search, size: 18, color: c.muted),
          ),
          onChanged: (v) => setState(() => _pq = v),
        ),
      ),
    );

    final productList = Padding(
      padding: const EdgeInsets.only(top: Space.xs, bottom: Space.x2s),
      child: Semantics(
        container: true,
        label: 'Products to add',
        child: pickerList([
          if (hits.isNotEmpty)
            for (final p in hits)
              Pressable(
                onPressed: () => _addProduct(p),
                builder: (ctx, hovered, pressed) => Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.xs),
                  decoration: BoxDecoration(
                    color: pressed ? c.paper3 : (hovered ? c.paper2 : Colors.transparent),
                    borderRadius: BorderRadius.circular(Radii.input),
                  ),
                  child: Row(
                    spacing: Space.md,
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: p.name, style: AppText.body(c.print)),
                              TextSpan(
                                text: ' ${p.pack.isNotEmpty ? '${p.pack} ${p.unit}' : p.unit}',
                                style: AppText.body(c.muted),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: Space.xs,
                        children: [
                          Text('₹${inr(p.price)}', style: AppText.mono(c.print)),
                          AppIcon(AppIcons.plus, size: 16, color: c.print),
                        ],
                      ),
                    ],
                  ),
                ),
              )
          else
            Padding(
              padding: const EdgeInsets.all(Space.sm),
              child: Text(
                products.isNotEmpty
                    ? 'No product matches'
                    : 'Your catalog is empty. Add products from the Products tab.',
                style: AppText.body(c.muted, size: FontSizes.sm),
              ),
            ),
        ]),
      ),
    );

    final sections = <Widget>[
      FormSection(
        number: 1,
        title: 'Add products',
        children: [searchField, productList],
      ),
    ];

    if (lines.isNotEmpty) {
      sections.add(
        FormSection(
          number: 2,
          title: 'Quantity and rate',
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                for (var i = 0; i < lines.length; i++) _lineCard(context, i, lines[i], calc, gst: gst),
              ],
            ),
          ],
        ),
      );

      final totalRows = <Widget>[
        _totalRow(context, 'Subtotal', inr(calc.gross)),
        _totalRow(context, 'Total discount', '-${inr(calc.discount)}'),
        if (gst) _totalRow(context, 'Tax', inr(calc.tax)),
        _totalRow(context, 'Round off', '${calc.roundOff > 0 ? '+' : ''}${inr(calc.roundOff)}'),
        Container(
          margin: const EdgeInsets.only(top: Space.xs),
          padding: const EdgeInsets.only(top: Space.xs),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.ink))),
          child: Row(
            spacing: Space.md,
            children: [
              Expanded(child: Text('Grand total', style: AppText.body(c.ink, size: FontSizes.xl, weight: FontWeight.w600))),
              Text('₹${inr(calc.grand)}', style: AppText.mono(c.ink, size: FontSizes.xl)),
            ],
          ),
        ),
      ];

      final bizStateName = kStates[ref.read(storeProvider).business?.stateCode] ?? 'your state';
      final custStateName = kStates[_draft.customer.stateCode] ?? '';
      final why = calc.inter
          ? 'Sold from $bizStateName to $custStateName: IGST applies.'
          : 'Sold within $bizStateName: tax splits into CGST and SGST.';

      sections.add(
        FormSection(
          number: 3,
          title: 'Tax',
          children: [
            if (gst) ...[
              Text(why, style: AppText.body(c.muted, size: FontSizes.sm)),
              _TaxTable(calc: calc),
            ] else
              Text('Simple bill: no tax lines.', style: AppText.body(c.muted, size: FontSizes.sm)),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.x2s, children: totalRows),
          ],
        ),
      );
    }

    final paidField = AppField(
      label: 'Amount paid',
      error: _err['paid'],
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          AppInput(
            value: _draft.paidAmt,
            mono: true,
            fontSize: FontSizes.lg,
            minHeight: 48,
            invalid: _has('paid'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_decimalOnly],
            prefix: const SizedBox(width: Space.lg - Space.sm - Space.xs),
            onChanged: (v) => setState(() => _draft = _draft.copyWith(paidAmt: v)),
          ),
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.only(left: Space.sm),
              child: Text('₹', style: AppText.body(c.muted)),
            ),
          ),
        ],
      ),
    );

    sections.add(
      FormSection(
        number: lines.isNotEmpty ? 4 : 2,
        title: 'Payment',
        last: true,
        children: [
          Choice<String>(
            label: 'Status',
            value: _draft.payStatus,
            options: const [Option('paid', 'Paid'), Option('partial', 'Partial'), Option('pending', 'On credit')],
            onChanged: (v) => setState(() => _draft = _draft.copyWith(payStatus: v, payDate: '')),
          ),
          if (_draft.payStatus == 'partial') KeyedSubtree(key: _paidErrKey, child: paidField),
          if (_draft.payStatus != 'pending')
            Choice<String>(
              label: 'Paid by',
              value: _draft.payMode,
              options: [for (final m in _modes) Option(m, m)],
              onChanged: (v) => setState(() => _draft = _draft.copyWith(payMode: v)),
            ),
          if (_draft.payStatus != 'pending')
            PaymentDate(value: _draft.payDate, onChanged: (v) => setState(() => _draft = _draft.copyWith(payDate: v))),
        ],
      ),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.lg, children: sections);
  }

  Widget _totalRow(BuildContext context, String label, String value) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.md,
      children: [
        Expanded(child: Text(label, style: AppText.body(c.muted))),
        Text(value, style: AppText.mono(c.ink)),
      ],
    );
  }

  Widget _lineCard(BuildContext context, int i, _Line it, InvoiceCalc calc, {required bool gst}) {
    final c = context.colors;
    final sub = <String>[
      if (gst && it.hsn.isNotEmpty) 'HSN ${it.hsn}',
      if (it.pack.isNotEmpty) '${it.pack} ${it.unit}',
      if (gst) 'GST ${_numText(it.gst)}%',
    ].join(', ');
    final taxable = i < calc.lines.length ? calc.lines[i].taxable : 0.0;

    Widget money({required bool end}) => AppField(
      label: end ? 'Discount' : 'Rate',
      showMessage: false,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          AppInput(
            value: end ? it.discount : it.rate,
            mono: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_decimalOnly],
            prefix: end ? null : const SizedBox(width: Space.lg - Space.sm - Space.xs),
            suffix: end ? const SizedBox(width: Space.lg - Space.sm - Space.xs) : null,
            onChanged: end
                ? (v) {
                    final digits = v.replaceAll(RegExp('[^0-9.]'), '');
                    final n = numOf(digits);
                    final clamped = n > 100 ? 100.0 : n;
                    _updateLine(i, it.copyWith(discount: _numText(clamped)));
                  }
                : (v) => _updateLine(i, it.copyWith(rate: v)),
          ),
          if (end)
            Positioned(
              right: Space.sm,
              top: 0,
              bottom: 0,
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text('%', style: AppText.body(c.muted)),
              ),
            )
          else
            IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.only(left: Space.sm),
                child: Text('₹', style: AppText.body(c.muted)),
              ),
            ),
        ],
      ),
    );

    final gstValue = _numText(it.gst);
    final gstOptions = [for (final g in kGstSlabs) Option('$g', '$g%')];
    if (!gstOptions.any((o) => o.value == gstValue)) {
      gstOptions.add(Option(gstValue, '$gstValue%'));
    }

    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: c.cotton.withValues(alpha: 0.55),
        border: Border.all(color: c.rule2),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.sm,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(it.name, style: AppText.body(c.print, weight: FontWeight.w600)),
                    if (sub.isNotEmpty) Text(sub, style: AppText.body(c.muted, size: FontSizes.sm)),
                  ],
                ),
              ),
              AppButton(
                variant: ButtonVariant.bare,
                icon: AppIcons.x,
                semanticLabel: 'Remove ${it.name}',
                onPressed: () => _removeLine(i),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, box) {
              final w = (box.maxWidth - Space.sm) / 2;
              return Wrap(
                spacing: Space.sm,
                runSpacing: Space.sm,
                children: [
                  SizedBox(
                    width: w,
                    child: AppField(
                      label: 'Quantity',
                      showMessage: false,
                      child: _Stepper(
                        value: it.qty,
                        name: it.name,
                        onChanged: (v) => _updateLine(i, it.copyWith(qty: v)),
                      ),
                    ),
                  ),
                  SizedBox(width: w, child: money(end: false)),
                  SizedBox(width: w, child: money(end: true)),
                  if (gst)
                    SizedBox(
                      width: w,
                      child: AppField(
                        label: 'GST',
                        showMessage: false,
                        child: AppSelect<String>(
                          value: gstValue,
                          options: gstOptions,
                          onChanged: (v) => _updateLine(i, it.copyWith(gst: double.parse(v))),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Container(
            padding: const EdgeInsets.only(top: Space.xs),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: c.rule))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.x2s,
              children: [
                if (gst) ...[
                  _totalRow(context, 'Taxable value', '₹${inr(taxable)}'),
                  _totalRow(context, 'GST ${_numText(it.gst)}%', '₹${inr(calc.lines[i].tax)}'),
                  _totalRow(context, 'Total with GST', '₹${inr(calc.lines[i].amount)}'),
                ] else
                  _totalRow(context, 'Line total', '₹${inr(taxable)}'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget item(int n, String label) {
      final on = step == n;
      return Container(
        padding: const EdgeInsets.only(bottom: Space.x2s),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: on ? c.ink : Colors.transparent, width: 2)),
        ),
        child: Text(
          label,
          style: AppText.body(on ? c.ink : c.muted, size: FontSizes.sm, weight: on ? FontWeight.w500 : FontWeight.w400),
        ),
      );
    }

    return Semantics(
      container: true,
      label: 'Progress',
      child: Row(
        spacing: Space.lg,
        children: [item(1, '1 Customer'), item(2, '2 Items and tax')],
      ),
    );
  }
}

class _TaxTable extends StatelessWidget {
  const _TaxTable({required this.calc});
  final InvoiceCalc calc;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final inter = calc.inter;

    Widget head(String label, {bool right = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.x2s),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule2))),
      alignment: right ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        label,
        maxLines: 1,
        style: AppText.body(c.muted, size: FontSizes.sm, weight: FontWeight.w500),
      ),
    );

    Widget cell(String text, {bool right = false, bool mono = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.x2s),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule))),
      alignment: right ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        style: mono ? AppText.mono(c.print, size: FontSizes.sm) : AppText.body(c.print, size: FontSizes.sm),
      ),
    );

    Widget row(List<Widget> cells) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
        );
    const f = [13, 14, 8, 12, 12];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row([
          Expanded(flex: f[0], child: head('HSN')),
          Expanded(flex: f[1], child: head('Taxable', right: true)),
          Expanded(flex: f[2], child: head('Rate', right: true)),
          if (inter)
            Expanded(flex: 18, child: head('IGST', right: true))
          else ...[
            Expanded(flex: f[3], child: head('CGST', right: true)),
            Expanded(flex: f[4], child: head('SGST', right: true)),
          ],
        ]),
        for (final h in calc.hsn)
          row([
            Expanded(flex: f[0], child: cell(h.hsn, mono: true)),
            Expanded(flex: f[1], child: cell(inr(h.taxable), right: true, mono: true)),
            Expanded(flex: f[2], child: cell('${_numText(h.rate)}%', right: true, mono: true)),
            if (inter)
              Expanded(flex: 18, child: cell(inr(h.igst), right: true, mono: true))
            else ...[
              Expanded(flex: f[3], child: cell(inr(h.cgst), right: true, mono: true)),
              Expanded(flex: f[4], child: cell(inr(h.sgst), right: true, mono: true)),
            ],
          ]),
      ],
    );
  }
}

/// `.stepper`: minus, a centred value, plus.
class _Stepper extends StatefulWidget {
  const _Stepper({required this.value, required this.onChanged, required this.name});
  final String value, name;
  final ValueChanged<String> onChanged;

  @override
  State<_Stepper> createState() => _StepperState();
}

class _StepperState extends State<_Stepper> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(_Stepper old) {
    super.didUpdateWidget(old);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_refresh);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final side = isCoarsePointer ? 44.0 : 36.0;

    Widget button(String glyph, String label, VoidCallback onTap) => SizedBox(
      width: side,
      child: Pressable(
        onPressed: onTap,
        radius: 0,
        semanticLabel: label,
        builder: (context, hovered, pressed) => Container(
          color: pressed ? c.paper2 : (hovered ? c.paper3 : Colors.transparent),
          alignment: Alignment.center,
          child: Text(glyph, style: AppText.body(c.ink, size: FontSizes.lg, height: 1)),
        ),
      ),
    );

    return AnimatedContainer(
      duration: Motion.micro,
      curve: Motion.easeOut,
      height: side,
      decoration: BoxDecoration(
        color: c.cotton,
        borderRadius: BorderRadius.circular(Radii.input),
        border: Border.all(color: c.muted),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.input),
        border: Border.all(color: _focus.hasFocus ? c.focus : Colors.transparent, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          button('−', 'One less, ${widget.name}', () {
            final n = numOf(widget.value) - 1;
            widget.onChanged(_numText(n < 1 ? 1 : n));
          }),
          Expanded(
            child: Center(
              child: Semantics(
                label: 'Quantity, ${widget.name}',
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [_decimalOnly],
                  style: AppText.mono(c.print, size: FontSizes.md, height: 1.4),
                  decoration: const InputDecoration.collapsed(hintText: null),
                  onChanged: widget.onChanged,
                ),
              ),
            ),
          ),
          button('+', 'One more, ${widget.name}', () {
            widget.onChanged(_numText(numOf(widget.value) + 1));
          }),
        ],
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color, this.radius);
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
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
  bool shouldRepaint(_DashPainter old) => old.color != color || old.radius != radius;
}
