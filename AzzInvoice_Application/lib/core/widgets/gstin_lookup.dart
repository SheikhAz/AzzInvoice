// components/GstinLookup.jsx: GSTIN input, fetch button, note, status tag or banner.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/gst.dart';
import '../services/gst_lookup.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

class GstinLookup extends StatefulWidget {
  const GstinLookup({
    super.key,
    required this.value,
    required this.onChange,
    required this.lookup,
    this.onResult,
    this.label = 'GSTIN',
    this.status,
    this.focusNode,
    this.autoFetch = false,
  });
  final String value;
  final ValueChanged<String> onChange;
  final Future<GstLookupResult> Function(String value) lookup;
  final ValueChanged<GstLookupResult>? onResult;
  final String label;
  final String? status;
  final FocusNode? focusNode;
  final bool autoFetch;

  @override
  State<GstinLookup> createState() => _GstinLookupState();
}

class _GstinLookupState extends State<GstinLookup> {
  bool _busy = false;
  String _err = '', _note = '';

    @override
  void didUpdateWidget(GstinLookup old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    _busy = false;
    _err = '';
    _note = '';
    if (widget.autoFetch && checkGstin(widget.value).ok) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _run();
      });
    }
  }

  Future<void> _run() async {
    if (_busy) return;
    final value = widget.value;
    setState(() {
      _err = '';
      _note = '';
      _busy = true;
    });
    final r = await widget.lookup(value);
    // The GSTIN was edited while waiting, so this reply is out of date.
    if (!mounted || value != widget.value) return;
    setState(() => _busy = false);
    if (!r.ok) {
      setState(() => _err = r.error);
      return;
    }
    widget.onResult?.call(r);
    if (!r.connected) {
      final name = r.stateName.isNotEmpty ? r.stateName : (kStates[r.stateCode] ?? '');
      setState(() => _note = 'GSTIN is valid. State ${r.stateCode}, $name, filled in. Name and address are not looked up yet, so type them in.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final check = checkGstin(widget.value);
    final showErr = widget.value.length >= 15 && !check.ok ? check.msg : '';
    final error = _err.isNotEmpty ? _err : (showErr.isNotEmpty ? showErr : null);
    final hint = check.ok ? 'State ${check.stateCode}, ${kStates[check.stateCode] ?? ''}' : (check.reason == 'short' ? check.msg : '');
    final status = widget.status ?? '';
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.phone;

    final field = AppField(
      label: widget.label,
      error: error,
      hint: hint,
      child: AppInput(
        value: widget.value,
        placeholder: '15 characters',
        mono: true,
        focusNode: widget.focusNode,
        invalid: error != null,
        keyboardType: TextInputType.text,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [
          TextInputFormatter.withFunction((_, value) {
            final t = cleanGstin(value.text);
            return value.copyWith(text: t, selection: TextSelection.collapsed(offset: t.length));
          }),
        ],
        onChanged: (v) {
          setState(() {
            _err = '';
            _note = '';
          });
          widget.onChange(cleanGstin(v));
        },
      ),
    );

    final button = AppButton(
      label: _busy ? 'Fetching' : 'Fetch details',
      icon: AppIcons.refresh,
      busy: _busy,
      variant: ButtonVariant.card,
      block: !wide,
      onPressed: check.ok ? _run : null,
    );

    final row = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.sm,
            children: [
              Expanded(child: field),
              Padding(padding: const EdgeInsets.only(top: Space.lg), child: button),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.xs,
            children: [field, button],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xs,
      children: [
        row,
        if (_note.isNotEmpty) Text(_note, style: AppText.body(c.muted, size: FontSizes.sm)),
        if (status.isNotEmpty && status != 'Active')
          AppBanner(
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'This GSTIN shows as '),
                  TextSpan(text: status, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const TextSpan(text: '. Input tax credit may not be available to your customer on this bill.'),
                ],
              ),
            ),
          ),
        if (status == 'Active') Align(alignment: Alignment.centerLeft, child: AppTag('GSTIN active', tone: TagTone.ok)),
      ],
    );
  }
}
