// screens/Preview.jsx: one bill, with paper choice, WhatsApp share, PDF download and print.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/nav.dart';
import '../core/models/business.dart';
import '../core/models/invoice.dart';
import '../core/services/gst.dart';
import '../core/services/pdf.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/invoice_sheet.dart';
import '../core/widgets/shell.dart';
import '../core/widgets/ui.dart';
import '../state/device.dart';
import '../state/store.dart';

class PreviewScreen extends ConsumerStatefulWidget {
  const PreviewScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PreviewScreen> createState() => _PreviewState();
}

class _PreviewState extends ConsumerState<PreviewScreen> {
  late String _paper;
  String _busy = '';

  @override
  void initState() {
    super.initState();
    _paper = ref.read(storeProvider).business?.paper == 'thermal' ? 'thermal' : 'a4';
  }

  String _text(Invoice inv, Business biz) {
    final due = dueOf(inv);
    return [
      '${inv.isGst ? 'Tax invoice' : 'Bill'} ${inv.number} from ${biz.name}',
      'Date ${fmtDate(inv.date)}',
      'Total ${rupee(inv.calc.grand)}${due > 0 ? ', balance due ${rupee(due)}' : ', paid'}',
      if (biz.upi.isNotEmpty && due > 0) 'Pay by UPI: ${biz.upi}',
    ].join('\n');
  }

  Uri _whatsapp(Invoice inv, Business biz) {
    final digits = inv.customer.phone.replaceAll(RegExp(r'\D'), '');
    final to = digits.length == 10 ? '91$digits' : digits;
    return Uri(
      scheme: 'https',
      host: 'wa.me',
      path: '/$to',
      query: 'text=${Uri.encodeComponent(_text(inv, biz))}',
    );
  }

  Future<void> _download(Invoice inv, Business biz, ToastHostState toast) async {
    if (_busy == 'pdf') return;
    setState(() => _busy = 'pdf');
    try {
      final bytes = await buildInvoicePdf(inv, biz);
      // Browser: downloads the file. Phone: opens the share sheet to save it.
      await Printing.sharePdf(bytes: bytes, filename: invoiceFileName(inv));
    } catch (_) {
      toast.show('The PDF could not be made. Try printing to PDF instead.');
    }
    if (mounted) setState(() => _busy = '');
  }

  Future<void> _share(Invoice inv, Business biz, ToastHostState toast) async {
    if (_busy == 'share') return;
    setState(() => _busy = 'share');
    final text = _text(inv, biz);
    try {
      final bytes = await buildInvoicePdf(inv, biz);
      if (!kIsWeb) {
        // Android/iOS share sheet with the PDF attached and the summary as text;
        // WhatsApp is one of the apps there, like the web share sheet on a phone.
        final ok = await Printing.sharePdf(
          bytes: bytes,
          filename: invoiceFileName(inv),
          subject: '${inv.isGst ? 'Tax invoice' : 'Bill'} ${inv.number}',
          body: text,
        );
        if (ok) {
          if (mounted) setState(() => _busy = '');
          return;
        }
      }
    } catch (_) {
      // Fall back to the WhatsApp summary link, like the web app.
    }
    try {
      await launchUrl(_whatsapp(inv, biz), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (mounted) setState(() => _busy = '');
    toast.show('WhatsApp opened with the bill summary. Attach the PDF from Download.');
  }

  Future<void> _print(Invoice inv, Business biz) async {
    final thermal = _paper == 'thermal';
    try {
      await Printing.layoutPdf(
        name: invoiceFileName(inv),
        onLayout: (_) async => thermal ? await buildThermalInvoicePdf(inv, biz) : await buildInvoicePdf(inv, biz),
      );
    } catch (_) {
      // Printing is not available on this device.
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = ref.watch(storeProvider.select((s) => s.shop.invoices.where((i) => i.id == widget.id).firstOrNull));
    final business = ref.watch(storeProvider.select((s) => s.business));
    final nav = ref.read(navProvider);
    final toast = ToastHost.of(context);

    if (inv == null || business == null) {
      return PageScroll(
        slivers: [
          SliverList.list(
            children: [
              EmptyState(
                title: 'Invoice not found',
                message: 'It may have been deleted.',
                actions: [AppButton(label: 'Back to invoices', onPressed: () => nav.go('/invoices'))],
              ),
            ],
          ),
        ],
      );
    }

    final thermal = _paper == 'thermal';
    return PageScroll(
      slivers: [
        SliverList.list(
          children: [
            PageHead(title: inv.number, onBack: () => nav.go('/invoices')),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: Space.md,
              runSpacing: Space.md,
              children: [
                Segmented<String>(
                  showLabel: true,
                  label: 'Paper',
                  value: _paper,
                  options: const [Option('a4', 'A4'), Option('thermal', 'Thermal')],
                  onChanged: (v) => setState(() => _paper = v),
                ),
                if (isMine(inv)) Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    AppButton(
                      label: 'Share on WhatsApp',
                      icon: AppIcons.share,
                      variant: ButtonVariant.ink,
                      busy: _busy == 'share',
                      onPressed: () => _share(inv, business, toast),
                    ),
                    AppButton(
                      label: 'Download PDF',
                      icon: AppIcons.download,
                      busy: _busy == 'pdf',
                      onPressed: () => _download(inv, business, toast),
                    ),
                    AppButton(
                      label: thermal ? 'Print thermal' : 'Print A4',
                      icon: AppIcons.printer,
                      onPressed: () => _print(inv, business),
                    ),
                  ],
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.md),
              child: InvoiceSheet(inv: inv, biz: business, paper: _paper),
            ),
            Padding(
              padding: const EdgeInsets.only(top: Space.md),
              child: Wrap(
                spacing: Space.sm,
                runSpacing: Space.sm,
                children: [
                  if (isMine(inv)) AppButton(label: 'Edit bill', icon: AppIcons.edit, onPressed: () => nav.go('/bill/new?edit=${inv.id}')),
                  AppButton(label: 'Quick bill', icon: AppIcons.plus, onPressed: () => nav.go('/bill/quick')),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
