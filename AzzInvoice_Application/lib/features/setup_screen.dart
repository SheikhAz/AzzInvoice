import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models/business.dart';
import '../core/services/gst.dart';
import '../core/services/gst_lookup.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/gstin_lookup.dart';
import '../core/widgets/modal.dart';
import '../core/widgets/ui.dart';
import '../state/online.dart';
import '../state/store.dart';

/// First-run setup: three steps on the same glass panel as the product and customer dialogs.
class SetupScreen extends ConsumerWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.paper,
      // AppModal lifts itself above the keyboard.
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.lg,
              ),
              child: Text('AzzInvoice', style: AppText.wordmark(c.ink)),
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: ColoredBox(color: c.deep.withValues(alpha: 0.5)),
            ),
          ),
          BusinessForm(
            stepped: true,
            heading: 'Set up your shop',
            initial: Business(
              id: 'biz${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
              prefix: '${fyOf(todayISO())}/',
            ),
            onSave: (b) => ref
                .read(storeProvider.notifier)
                .update((s) => s.saveBusiness(b, activate: true)),
          ),
        ],
      ),
    );
  }
}

class BusinessForm extends ConsumerStatefulWidget {
  const BusinessForm({
    super.key,
    required this.initial,
    required this.onSave,
    required this.heading,
    this.submitLabel = 'Save and continue',
    this.stepped = false,
  });

  final Business initial;
  final ValueChanged<Business> onSave;
  final String heading, submitLabel;

  /// Show one step at a time in a glass panel instead of one long page.
  final bool stepped;

  @override
  ConsumerState<BusinessForm> createState() => _FormState();
}

class _FormState extends ConsumerState<BusinessForm> {
  late final Map<String, dynamic> b = widget.initial.toJson();
  late final Map<String, dynamic> bank = widget.initial.bank.toJson();
  late String next = '${widget.initial.next}';
  late Uint8List? _qr = _decodeQr('${b['upiQr'] ?? ''}');
  Map<String, String> err = {};
  int _step = 0;
  final _scroll = ScrollController();

  static const _stepNames = ['Your shop', 'Payments', 'Invoice numbers'];
  static const _stepChecks = [
    {'gstin', 'name', 'stateCode', 'phone'},
    <String>{},
    {'prefix'},
  ];

  final _nameFocus = FocusNode();
  final _gstinFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _prefixFocus = FocusNode();

  @override
  void dispose() {
    _nameFocus.dispose();
    _gstinFocus.dispose();
    _phoneFocus.dispose();
    _prefixFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String v(String k) => '${b[k] ?? ''}';

  static Uint8List? _decodeQr(String src) {
    if (src.isEmpty) return null;
    try {
      return base64Decode(src.split(',').last);
    } catch (_) {
      return null;
    }
  }

  Future<GstLookupResult> _lookup(String g) => lookupGstin(
    g,
    token: ref.read(storeProvider).token,
    online: ref.read(onlineProvider).value ?? true,
  );

  void _onLookup(GstLookupResult r) {
    setState(() {
      b['stateCode'] = r.stateCode;
      final name = r.legalName.isNotEmpty ? r.legalName : r.tradeName;
      if (v('name').isEmpty && name.isNotEmpty) b['name'] = name;
      if (v('address').isEmpty && r.address.isNotEmpty) {
        b['address'] = r.address;
      }
      err.remove('name');
      err.remove('stateCode');
    });
  }

  Future<void> _pickQr() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      if (bytes.length > 400000) {
        err['upiQr'] = 'Image is over 400 KB. Use a smaller screenshot.';
      } else {
        err.remove('upiQr');
        final type = file.name.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
        b['upiQr'] = 'data:image/$type;base64,${base64Encode(bytes)}';
        _qr = bytes;
      }
    });
  }

  void _submit() {
    final non = b['nonGst'] == true;
    setState(() {
      err = {
        if (v('name').trim().isEmpty) 'name': 'Enter your shop name',
        if (!non && !checkGstin(v('gstin')).ok)
          'gstin': 'Enter a valid GSTIN, or switch to a shop without GST',
        if (v('stateCode').isEmpty) 'stateCode': 'Choose the state',
        if (!RegExp(r'^[6-9]\d{9}$')
            .hasMatch(v('phone').replaceAll(RegExp(r'\s'), '')))
          'phone': 'Enter a 10-digit mobile number',
        if (v('prefix').trim().isEmpty)
          'prefix': 'Add a prefix such as 2026-27/',
      };
      if (widget.stepped) {
        err.removeWhere((k, _) => !_stepChecks[_step].contains(k));
      }
    });
    if (err.isNotEmpty) {
      if (err.containsKey('gstin')) {
        _gstinFocus.requestFocus();
      } else if (err.containsKey('name')) {
        _nameFocus.requestFocus();
      } else if (err.containsKey('phone')) {
        _phoneFocus.requestFocus();
      } else if (err.containsKey('prefix')) {
        _prefixFocus.requestFocus();
      }
      return;
    }
    if (widget.stepped && _step < _stepNames.length - 1) {
      _goTo(_step + 1);
      return;
    }
    final n = int.tryParse(next) ?? 1;
    widget.onSave(
      Business.fromJson({
        ...b,
        'name': v('name').trim(),
        'bank': bank,
        'next': n < 1 ? 1 : n,
      }),
    );
  }

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      err = {};
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Typing only stores the value. The form rebuilds only when something on screen depends on it.
  Widget _field(
    String key,
    String label, {
    Map<String, dynamic>? of,
    FocusNode? focus,
    String? hint,
    TextInputType? type,
    TextCapitalization caps = TextCapitalization.none,
    int lines = 1,
    List<TextInputFormatter>? formats,
    bool refresh = false,
  }) {
    final m = of ?? b;
    return AppField(
      label: label,
      error: err[key],
      hint: hint,
      child: AppInput(
        value: '${m[key] ?? ''}',
        focusNode: focus,
        invalid: err[key] != null,
        keyboardType: type,
        lines: lines,
        textCapitalization: caps,
        inputFormatters: formats,
        onChanged: (x) {
          m[key] = x;
          if (refresh || err.containsKey(key)) setState(() => err.remove(key));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.sm;
    final gstRegistered = b['nonGst'] != true;
    final n = int.tryParse(next) ?? 1;
    final upper = TextInputFormatter.withFunction(
      (_, x) => x.copyWith(text: x.text.toUpperCase()),
    );

    Widget pair(Widget first, Widget second) => wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.sm,
            children: [
              Expanded(child: first),
              Expanded(child: second),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.sm,
            children: [first, second],
          );

    final gstSection = FormSection(
      number: 1,
      title: 'GST registration',
      children: [
        Segmented<bool>(
          label: 'GST registration',
          value: !gstRegistered,
          options: const [
            Option(false, 'GST registered'),
            Option(true, 'No GST'),
          ],
          onChanged: (x) => setState(() {
            b['nonGst'] = x;
            if (x) b['gstin'] = '';
            err.remove('gstin');
          }),
        ),
        if (gstRegistered) ...[
          GstinLookup(
            label: 'Your GSTIN',
            value: v('gstin'),
            focusNode: _gstinFocus,
            autoFetch: true,
            lookup: _lookup,
            onChange: (x) => setState(() {
              b['gstin'] = x;
              err.remove('gstin');
            }),
            onResult: _onLookup,
          ),
          if (err['gstin'] != null) FieldMessage(error: err['gstin']),
        ],
      ],
    );
    final shopSection = FormSection(
      number: 2,
      title: 'About your shop',
      last: widget.stepped,
      children: [
        pair(
          _field(
            'name',
            'Business name',
            focus: _nameFocus,
            caps: TextCapitalization.words,
          ),
          _field('owner', 'Owner name', caps: TextCapitalization.words),
        ),
        _field(
          'phone',
          'Mobile number',
          focus: _phoneFocus,
          type: TextInputType.phone,
          formats: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
        ),
        _field('address', 'Registered address', lines: 2),
        AppField(
          label: 'State',
          error: err['stateCode'],
          child: AppSelect<String>(
            value: kStates.containsKey(v('stateCode')) ? v('stateCode') : '',
            invalid: err['stateCode'] != null,
            options: [
              const Option('', 'Choose state'),
              for (final s in kStateList) Option(s.code, '${s.code} ${s.name}'),
            ],
            onChanged: (x) => setState(() {
              b['stateCode'] = x;
              err.remove('stateCode');
            }),
          ),
        ),
      ],
    );
    final paySection = FormSection(
      number: widget.stepped ? 1 : 3,
      title: 'Where customers pay you',
      last: widget.stepped,
      children: [
        pair(
          _field('holder', 'Account holder', of: bank),
          _field('bank', 'Bank', of: bank),
        ),
        pair(
          _field(
            'account',
            'Account number',
            of: bank,
            type: TextInputType.number,
            formats: [FilteringTextInputFormatter.digitsOnly],
          ),
          _field(
            'ifsc',
            'IFSC',
            of: bank,
            caps: TextCapitalization.characters,
            formats: [upper],
          ),
        ),
        _field('upi', 'UPI ID', type: TextInputType.emailAddress),
        AppField(
          label: 'UPI QR image',
          error: err['upiQr'],
          hint: _qr == null ? 'A screenshot of your QR' : 'QR added',
          child: Wrap(
            spacing: Space.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppButton(label: 'Choose file', onPressed: _pickQr),
              if (_qr != null) ...[
                Image.memory(
                  _qr!,
                  width: 40,
                  height: 40,
                  cacheWidth: 120,
                  gaplessPlayback: true,
                  semanticLabel: 'Your UPI QR',
                ),
                LinkButton(
                  'Remove',
                  onPressed: () => setState(() {
                    b['upiQr'] = '';
                    _qr = null;
                  }),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    final numberSection = FormSection(
      number: widget.stepped ? 1 : 4,
      title: 'Invoice numbers',
      last: true,
      children: [
        pair(
          _field('prefix', 'Prefix', focus: _prefixFocus, refresh: true),
          AppField(
            label: 'Starting number',
            hint:
                'First bill: ${v('prefix')}${'${n < 1 ? 1 : n}'.padLeft(3, '0')}',
            child: AppInput(
              value: next,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (x) => setState(() => next = x),
            ),
          ),
        ),
      ],
    );

    if (!widget.stepped) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          Text(widget.heading, style: AppText.h2(c.ink)),
          gstSection,
          shopSection,
          paySection,
          numberSection,
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: widget.submitLabel,
              variant: ButtonVariant.ink,
              onPressed: _submit,
            ),
          ),
        ],
      );
    }

    final last = _step == _stepNames.length - 1;
    return AppModal(
      title: widget.heading,
      closable: false,
      sheenKey: _step,
      bodyController: _scroll,
      actions: [
        if (_step > 0)
          AppButton(label: 'Back', onPressed: () => _goTo(_step - 1)),
        AppButton(
          label: last ? widget.submitLabel : 'Continue',
          variant: ButtonVariant.ink,
          onPressed: _submit,
        ),
      ],
      child: Column(
        // A fresh subtree per step, so one step's inputs never carry over to the next.
        key: ValueKey(_step),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          Wrap(
            spacing: Space.lg,
            runSpacing: Space.xs,
            children: [
              for (final (i, name) in _stepNames.indexed)
                Semantics(
                  selected: i == _step,
                  child: Container(
                    padding: const EdgeInsets.only(bottom: Space.xs),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 2,
                          color: i == _step ? c.ink : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Text(
                      name,
                      style: AppText.body(i == _step ? c.ink : c.muted),
                    ),
                  ),
                ),
            ],
          ),
          ...switch (_step) {
            0 => [gstSection, shopSection],
            1 => [paySection],
            _ => [numberSection],
          },
        ],
      ),
    );
  }
}