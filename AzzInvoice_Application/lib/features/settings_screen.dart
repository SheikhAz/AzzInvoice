// screens/Settings.jsx: monthly GSTR-1 export, businesses, look, PDF colours, template, backup and log out.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/models/business.dart';
import '../core/models/invoice.dart';
import '../core/services/api.dart';
import '../core/services/files.dart';
import '../core/services/gst.dart';
import '../core/services/pdf.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/shell.dart';
import '../core/widgets/ui.dart';
import '../state/app_state.dart';
import '../state/lock.dart';
import '../state/store.dart';
import 'setup_screen.dart' show BusinessForm;

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<SettingsScreen> {
  late String _month = todayISO().substring(0, 7);
  final _scroll = ScrollController();
  final _exportKey = GlobalKey();
  String? _lastS;
  bool _csvBusy = false, _backupBusy = false, _restoreBusy = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// `?s=export` (the Monthly export button on Home) scrolls to the export section.
  void _syncScroll(String? s) {
    if (s == _lastS) return;
    _lastS = s;
    if (s != 'export') return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _exportKey.currentContext;
      if (target != null) Scrollable.ensureVisible(target, alignment: 0);
    });
  }

  Future<void> _exportCsv(Business business, List<Invoice> monthInv) async {
    if (_csvBusy) return;
    setState(() => _csvBusy = true);
    final toast = ToastHost.of(context);
    final name =
        '${business.name.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '')} GSTR-1 $_month.csv';
    try {
      if (await saveTextFile(name, toCsv(gstr1Rows(monthInv)))) {
        toast.show('CSV downloaded. It opens in Excel.');
      }
    } catch (_) {
      toast.show('The CSV file could not be saved.');
    }
    if (mounted) setState(() => _csvBusy = false);
  }

  Future<void> _backup(AppState state) async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    final toast = ToastHost.of(context);
    try {
      if (await saveTextFile(
        'AzzInvoice backup ${todayISO()}.json',
        jsonEncode(state.toJson()),
        type: 'application/json',
      )) {
        toast.show('Backup file downloaded');
      }
    } catch (_) {
      toast.show('The backup file could not be saved.');
    }
    if (mounted) setState(() => _backupBusy = false);
  }

  Future<void> _restore() async {
    if (_restoreBusy) return;
    final toast = ToastHost.of(context);
    String? text;
    try {
      text = await pickBackupFile();
    } catch (_) {
      toast.show('The file could not be opened.');
      return;
    }
    if (text == null || !mounted) return;
    setState(() => _restoreBusy = true);
    try {
      final j = jsonDecode(text);
      if (j is! Map<String, dynamic> || j['v'] != 1 || j['businesses'] is! List) {
        throw const FormatException('shape');
      }
      final next = AppState.fromJson(j);
      ref.read(storeProvider.notifier).update((_) => next);
      toast.show('Backup restored');
    } catch (_) {
      toast.show('That file is not a AzzInvoice backup');
    }
    if (mounted) setState(() => _restoreBusy = false);
  }

  void _clearSample(Business business) {
    final shop = ref.read(storeProvider).shop;
    ref
        .read(storeProvider.notifier)
        .update(
          (s) => s.seed(
            customers: [
              for (final c in shop.customers)
                if (!c.sample) c,
            ],
            products: [
              for (final p in shop.products)
                if (!p.sample) p,
            ],
            invoices: [
              for (final i in shop.invoices)
                if (!i.sample) i,
            ],
            next: business.next,
          ),
        );
    ToastHost.of(context).show('Sample data removed');
  }

  void _logout() {
    final app = ref.read(storeProvider);
    final lock = ref.read(lockProvider);
    if (lockSupported && app.token != null && lock != null && lock.hasPin && lock.owner == app.account) {
      // The server session is kept, so the PIN or fingerprint can reopen it.
      ref.read(storeProvider.notifier).update((s) => s.lock());
    } else {
      unawaited(logout(app.token).catchError((Object _) {}));
      ref.read(storeProvider.notifier).update((s) => s.logout());
    }
    ref.read(navProvider).go('/login');
  }

  void _saveBiz(Business biz, {bool activate = false}) => ref
      .read(storeProvider.notifier)
      .update((s) => s.saveBusiness(biz, activate: activate));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(storeProvider);
    final business = state.business;
    final nav = ref.read(navProvider);
    final toast = ToastHost.of(context);
    final shop = state.shop;
    final query = GoRouterState.of(context).uri.queryParameters;
    _syncScroll(query['s']);
    if (business == null) return const SizedBox.shrink();

    final editing = query['edit'] == '1', adding = query['add'] == '1';
    final monthInv = [
      for (final i in shop.invoices)
        if (i.date.startsWith(_month)) i,
    ];
    final gstCount = monthInv.where((i) => i.mode == 'gst').length;
    final hasSample =
        shop.invoices.any((i) => i.sample) ||
        shop.customers.any((c) => c.sample) ||
        shop.products.any((p) => p.sample);
    final invN = shop.invoices.length,
        cusN = shop.customers.length,
        proN = shop.products.length;
    final baseCounts =
        '$invN invoice${invN == 1 ? '' : 's'}, $cusN customer${cusN == 1 ? '' : 's'}, $proN product${proN == 1 ? '' : 's'}.';
    final counts = shop.invoices.isNotEmpty
        ? '$baseCounts Latest bill ${fmtDate(shop.invoices.first.date)}.'
        : baseCounts;

    Widget muted(String text) => Text(text, style: AppText.body(c.muted));
    Widget section(List<Widget> children, {Key? key, bool first = false}) =>
        Container(
          key: key,
          padding: EdgeInsets.only(top: first ? 0 : Space.lg, bottom: Space.lg),
          decoration: first
              ? null
              : BoxDecoration(
                  border: Border(top: BorderSide(color: c.rule)),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.sm,
            children: children,
          ),
        );
    Widget heading(String text) => Text(text, style: AppText.h2(c.ink));
    Widget row(List<Widget> children, {bool column = false}) => Wrap(
      spacing: column ? Space.md : Space.sm,
      runSpacing: column ? Space.md : Space.sm,
      crossAxisAlignment: column
          ? WrapCrossAlignment.start
          : WrapCrossAlignment.center,
      children: children,
    );

    // ---------- monthly export ----------
    final export = section(key: _exportKey, first: true, [
      heading('Monthly export for your CA'),
      muted(
        'Invoice-wise sales with GSTIN, place of supply and tax split, ready for GSTR-1 filing.',
      ),
      row([
        const FieldLabel('Month'),
        _MonthField(
          value: _month,
          onChanged: (v) => setState(() => _month = v),
        ),
        AppButton(
          label: 'Download CSV',
          icon: AppIcons.download,
          busy: _csvBusy,
          onPressed: gstCount == 0
              ? null
              : () => _exportCsv(business, monthInv),
        ),
      ]),
      Semantics(
        liveRegion: true,
        child: Text(
          gstCount > 0
              ? '$gstCount GST invoice${gstCount == 1 ? '' : 's'} in this month.'
              : 'No GST invoices in this month. Simple bills are not part of GSTR-1.',
          style: AppText.body(c.muted),
        ),
      ),
    ]);

    // ---------- businesses ----------
    final businesses = section([
      heading('Your businesses'),
      Column(
        children: [
          for (final b in state.businesses)
            Container(
              padding: const EdgeInsets.symmetric(vertical: Space.sm),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.rule)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          b.name,
                          style: AppText.body(c.ink, weight: FontWeight.w500),
                        ),
                        Text(
                          b.gstin.isEmpty ? 'No GST' : b.gstin,
                          style: AppText.mono(c.info, size: FontSizes.sm),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.md),
                  if (b.id == business.id)
                    const AppTag('Active', tone: TagTone.ok)
                  else
                    AppButton(
                      label: 'Switch to this',
                      onPressed: () => ref
                          .read(storeProvider.notifier)
                          .update((s) => s.switchBusiness(b.id)),
                    ),
                ],
              ),
            ),
        ],
      ),
      row([
        AppButton(
          label: 'Edit ${business.name}',
          icon: AppIcons.edit,
          onPressed: () => nav.setQuery({'edit': '1', 'add': ''}),
        ),
        AppButton(
          label: 'Add another business',
          icon: AppIcons.plus,
          onPressed: () => nav.setQuery({'add': '1', 'edit': ''}),
        ),
      ]),
      if (editing)
        BusinessForm(
          key: ValueKey(business.id),
          heading: 'Edit business profile',
          submitLabel: 'Save changes',
          initial: business,
          onSave: (biz) {
            _saveBiz(biz);
            nav.setQuery({'edit': ''});
            toast.show('Business profile saved');
          },
        ),
      if (adding)
        BusinessForm(
          key: const ValueKey('new'),
          heading: 'New business',
          submitLabel: 'Add business',
          initial: Business(id: uid('biz'), prefix: '${fyOf(todayISO())}/'),
          onSave: (biz) {
            _saveBiz(biz, activate: true);
            nav.setQuery({'add': ''});
            nav.go('/');
          },
        ),
    ]);

    // ---------- appearance ----------
    final appearance = section([
      heading('Appearance'),
      Segmented<ThemePref>(
        showLabel: true,
        label: 'Theme',
        value: ref.watch(themeProvider),
        options: const [
          Option(ThemePref.light, 'Light'),
          Option(ThemePref.dark, 'Dark'),
          Option(ThemePref.system, 'System'),
        ],
        onChanged: ref.read(themeProvider.notifier).choose,
      ),
      muted(
        'System follows your phone. Printed and shared bills always stay on light paper.',
      ),
    ]);

    // ---------- PDF colours ----------
    final colours = section([
      heading('Bill PDF colours'),
      _PdfColours(
        value: business.pdfTheme,
        onChanged: (id) => _saveBiz(business.copyWith(pdfTheme: id)),
      ),
      muted(
        'Used for the PDF you download or share. The bill on screen keeps its own look.',
      ),
    ]);

    // ---------- template and printer ----------
    final template = section([
      heading('Invoice template and printer'),
      row(column: true, [
        Segmented<String>(
          showLabel: true,
          label: 'Default paper',
          value: business.paper,
          options: const [Option('a4', 'A4'), Option('thermal', 'Thermal')],
          onChanged: (v) => _saveBiz(business.copyWith(paper: v)),
        ),
        Segmented<String>(
          showLabel: true,
          label: 'Bank and UPI on bill',
          value: business.showBank ? 'on' : 'off',
          options: const [Option('on', 'Shown'), Option('off', 'Hidden')],
          onChanged: (v) => _saveBiz(business.copyWith(showBank: v == 'on')),
        ),
      ]),
      muted(
        'Printing uses your phone or computer’s print dialog. Pick a thermal printer there for the roll layout.',
      ),
    ]);

    // ---------- backup and sync ----------
    final backup = section([
      heading('Backup and sync'),
      Text(
        'Everything is stored on this device, so the app works with no signal. Cloud backup is not connected, so keep a backup file somewhere safe.',
        style: AppText.body(c.ink),
      ),
      muted(counts),
      row([
        AppButton(
          label: 'Download backup',
          icon: AppIcons.download,
          busy: _backupBusy,
          onPressed: () => _backup(state),
        ),
        AppButton(
          label: 'Restore from file',
          icon: AppIcons.upload,
          busy: _restoreBusy,
          onPressed: _restore,
        ),
        if (hasSample)
          AppButton(
            label: 'Remove sample data',
            icon: AppIcons.trash,
            onPressed: () => _clearSample(business),
          ),
      ]),
    ]);

    // ---------- log out ----------
    final lock = ref.watch(lockProvider);
    final hasPin = lock != null && lock.hasPin && lock.owner == state.account;
    final logoutSection = section([
      if (lockSupported && state.account != null) ...[
        heading('PIN and fingerprint'),
        muted(hasPin ? 'On. Log out keeps this account ready for your PIN.' : 'Off. You log in with your password.'),
        AppButton(
          label: hasPin ? 'Turn off PIN' : 'Set up PIN',
          block: true,
          onPressed: hasPin
              ? () => ref.read(lockProvider.notifier).skip(state.account!)
              : () => nav.go('/lock-setup'),
        ),
      ],
      AppButton(
        label: 'Log out',
        icon: AppIcons.logout,
        block: true,
        onPressed: _logout,
      ),
    ]);

    return PageScroll(
      controller: _scroll,
      slivers: [
        SliverList.list(
          children: [
            const PageHead(title: 'Reports and settings'),
            export,
            businesses,
            appearance,
            colours,
            template,
            backup,
            logoutSection,
          ],
        ),
      ],
    );
  }
}

/// `input[type=month]`: shows the month and opens the calendar to change it.
class _MonthField extends StatelessWidget {
  const _MonthField({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  static const _names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String label(String value) {
    final p = value.split('-');
    final y = int.tryParse(p[0]), m = p.length > 1 ? int.tryParse(p[1]) : null;
    return y != null && m != null && m >= 1 && m <= 12
        ? '${_names[m - 1]} $y'
        : value;
  }

  Future<void> _pick(BuildContext context) async {
    final p = value.split('-');
    final now = DateTime.now();
    final initial = DateTime(
      int.tryParse(p[0]) ?? now.year,
      (p.length > 1 ? int.tryParse(p[1]) : null) ?? now.month,
    );
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Month',
    );
    if (d != null) onChanged('${d.year}-${'${d.month}'.padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onPressed: () => _pick(context),
      builder: (context, hovered, _) => InputFrame(
        hovered: hovered,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label(value),
              style: AppText.body(c.print, height: 1.4),
            ),
          ),
        ),
      ),
    );
  }
}

Color _rgb(List<int> v) => Color.fromARGB(255, v[0], v[1], v[2]);

/// `.pdft`: the bill PDF colour choices, two columns on a phone and three from 640 up.
class _PdfColours extends StatelessWidget {
  const _PdfColours({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cols = MediaQuery.sizeOf(context).width >= Breakpoints.sm ? 3 : 2;
    return Semantics(
      container: true,
      label: 'PDF colour theme',
      child: LayoutBuilder(
        builder: (context, box) {
          const gap = Space.sm;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final t in kPdfThemes)
                SizedBox(
                  width: w,
                  child: Pressable(
                    onPressed: () => onChanged(t.id),
                    radius: Radii.card,
                    selected: value == t.id,
                    semanticLabel: t.name,
                    builder: (context, hovered, pressed) {
                      final on = value == t.id;
                      return AnimatedContainer(
                        duration: Motion.micro,
                        curve: Motion.easeOut,
                        padding: const EdgeInsets.all(Space.sm),
                        decoration: BoxDecoration(
                          color: pressed
                              ? c.paper2
                              : (on
                                    ? c.paper2
                                    : (hovered
                                          ? c.paper3
                                          : Colors.transparent)),
                          borderRadius: BorderRadius.circular(Radii.card),
                          border: Border.all(color: on ? c.ink : c.rule2),
                        ),
                        foregroundDecoration: on
                            ? BoxDecoration(
                                borderRadius: BorderRadius.circular(Radii.card),
                                border: Border.all(color: c.ink),
                              )
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          spacing: Space.xs,
                          children: [
                            Container(
                              width: double.infinity,
                              height: 28,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  Radii.input,
                                ),
                                border: Border.all(color: c.rule2),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: ColoredBox(color: _rgb(t.band)),
                                  ),
                                  Expanded(
                                    child: ColoredBox(color: _rgb(t.accent)),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              t.name,
                              style: AppText.body(
                                c.ink,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
