// screens/Customers.jsx: customer list, add/edit dialog, customer profile and credit ledger.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/models/invoice.dart';
import '../core/services/gst.dart';
import '../core/services/gst_lookup.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/gstin_lookup.dart';
import '../core/widgets/invoice_table.dart';
import '../core/widgets/modal.dart';
import '../core/widgets/shell.dart';
import '../core/widgets/ui.dart';
import '../state/online.dart';
import '../state/store.dart';

final _digitsOnly = FilteringTextInputFormatter.digitsOnly;
final _decimalOnly = FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'));

Widget _cell(int flex, Widget child, {bool right = false}) => Expanded(
  flex: flex,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.sm),
    child: Align(alignment: right ? Alignment.centerRight : Alignment.centerLeft, heightFactor: 1, child: child),
  ),
);

Widget _duesum(BuildContext context, String label, double amount) => Text.rich(
  TextSpan(
    children: [
      TextSpan(text: label, style: AppText.body(context.colors.ink, weight: FontWeight.w600)),
      TextSpan(text: '₹${inr(amount)}', style: AppText.mono(context.colors.ink)),
    ],
  ),
);

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersState();
}

class _CustomersState extends ConsumerState<CustomersScreen> {
  bool _addOpen = false;

  Future<GstLookupResult> _lookup(String v) =>
      lookupGstin(v, token: ref.read(storeProvider).token, online: ref.read(onlineProvider).value ?? true);

  void _syncAdd(bool adding) {
    if (adding == _addOpen) return;
    if (!adding) {
      _addOpen = false;
      return;
    }
    _addOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _openAdd());
  }

  Future<void> _openAdd() async {
    if (!mounted || !_addOpen) return;
    if ((GoRouterState.of(context).uri.queryParameters['add'] ?? '') != '1') {
      _addOpen = false;
      return;
    }
    final store = ref.read(storeProvider.notifier);
    final nav = ref.read(navProvider);
    await showAppModal<void>(
      context,
      builder: (ctx) => CustomerDialog(
        key: const ValueKey('new'),
        initial: Customer(id: uid('cus')),
        isNew: true,
        lookup: _lookup,
        onClose: () => Navigator.of(ctx).pop(),
        onSave: (customer) {
          store.update((s) => s.saveCustomer(customer));
          Navigator.of(ctx).pop();
        },
      ),
    );
    _addOpen = false;
    if (mounted && nav.location.contains('add=1')) nav.setQuery({'add': ''});
  }

  @override
  Widget build(BuildContext context) {
    final (customers, invoices) = ref.watch(storeProvider.select((s) => (s.shop.customers, s.shop.invoices)));
    final query = GoRouterState.of(context).uri.queryParameters;
    final nav = ref.read(navProvider);
    final q = (query['q'] ?? '').toLowerCase();
    final onlyDue = query['due'] == '1';
    final adding = query['add'] == '1';
    _syncAdd(adding);

    final dueByCustomer = <String, double>{};
    for (final inv in invoices) {
      final id = inv.customer.id;
      dueByCustomer[id] = (dueByCustomer[id] ?? 0) + dueOf(inv);
    }

    final rows = [
      for (final (i, c) in customers.indexed) (i: i, customer: c, due: dueByCustomer[c.id] ?? 0.0),
    ]
        .where((e) {
          final c = e.customer;
          return (!onlyDue || e.due > 0) &&
              (q.isEmpty || [c.legalName, c.tradeName, c.phone, c.gstin].any((v) => v.toLowerCase().contains(q)));
        })
        .toList()
      ..sort((a, b) {
        final d = b.due.compareTo(a.due);
        if (d != 0) return d;
        final n = a.customer.legalName.compareTo(b.customer.legalName);
        return n != 0 ? n : a.i - b.i;
      });
    final totalDue = rows.fold<double>(0, (a, e) => a + e.due);

    final screen = MediaQuery.sizeOf(context).width;
    final stacked = (screen - 2 * wrapInset(screen)) <= Breakpoints.tableStack;

    final head = <Widget>[
      PageHead(
        title: onlyDue ? 'Pending ledger' : 'Customers',
        action: AppButton(
          label: 'Add customer',
          icon: AppIcons.plus,
          variant: ButtonVariant.ink,
          onPressed: () => nav.setQuery({'add': '1'}),
        ),
      ),
      AppToolbar(
        search: SearchInput(
          value: query['q'] ?? '',
          placeholder: 'Name, phone or GSTIN',
          onChanged: (v) => nav.setQuery({'q': v}),
        ),
        trailing: Segmented<String>(
          label: 'Show',
          value: onlyDue ? 'due' : 'all',
          options: const [Option('all', 'All customers'), Option('due', 'Pending dues')],
          onChanged: (v) => nav.setQuery({'due': v == 'due' ? '1' : ''}),
        ),
      ),
      if (onlyDue && rows.isNotEmpty) _duesum(context, 'Total pending ', totalDue),
      if (customers.isEmpty)
        EmptyState(
          title: 'No customers saved',
          message: 'Save your distributors once. Their GSTIN, address and state fill into every new bill.',
          actions: [
            AppButton(
              label: 'Add a customer',
              icon: AppIcons.plus,
              variant: ButtonVariant.ink,
              onPressed: () => nav.setQuery({'add': '1'}),
            ),
          ],
        )
      else if (rows.isEmpty)
        EmptyState(
          title: onlyDue ? 'Nobody owes you anything' : 'No match',
          message: onlyDue ? 'Every saved customer is settled.' : 'Try another name, phone or GSTIN.',
        ),
    ];

    return PageScroll(
      slivers: [
        SliverList.list(children: head),
        if (customers.isNotEmpty && rows.isNotEmpty)
          SliverList.builder(
            itemCount: rows.length + (stacked ? 0 : 1),
            itemBuilder: (context, i) {
              if (!stacked && i == 0) return const _CustomersHeader();
              final e = rows[stacked ? i : i - 1];
              return _CustomerRow(
                key: ValueKey(e.customer.id),
                customer: e.customer,
                due: e.due,
                stacked: stacked,
                onOpen: () => nav.go('/customers/${e.customer.id}'),
              );
            },
          ),
      ],
    );
  }
}

class _CustomersHeader extends StatelessWidget {
  const _CustomersHeader();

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
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule2))),
      child: Row(
        children: [
          _cell(410, th('Customer')),
          _cell(279, th('GSTIN')),
          _cell(199, th('Phone')),
          _cell(184, th('Pending due'), right: true),
        ],
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({
    super.key,
    required this.customer,
    required this.due,
    required this.stacked,
    required this.onOpen,
  });

  final Customer customer;
  final double due;
  final bool stacked;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cust = customer;
    final gstin = cust.gstin.isEmpty ? 'None' : cust.gstin;
    final link = Pressable(
      onPressed: onOpen,
      radius: 2,
      builder: (context, hovered, _) => Text(
        cust.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.body(c.ink, weight: FontWeight.w500).copyWith(
          decoration: TextDecoration.underline,
          decorationThickness: 1,
          decorationColor: hovered ? c.accent2 : c.ink,
        ),
      ),
    );
    final dueText = Text(due > 0 ? inr(due) : '0.00', maxLines: 1, style: AppText.mono(due > 0 ? c.loss : c.gain));

    if (stacked) {
      Widget labelled(String label, String value, Color color) => Text.rich(
        TextSpan(
          children: [
            TextSpan(text: label, style: AppText.mono(c.muted, size: FontSizes.sm)),
            TextSpan(text: value, style: AppText.mono(color, size: FontSizes.sm)),
          ],
        ),
      );
      return Container(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rule))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.x2s,
          children: [
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.x2s,
              children: [
                labelled('GSTIN ', gstin, c.info),
                labelled('Phone ', cust.phone, c.wait),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Align(alignment: Alignment.centerLeft, heightFactor: 1, child: link),
                      if (cust.tradeName.isNotEmpty)
                        Text(cust.legalName, style: AppText.body(c.muted, size: FontSizes.sm)),
                    ],
                  ),
                ),
                const SizedBox(width: Space.sm),
                dueText,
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
          _cell(
            410,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(alignment: Alignment.centerLeft, heightFactor: 1, child: link),
                if (cust.tradeName.isNotEmpty) Text(cust.legalName, style: AppText.body(c.muted, size: FontSizes.sm)),
              ],
            ),
          ),
          _cell(279, Text(gstin, maxLines: 1, style: AppText.mono(c.info))),
          _cell(199, cust.phone.isEmpty ? const SizedBox.shrink() : Text(cust.phone, maxLines: 1, style: AppText.mono(c.wait))),
          _cell(184, dueText, right: true),
        ],
      ),
    );
  }
}

class CustomerDialog extends StatefulWidget {
  const CustomerDialog({
    super.key,
    required this.initial,
    required this.isNew,
    required this.onSave,
    required this.onClose,
    required this.lookup,
  });

  final Customer initial;
  final bool isNew;
  final ValueChanged<Customer> onSave;
  final VoidCallback onClose;
  final Future<GstLookupResult> Function(String value) lookup;

  @override
  State<CustomerDialog> createState() => _CustomerDialogState();
}

class _CustomerDialogState extends State<CustomerDialog> {
  late String _legalName = widget.initial.legalName;
  late String _tradeName = widget.initial.tradeName;
  late String _gstin = widget.initial.gstin;
  late String _address = widget.initial.address;
  late String _stateCode = widget.initial.stateCode;
  late String _phone = widget.initial.phone;
  late String? _status = widget.initial.gstStatus;
  Map<String, String> _err = {};

  final _legalFocus = FocusNode(), _gstinFocus = FocusNode();

  @override
  void dispose() {
    _legalFocus.dispose();
    _gstinFocus.dispose();
    super.dispose();
  }

  void _onLookup(GstLookupResult r) {
    setState(() {
      _stateCode = r.stateCode;
      if (r.legalName.isNotEmpty) _legalName = r.legalName;
      if (r.tradeName.isNotEmpty) _tradeName = r.tradeName;
      if (r.address.isNotEmpty) _address = r.address;
      if (r.status.isNotEmpty) _status = r.status;
    });
  }

  void _submit() {
    final err = <String, String>{
      if (_legalName.trim().isEmpty) 'legalName': 'Enter the legal name',
      if (_gstin.isNotEmpty && !checkGstin(_gstin).ok) 'gstin': 'This GSTIN is not valid',
      if (_stateCode.isEmpty) 'stateCode': 'Choose the state, it decides CGST + SGST or IGST',
    };
    setState(() => _err = err);
    if (err.isNotEmpty) {
      if (err.containsKey('gstin')) {
        _gstinFocus.requestFocus();
      } else if (err.containsKey('legalName')) {
        _legalFocus.requestFocus();
      }
      return;
    }
    widget.onSave(
      Customer(
        id: widget.initial.id,
        legalName: _legalName.trim(),
        tradeName: _tradeName,
        gstin: _gstin,
        address: _address,
        stateCode: _stateCode,
        phone: _phone,
        gstStatus: _status,
        sample: widget.initial.sample,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppModal(
      title: widget.isNew ? 'Add a customer' : 'Edit customer',
      onClose: widget.onClose,
      actions: [
        AppButton(label: 'Cancel', onPressed: widget.onClose),
        AppButton(label: widget.isNew ? 'Save customer' : 'Save changes', variant: ButtonVariant.ink, onPressed: _submit),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          FormSection(
            number: 1,
            title: 'Start with the GSTIN',
            children: [
              GstinLookup(
                value: _gstin,
                status: _status,
                focusNode: _gstinFocus,
                lookup: widget.lookup,
                onChange: (v) => setState(() => _gstin = v),
                onResult: _onLookup,
              ),
              Text('No GSTIN? Leave it empty and fill the rest.', style: AppText.body(c.muted, size: FontSizes.sm)),
            ],
          ),
          FormSection(
            number: 2,
            title: 'Who is it?',
            children: [
              AppField(
                label: 'Legal name',
                error: _err['legalName'],
                child: AppInput(
                  value: _legalName,
                  focusNode: _legalFocus,
                  autofocus: widget.isNew && _gstin.isEmpty,
                  invalid: _err.containsKey('legalName'),
                  onChanged: (v) => setState(() => _legalName = v),
                ),
              ),
              AppField(
                label: 'Trade name (optional)',
                hint: 'The name you call the shop',
                child: AppInput(value: _tradeName, onChanged: (v) => setState(() => _tradeName = v)),
              ),
              AppField(
                label: 'Phone',
                hint: 'Used to send bills on WhatsApp',
                // .input--phone: +91 sits at the left padding, the number starts at space-xl + space-xs.
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    AppInput(
                      value: _phone,
                      mono: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [_digitsOnly, LengthLimitingTextInputFormatter(10)],
                      prefix: const SizedBox(width: Space.xl - Space.sm - Space.xs),
                      onChanged: (v) => setState(() => _phone = v),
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
            ],
          ),
          FormSection(
            number: 3,
            title: 'Where is it?',
            last: true,
            children: [
              AppField(
                label: 'State',
                error: _err['stateCode'],
                hint: _stateCode.isNotEmpty ? 'Filled from the GSTIN, change it if needed' : 'It decides CGST + SGST or IGST',
                child: AppSelect<String>(
                  value: _stateCode,
                  invalid: _err.containsKey('stateCode'),
                  options: [
                    const Option('', 'Choose state'),
                    for (final s in kStateList) Option(s.code, '${s.code} ${s.name}'),
                  ],
                  onChanged: (v) => setState(() => _stateCode = v),
                ),
              ),
              AppField(
                label: 'Address (optional)',
                child: AppInput(value: _address, lines: 2, onChanged: (v) => setState(() => _address = v)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class CustomerDetailScreen extends ConsumerStatefulWidget {
  const CustomerDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<CustomerDetailScreen> createState() => _CustomerDetailState();
}

class _CustomerDetailState extends ConsumerState<CustomerDetailScreen> {
  bool _editing = false, _busy = false;

  Future<GstLookupResult> _lookup(String v) =>
      lookupGstin(v, token: ref.read(storeProvider).token, online: ref.read(onlineProvider).value ?? true);

  Future<void> _edit(Customer c) async {
    if (_editing) return;
    setState(() => _editing = true);
    final store = ref.read(storeProvider.notifier);
    await showAppModal<void>(
      context,
      builder: (ctx) => CustomerDialog(
        key: ValueKey(c.id),
        initial: c,
        isNew: false,
        lookup: _lookup,
        onClose: () => Navigator.of(ctx).pop(),
        onSave: (customer) {
          store.update((s) => s.saveCustomer(customer));
          Navigator.of(ctx).pop();
        },
      ),
    );
    if (mounted) setState(() => _editing = false);
  }

  Future<void> _refresh(Customer c) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await _lookup(c.gstin);
    if (!mounted) return;
    setState(() => _busy = false);
    final toast = ToastHost.of(context);
    if (!r.ok) {
      toast.show(r.error);
      return;
    }
    if (!r.connected) {
      toast.show('GSTIN is valid. Live status needs the GST lookup connected.');
      return;
    }
    final next = r.status.isNotEmpty ? r.status : c.gstStatus;
    final json = c.toJson();
    if (next == null) {
      json.remove('gstStatus');
    } else {
      json['gstStatus'] = next;
    }
    ref.read(storeProvider.notifier).update((s) => s.saveCustomer(Customer.fromJson(json)));
    toast.show('Status: ${r.status.isNotEmpty ? r.status : 'unknown'}');
  }

  void _remove(Customer c) {
    final store = ref.read(storeProvider.notifier);
    final toast = ToastHost.of(context);
    final nav = ref.read(navProvider);
    store.update((s) => s.deleteCustomer(c.id));
    toast.show('Removed ${c.legalName}', action: (label: 'Undo', run: () => store.update((s) => s.restoreCustomer(c))));
    nav.go('/customers');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final customer = ref.watch(storeProvider.select((s) => s.shop.customers.where((e) => e.id == widget.id).firstOrNull));
    final invoices = ref.watch(storeProvider.select((s) => s.shop.invoices));
    final nav = ref.read(navProvider);

    if (customer == null) {
      return PageScroll(
        slivers: [
          SliverList.list(
            children: [
              EmptyState(
                title: 'Customer not found',
                message: 'They may have been removed.',
                actions: [AppButton(label: 'Back to customers', onPressed: () => nav.go('/customers'))],
              ),
            ],
          ),
        ],
      );
    }

    final bills = [
      for (final i in invoices)
        if (i.customer.id == customer.id) i,
    ];
    final due = bills.fold<double>(0, (a, i) => a + dueOf(i));
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
    final status = customer.gstStatus ?? '';

    Widget info(String label, Widget value, {bool full = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppText.body(c.muted, size: FontSizes.sm)),
        value,
      ],
    );

    final profile = StockSurface(
      padding: EdgeInsets.all(wide ? Space.lg : Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              const minW = 208.0, gap = Space.md;
              final cols = ((box.maxWidth + gap) / (minW + gap)).floor().clamp(1, 6);
              final itemW = (box.maxWidth - gap * (cols - 1)) / cols;
              Widget cell(Widget child, {bool full = false}) => SizedBox(width: full ? box.maxWidth : itemW, child: child);
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  cell(info('Legal name', Text(customer.legalName, style: AppText.body(c.ink)))),
                  cell(
                    info(
                      'GSTIN',
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: Space.x2s,
                        runSpacing: Space.x2s,
                        children: [
                          Text(customer.gstin.isEmpty ? 'None' : customer.gstin, style: AppText.mono(c.info)),
                          if (status.isNotEmpty) AppTag(status, tone: status == 'Active' ? TagTone.ok : TagTone.neutral),
                        ],
                      ),
                    ),
                  ),
                  cell(
                    info(
                      'State',
                      Text(
                        customer.stateCode.isEmpty ? 'Not set' : '${customer.stateCode}, ${kStates[customer.stateCode] ?? ''}',
                        style: AppText.body(c.ink),
                      ),
                    ),
                  ),
                  cell(
                    info(
                      'Phone',
                      Text(customer.phone.isEmpty ? 'None' : customer.phone, style: AppText.mono(c.wait)),
                    ),
                  ),
                  cell(info('Address', Text(customer.address.isEmpty ? 'None' : customer.address, style: AppText.body(c.ink))), full: true),
                ],
              );
            },
          ),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              AppButton(label: 'Edit', icon: AppIcons.edit, onPressed: () => _edit(customer)),
              if (customer.gstin.isNotEmpty)
                AppButton(
                  label: _busy ? 'Checking' : 'Refresh GST status',
                  icon: AppIcons.refresh,
                  onPressed: _busy ? null : () => _refresh(customer),
                ),
              AppButton(
                label: 'Remove',
                icon: AppIcons.trash,
                quiet: true,
                semanticLabel: 'Remove customer',
                onPressed: () => _remove(customer),
              ),
            ],
          ),
        ],
      ),
    );

    final head = <Widget>[
      PageHead(
        title: customer.displayName,
        onBack: () => nav.go('/customers'),
        action: AppButton(
          label: 'New bill',
          icon: AppIcons.plus,
          variant: ButtonVariant.ink,
          onPressed: () => nav.go('/bill/new?customer=${customer.id}'),
        ),
      ),
      profile,
      const SizedBox(height: Space.xl),
      Padding(
        padding: const EdgeInsets.only(bottom: Space.sm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: Space.md,
          children: [
            Text('Credit ledger', style: AppText.h2(c.ink)),
            _duesum(context, 'Pending ', due),
          ],
        ),
      ),
      if (due > 0)
        _PayForm(customerId: customer.id, customerName: customer.displayName, due: due)
      else
        Text(bills.isNotEmpty ? 'All settled.' : 'No bills for this customer yet.', style: AppText.body(c.muted)),
    ];

    return PageScroll(
      slivers: [
        SliverList.list(children: head),
        if (bills.isNotEmpty)
          SliverInvoiceTable(
            invoices: bills,
            showCustomer: false,
            onOpen: (inv) => nav.go('/invoice/${inv.id}'),
          ),
      ],
    );
  }
}

class _PayForm extends ConsumerStatefulWidget {
  const _PayForm({required this.customerId, required this.customerName, required this.due});
  final String customerId, customerName;
  final double due;

  @override
  ConsumerState<_PayForm> createState() => _PayFormState();
}

class _PayFormState extends ConsumerState<_PayForm> {
  String _amt = '', _mode = 'Cash', _err = '';

  void _pay() {
    final n = numOf(_amt);
    if (n <= 0) {
      setState(() => _err = 'Enter the amount received');
      return;
    }
    if (n > widget.due) {
      setState(() => _err = 'That is more than the ₹${inr(widget.due)} due');
      return;
    }
    ref.read(storeProvider.notifier).update(
      (s) => s.recordPayment(customerId: widget.customerId, amount: n, mode: _mode, date: todayISO()),
    );
    setState(() {
      _amt = '';
      _err = '';
    });
    ToastHost.of(context).show('Recorded ₹${inr(n)} from ${widget.customerName}');
  }

  @override
  Widget build(BuildContext context) {
    final amountField = AppField(
      label: 'Amount received',
      error: _err.isEmpty ? null : _err,
      child: AppInput(
        value: _amt,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [_decimalOnly],
        invalid: _err.isNotEmpty,
        onChanged: (v) => setState(() {
          _amt = v;
          _err = '';
        }),
      ),
    );
    final modeField = AppField(
      label: 'Mode',
      child: AppSelect<String>(
        value: _mode,
        options: const [Option('Cash', 'Cash'), Option('UPI', 'UPI'), Option('Bank', 'Bank'), Option('Cheque', 'Cheque')],
        onChanged: (v) => setState(() => _mode = v),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < Breakpoints.sm) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                amountField,
                modeField,
                AppButton(label: 'Record payment', variant: ButtonVariant.ink, block: true, onPressed: _pay),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.md,
            children: [
              SizedBox(width: 224, child: amountField),
              SizedBox(width: 144, child: modeField),
              Padding(
                padding: const EdgeInsets.only(top: Space.lg),
                child: AppButton(label: 'Record payment', variant: ButtonVariant.ink, onPressed: _pay),
              ),
            ],
          );
        },
      ),
    );
  }
}
