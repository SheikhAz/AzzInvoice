// The React store's state and reducer (store.jsx), as pure functions.
import '../core/models/business.dart';
import '../core/models/invoice.dart';
import '../core/models/product.dart';
import '../core/services/gst.dart';
import 'device.dart';
import 'sync.dart' show fingerprint, recordKey;

List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) from) => [
  for (final e in (v as List? ?? const [])) from((e as Map).cast()),
];

/// Replaces the entry with the same id, or puts a new one first.
List<T> _upsert<T>(List<T> list, T item, String Function(T) id) => list.any((e) => id(e) == id(item))
    ? [for (final e in list) id(e) == id(item) ? item : e]
    : [item, ...list];

/// Array.sort is stable in JavaScript; List.sort is not promised to be.
List<T> _sorted<T>(Iterable<T> items, int Function(T, T) compare) {
  final indexed = [for (final (i, e) in items.indexed) (i, e)];
  indexed.sort((a, b) {
    final c = compare(a.$2, b.$2);
    return c != 0 ? c : a.$1 - b.$1;
  });
  return [for (final e in indexed) e.$2];
}

/// One business's records, kept only on this device.
class ShopData {
  const ShopData({this.customers = const [], this.products = const [], this.invoices = const []});

  factory ShopData.fromJson(Map<String, dynamic> j) => ShopData(
    customers: _list(j['customers'], Customer.fromJson),
    products: _list(j['products'], Product.fromJson),
    invoices: _list(j['invoices'], Invoice.fromJson),
  );

  final List<Customer> customers;
  final List<Product> products;
  final List<Invoice> invoices;

  ShopData copyWith({List<Customer>? customers, List<Product>? products, List<Invoice>? invoices}) => ShopData(
    customers: customers ?? this.customers,
    products: products ?? this.products,
    invoices: invoices ?? this.invoices,
  );

  Map<String, dynamic> toJson() => {
    'customers': [for (final c in customers) c.toJson()],
    'products': [for (final p in products) p.toJson()],
    'invoices': [for (final i in invoices) i.toJson()],
  };

  double dueOfCustomer(String id) => invoices.where((i) => i.customer.id == id).fold(0, (a, i) => a + dueOf(i));
}

class AppState {
  const AppState({
    this.onboarded = false,
    this.account,
    this.token,
    this.signedIn = false,
    this.activeBiz,
    this.businesses = const [],
    this.data = const {},
    this.failed = false,
    this.pushed = const {},
    this.cursor,
  });

  /// Throws if [j] is not saved app data.
  factory AppState.fromJson(Map<String, dynamic> j, {String? token}) => AppState(
    onboarded: j['onboarded'] == true,
    account: (j['account'] as Map?)?['login'] as String?,
    token: token,
    signedIn: j['signedIn'] == true,
    activeBiz: j['activeBiz'] as String?,
    businesses: _list(j['businesses'], Business.fromJson),
    pushed: ((j['sync'] as Map?)?['pushed'] as Map? ?? const {}).cast<String, String>(),
    cursor: (j['sync'] as Map?)?['cursor'] as String?,
    data: {
      for (final e in (j['data'] as Map? ?? const {}).entries) '${e.key}': ShopData.fromJson((e.value as Map).cast()),
    },
  );

  final bool onboarded, signedIn;

  /// The saved data could not be read. Nothing is written while this is set.
  final bool failed;

  /// account.login
  final String? account;

  /// Held in memory and in secure storage, never in the data file.
  final String? token;
  final String? activeBiz;
  final List<Business> businesses;
  final Map<String, ShopData> data;

  /// What the server has already seen: record key to fingerprint.
  final Map<String, String> pushed;
  final String? cursor;

  Business? get business => businesses.where((b) => b.id == activeBiz).firstOrNull;
  ShopData get shop => data[activeBiz] ?? const ShopData();

  Map<String, dynamic> toJson() => {
    'v': 1,
    'onboarded': onboarded,
    'account': account == null ? null : {'login': account},
    'token': null,
    'signedIn': signedIn,
    'activeBiz': activeBiz,
    'businesses': [for (final b in businesses) b.toJson()],
    'data': {for (final e in data.entries) e.key: e.value.toJson()},
    'sync': {'pushed': pushed, 'cursor': cursor},
  };

  AppState _with({
    bool? onboarded,
    bool? signedIn,
    String? activeBiz,
    List<Business>? businesses,
    Map<String, ShopData>? data,
    bool clearToken = false,
    Map<String, String>? pushed,
    String? cursor,
  }) => AppState(
    pushed: pushed ?? this.pushed,
    cursor: cursor ?? this.cursor,
    onboarded: onboarded ?? this.onboarded,
    account: account,
    token: clearToken ? null : token,
    signedIn: signedIn ?? this.signedIn,
    activeBiz: activeBiz ?? this.activeBiz,
    businesses: businesses ?? this.businesses,
    data: data ?? this.data,
  );

  AppState _withShop(ShopData next, {List<Business>? businesses}) {
    final id = activeBiz;
    if (id == null) return this;
    return _with(data: {...data, id: next}, businesses: businesses);
  }

  // ---- reducer actions ----

  /// Removes sample records from every business. Returns this state if there are none.
  AppState withoutSample() {
    final found = data.values.any(
      (s) => s.customers.any((c) => c.sample) || s.products.any((p) => p.sample) || s.invoices.any((i) => i.sample),
    );
    if (!found) return this;
    return _with(
      data: {
        for (final e in data.entries)
          e.key: ShopData(
            customers: [...e.value.customers.where((c) => !c.sample)],
            products: [...e.value.products.where((p) => !p.sample)],
            invoices: [...e.value.invoices.where((i) => !i.sample)],
          ),
      },
    );
  }

  AppState setOnboarded() => _with(onboarded: true);

  /// A different person on a shared device never sees the previous shop's data.
  AppState signIn({required String login, required String? token, List<Business> remote = const []}) {
    final other = account != null && account != login;
    final base = other ? const AppState(onboarded: true) : this;
    final ids = {for (final b in remote) b.id};
    final all = [...remote, ...base.businesses.where((b) => !ids.contains(b.id))];
    return AppState(
      onboarded: base.onboarded,
      account: login,
      token: token,
      signedIn: true,
      pushed: base.pushed,
      cursor: base.cursor,
      businesses: all,
      data: {...base.data, for (final b in all) b.id: base.data[b.id] ?? const ShopData()},
      activeBiz: all.any((b) => b.id == base.activeBiz) ? base.activeBiz : all.firstOrNull?.id,
    );
  }

  /// Invoices saved before sync existed were all made on this device.
  AppState stamped() {
    if (!data.values.any((s) => s.invoices.any((i) => i.deviceId == null))) return this;
    return _with(data: {
      for (final e in data.entries)
        e.key: e.value.copyWith(invoices: [for (final i in e.value.invoices) i.deviceId == null ? i.withDevice(deviceId) : i]),
    });
  }

  /// A restored backup keeps this session and starts sync afresh.
  AppState restoreBackup(AppState backup) => AppState(
    onboarded: backup.onboarded,
    account: account,
    token: token,
    signedIn: signedIn,
    activeBiz: backup.activeBiz,
    businesses: backup.businesses,
    data: backup.data,
  ).stamped();

  AppState markPushed(Map<String, String?> marks) {
    final next = {...pushed};
    for (final MapEntry(:key, :value) in marks.entries) {
      value == null ? next.remove(key) : next[key] = value;
    }
    return _with(pushed: next);
  }

  /// Merges what the server sent. A record changed here and not yet uploaded is left alone.
  AppState applyPulled(List<Map<String, dynamic>> records, String? nextCursor, List<Business> remote) {
    final seen = {...pushed};
    final next = {...data};
    final known = {for (final b in businesses) b.id};
    final added = [...remote.where((b) => !known.contains(b.id))];
    var shops = [...businesses, ...added];
    final touched = <String>{for (final b in added) b.id};
    var changed = added.isNotEmpty;

    for (final r in records) {
      final biz = r['biz'] as String, kind = r['kind'] as String, id = r['id'] as String;
      final deleted = r['deleted'] == true;
      final key = recordKey(biz, kind, id);
      final shop = next[biz] ?? const ShopData();

      List<T>? merge<T>(List<T> list, String Function(T) idOf, bool Function(T) sample,
          Map<String, dynamic> Function(T) json, T Function(Map<String, dynamic>) from) {
        final local = list.where((x) => idOf(x) == id).firstOrNull;
        final mark = local == null ? null : fingerprint(json(local));
        final dirty = local != null ? seen[key] != mark : seen.containsKey(key);
        if ((local != null && sample(local)) || (dirty && (local != null || !deleted))) return null;
        if (deleted) {
          seen.remove(key);
          return local == null ? null : [...list.where((x) => idOf(x) != id)];
        }
        final item = from((r['data'] as Map).cast());
        seen[key] = fingerprint(json(item));
        if (seen[key] == mark) return null;
        return local == null ? [...list, item] : [for (final x in list) idOf(x) == id ? item : x];
      }

      ShopData? result;
      switch (kind) {
        case 'customer':
          final l = merge<Customer>(shop.customers, (x) => x.id, (x) => x.sample, (x) => x.toJson(), Customer.fromJson);
          if (l != null) result = shop.copyWith(customers: l);
        case 'product':
          final l = merge<Product>(shop.products, (x) => x.id, (x) => x.sample, (x) => x.toJson(), Product.fromJson);
          if (l != null) result = shop.copyWith(products: l);
        case 'invoice':
          final isNew = !shop.invoices.any((i) => i.id == id);
          final l = merge<Invoice>(shop.invoices, (x) => x.id, (x) => x.sample, (x) => x.toJson(), Invoice.fromJson);
          if (l != null) {
            result = shop.copyWith(invoices: l);
            // Bill numbers used on another device move this device's counter forward.
            if (isNew && !deleted) {
              final number = '${(r['data'] as Map)['number']}';
              shops = [
                for (final b in shops)
                  if (b.id == biz && number.startsWith(b.prefix) && (int.tryParse(number.substring(b.prefix.length)) ?? 0) >= b.next)
                    b.copyWith(next: int.parse(number.substring(b.prefix.length)) + 1)
                  else
                    b,
              ];
            }
          }
      }
      if (result != null) {
        next[biz] = result;
        touched.add(biz);
        changed = true;
      }
    }

    for (final id in touched) {
      final shop = next[id] ?? const ShopData();
      next[id] = shop.copyWith(
        invoices: _sorted(shop.invoices, (a, b) => '${b.date}${b.createdAt}'.compareTo('${a.date}${a.createdAt}')),
      );
    }
    // Nothing new: stay identical, so no extra save or sync follows.
    if (!changed && nextCursor == cursor && seen.length == pushed.length && seen.entries.every((e) => pushed[e.key] == e.value)) {
      return this;
    }
    return _with(
      data: changed ? next : data,
      businesses: changed ? shops : businesses,
      activeBiz: activeBiz ?? shops.firstOrNull?.id,
      pushed: seen,
      cursor: nextCursor,
    );
  }

  AppState logout() => _with(signedIn: false, clearToken: true);

  /// Log out while a PIN is set: the session stays in secure storage for [unlock].
  AppState lock() => _with(signedIn: false);

  AppState unlock() => token == null ? this : _with(signedIn: true);

  AppState saveBusiness(Business biz, {bool activate = false}) => _with(
    businesses: businesses.any((b) => b.id == biz.id)
        ? [for (final b in businesses) b.id == biz.id ? biz : b]
        : [...businesses, biz],
    activeBiz: activate || activeBiz == null ? biz.id : activeBiz,
    data: {...data, biz.id: data[biz.id] ?? const ShopData()},
  );

  AppState switchBusiness(String id) => _with(activeBiz: id);

  AppState saveCustomer(Customer c) => _withShop(shop.copyWith(customers: _upsert(shop.customers, c, (e) => e.id)));
  AppState deleteCustomer(String id) =>
      _withShop(shop.copyWith(customers: [...shop.customers.where((c) => c.id != id)]));
  AppState restoreCustomer(Customer c) => _withShop(shop.copyWith(customers: [c, ...shop.customers]));

  AppState saveProduct(Product p) => _withShop(shop.copyWith(products: _upsert(shop.products, p, (e) => e.id)));
  AppState deleteProduct(String id) => _withShop(shop.copyWith(products: [...shop.products.where((p) => p.id != id)]));
  AppState restoreProduct(Product p) => _withShop(shop.copyWith(products: [p, ...shop.products]));

  /// [bump] advances the invoice number when this is a new invoice.
  AppState saveInvoice(Invoice invoice, {Customer? customer, bool bump = false}) {
    final old = shop.invoices.where((i) => i.id == invoice.id).firstOrNull;
    if (old != null && !isMine(old)) return this;
    final isNew = old == null;
    final mine = invoice.withDevice(old?.deviceId ?? deviceId);
    return _withShop(
      shop.copyWith(
        invoices: _upsert(shop.invoices, mine, (e) => e.id),
        customers: customer == null ? null : _upsert(shop.customers, customer, (e) => e.id),
      ),
      businesses: isNew && bump
          ? [for (final b in businesses) b.id == activeBiz ? b.copyWith(next: b.next + 1) : b]
          : null,
    );
  }

  AppState deleteInvoice(String id) => _withShop(shop.copyWith(invoices: [...shop.invoices.where((i) => i.id != id || !isMine(i))]));

  AppState restoreInvoice(Invoice invoice) => _withShop(
    shop.copyWith(
      invoices: _sorted([invoice, ...shop.invoices], (a, b) => '${b.date}${b.createdAt}'.compareTo('${a.date}${a.createdAt}')),
    ),
  );

  AppState markPaid(String id, {String mode = 'Cash', String? today}) => _withShop(
    shop.copyWith(
      invoices: [
        for (final i in shop.invoices)
          i.id == id && isMine(i)
              ? i.withPayments([...i.payments, Payment(date: today ?? todayISO(), amount: dueOf(i), mode: mode)])
              : i,
      ],
    ),
  );

  /// Spreads [amount] over the customer's unpaid bills, oldest first.
  AppState recordPayment({required String customerId, required double amount, required String mode, String? date}) {
    var left = amount;
    final mine = _sorted(
      shop.invoices.where((i) => i.customer.id == customerId && isMine(i) && dueOf(i) > 0),
      (a, b) => a.date.compareTo(b.date),
    );
    final apply = <String, double>{};
    for (final inv in mine) {
      if (left <= 0) break;
      final due = dueOf(inv);
      final take = left < due ? left : due;
      apply[inv.id] = take;
      left = r2(left - take);
    }
    return _withShop(
      shop.copyWith(
        invoices: [
          for (final i in shop.invoices)
            apply.containsKey(i.id)
                ? i.withPayments([...i.payments, Payment(date: date ?? todayISO(), amount: apply[i.id]!, mode: mode)])
                : i,
        ],
      ),
    );
  }
}
