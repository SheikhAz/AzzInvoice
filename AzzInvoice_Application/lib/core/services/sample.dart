// Port of lib/sample.js and lib/demoSeed.js. Dates are counted back from today in IST.
import '../../state/app_state.dart';
import '../models/business.dart';
import '../models/invoice.dart';
import '../models/product.dart';
import 'gst.dart';

const _chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

String _withCheck(String body14) {
  var sum = 0;
  for (var i = 0; i < 14; i++) {
    final v = _chars.indexOf(body14[i]) * (i.isEven ? 1 : 2);
    sum += v ~/ 36 + v % 36;
  }
  return '$body14${_chars[(36 - sum % 36) % 36]}';
}

typedef SampleSet = ({List<Product> products, List<Customer> customers, List<Invoice> invoices, int next});

/// Clearly labelled sample records so every screen can be seen full.
SampleSet sampleSet(Business biz, {DateTime? now}) {
  Product p(String name, String hsn, String unit, String pack, double price, String shade) => Product(
    id: uid('prd'),
    name: name,
    brand: 'House brand',
    hsn: hsn,
    unit: unit,
    pack: pack,
    price: price,
    gst: 18,
    shade: shade,
    sample: true,
  );
  final products = [
    p('Interior emulsion, bright white', '3209', 'Litre', '20', 4850, 'White 101'),
    p('Interior emulsion, warm ivory', '3209', 'Litre', '10', 2640, 'Ivory 214'),
    p('Exterior weatherproof', '3209', 'Litre', '20', 6120, 'Sand 330'),
    p('Wall putty', '3214', 'Kg', '40', 1180, ''),
    p('Wood primer, pink', '3208', 'Litre', '4', 940, ''),
    p('Synthetic enamel, gloss black', '3208', 'Litre', '1', 465, 'Black 900'),
    p('Thinner', '3814', 'Litre', '5', 520, ''),
  ];

  const who = [
    ('Shree Ganesh Hardware and Paints', 'Ganesh Paints', '22', 'AAKFS1234', '9800000001', 'Main Road, Supela, Bhilai, Chhattisgarh 490023'),
    ('Maa Durga Traders', 'Durga Colour House', '22', 'BCDPT4821', '9800000002', 'Station Road, Durg, Chhattisgarh 491001'),
    ('Krishna Building Materials', 'Krishna Paints', '27', 'CDEPK9376', '9800000003', 'Wardha Road, Nagpur, Maharashtra 440015'),
    ('Om Sai Colour Centre', 'Om Sai', '22', 'DEFPO5517', '9800000004', 'Civic Centre, Bhilai, Chhattisgarh 490006'),
  ];
  final customers = [
    for (final (i, (legal, trade, state, pan, phone, address)) in who.indexed)
      Customer(
        id: uid('cus'),
        legalName: legal,
        tradeName: trade,
        gstin: _withCheck('$state${pan}A${i + 1}Z'),
        address: address,
        stateCode: state,
        phone: phone,
        sample: true,
      ),
  ];

  InvoiceItem item(int i, double qty, [double discount = 0]) {
    final x = products[i];
    return InvoiceItem(
      productId: x.id,
      name: x.name,
      hsn: x.hsn,
      unit: x.unit,
      pack: x.pack,
      qty: qty,
      rate: x.price,
      discount: discount,
      gst: x.gst ?? 18,
    );
  }

  // (customer, days ago, items, paid)
  final plan = [
    (0, 52, [item(0, 6, 5), item(3, 10)], 'full'),
    (1, 44, [item(2, 4, 4), item(4, 8)], 'full'),
    (2, 33, [item(0, 10, 6), item(1, 5, 6), item(6, 12)], 'part'),
    (3, 21, [item(5, 24), item(4, 12), item(6, 6)], 'none'),
    (0, 12, [item(1, 8, 5), item(3, 20)], 'part'),
    (1, 5, [item(2, 6, 4), item(0, 3, 4)], 'none'),
    (3, 1, [item(3, 30), item(1, 4)], 'full'),
    (0, 0, [item(0, 2), item(5, 10)], 'full'),
  ];

  var n = biz.next;
  final invoices = <Invoice>[];
  for (final (c, ago, items, pay) in plan) {
    final customer = customers[c];
    final calc = calcInvoice(items: items, mode: 'gst', bizState: biz.stateCode, custState: customer.stateCode);
    final date = isoDate(nowIst(now).subtract(Duration(days: ago)));
    final amount = pay == 'full' ? calc.grand : (pay == 'part' ? (calc.grand * 0.4).roundToDouble() : 0.0);
    invoices.add(
      Invoice(
        id: uid('inv'),
        number: invoiceNumber('${fyOf(date)}/', n++),
        date: date,
        mode: 'gst',
        customer: customer,
        items: items,
        calc: calc,
        payments: amount == 0 ? const [] : [Payment(date: date, amount: amount, mode: pay == 'full' ? 'UPI' : 'Cash')],
        createdAt: '${date}T10:00:00.000Z',
        sample: true,
      ),
    );
  }
  return (products: products, customers: customers, invoices: invoices.reversed.toList(), next: n);
}

/// The signed-in demo shop of `--dart-define=DEMO=true`.
AppState demoState({DateTime? now}) {
  final biz = Business(
    id: 'biz_demo',
    name: 'Shree Rang Distributors',
    owner: 'Azzy Verma',
    gstin: '22ABCDE1234F1ZB',
    stateCode: '22',
    phone: '9812345678',
    address: 'Sector 6, Bhilai, Chhattisgarh 490006',
    bank: const Bank(holder: 'Shree Rang Distributors', account: '30012345678', ifsc: 'SBIN0001234', bank: 'State Bank'),
    upi: 'shreerang@sbi',
    prefix: '${fyOf(todayISO(now))}/',
  );
  final s = sampleSet(biz, now: now);
  final first = s.invoices.first;
  final invoices = [
    Invoice.fromJson({...first.toJson(), 'id': 'inv_demo'}),
    ...s.invoices.skip(1),
  ];
  return AppState(
    onboarded: true,
    account: 'demo',
    signedIn: true,
    activeBiz: biz.id,
    businesses: [biz.copyWith(next: s.next)],
    data: {biz.id: ShopData(customers: s.customers, products: s.products, invoices: invoices)},
  );
}
