// Checks the Dart store against results produced by the React code
// (test/fixtures/react.json).
import 'dart:convert';
import 'dart:io';

import 'package:billio/app/redirect.dart';
import 'package:billio/core/services/gst.dart';
import 'package:billio/core/services/sample.dart';
import 'package:billio/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixture = jsonDecode(File('test/fixtures/react.json').readAsStringSync()) as Map<String, dynamic>;
  final json = fixture['state'] as Map<String, dynamic>;
  final expected = fixture['expect'] as Map<String, dynamic>;
  final start = AppState.fromJson(json);

  Map<String, double> paid(AppState s) => {for (final i in s.shop.invoices) i.id: paidOf(i)};
  Map<String, double> numbers(Object? m) => (m as Map).map((k, v) => MapEntry('$k', (v as num).toDouble()));

  test('React data survives a load and save unchanged', () {
    // Compared as values, so 6 and 6.0 are the same number.
    final saved = jsonDecode(jsonEncode(start.toJson())) as Map<String, dynamic>;
    final shop = (saved['data'] as Map)['biz_demo'] as Map;
    final original = (json['data'] as Map)['biz_demo'] as Map;
    for (final key in ['customers', 'products', 'invoices']) {
      expect(shop[key], original[key], reason: key);
    }
  });

  test('totals and dues match', () {
    for (final (i, inv) in start.shop.invoices.indexed) {
      final again = calcInvoice(items: inv.items, mode: inv.mode, bizState: '22', custState: inv.customer.stateCode);
      expect(again.grand, (expected['grand'] as List)[i]);
    }
    numbers(expected['due']).forEach((id, due) => expect(start.shop.dueOfCustomer(id), closeTo(due, 0.001)));
  });

  test('payments are spread oldest first, like the web', () {
    for (final key in ['recordPayment', 'recordAll']) {
      final e = expected[key] as Map<String, dynamic>;
      final after = start.recordPayment(
        customerId: e['customerId'] as String,
        amount: (e['amount'] as num).toDouble(),
        mode: 'Cash',
        date: '2026-12-22',
      );
      expect(paid(after), numbers(e['paid']), reason: key);
    }
  });

  test('mark paid, restore and new invoice match', () {
    final mark = expected['markPaid'] as Map<String, dynamic>;
    expect(paid(start.markPaid(mark['id'] as String)), numbers(mark['paid']));

    final third = start.shop.invoices[3];
    final restored = start.deleteInvoice(third.id).restoreInvoice(third);
    expect([for (final i in restored.shop.invoices) i.id], expected['restoreOrder']);

    final added = expected['newInvoice'] as Map<String, dynamic>;
    final invoice = AppState.fromJson({
      'activeBiz': 'a',
      'data': {
        'a': {'invoices': [added['invoice']]},
      },
    }).shop.invoices.single;
    final after = start.saveInvoice(invoice, bump: true);
    expect(after.business!.next, added['next']);
    expect(after.shop.invoices.first.id, added['first']);
  });

  test('sample data matches the web', () {
    final s = sampleSet(start.business!.copyWith(next: 1));
    expect([for (final i in s.invoices) i.calc.grand], expected['grand']);
    expect([for (final c in s.customers) c.gstin], expected['gstins']);
    expect(s.next, 9);
  });

  test('a different account does not see the previous shop', () {
    final other = start.signIn(login: 'someone@else.in', token: 't');
    expect(other.businesses, isEmpty);
    expect(other.data, isEmpty);
    final same = start.signIn(login: 'demo', token: 't');
    expect(same.shop.invoices.length, start.shop.invoices.length);
  });

  test('the token is never written to the data file', () {
    expect(jsonEncode(start.signIn(login: 'demo', token: 'secret').toJson()), isNot(contains('secret')));
  });

  test('redirects follow App.jsx', () {
    const fresh = AppState();
    expect(redirectFor(fresh, '/'), '/welcome');
    final onboarded = fresh.setOnboarded();
    expect(redirectFor(onboarded, '/invoices'), '/signup');
    expect(redirectFor(onboarded, '/login'), null);
    expect(redirectFor(start.logout(), '/invoices'), '/login');
    expect(redirectFor(onboarded.signIn(login: 'a', token: 't'), '/'), '/setup');
    expect(redirectFor(start, '/setup'), '/');
    expect(redirectFor(start, '/invoices'), null);
  });
}
