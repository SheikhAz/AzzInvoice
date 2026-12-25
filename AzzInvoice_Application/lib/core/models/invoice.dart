// Same JSON shape as the React store, so existing backup files restore unchanged.

/// Accepts the strings or numbers React stores for qty / rate / discount.
double numOf(Object? v) {
  if (v is num) return v.isFinite ? v.toDouble() : 0;
  final m = RegExp(r'^\s*[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?').firstMatch('${v ?? ''}');
  return m == null ? 0 : double.parse(m.group(0)!.trim());
}

String _s(Object? v) => v == null ? '' : '$v';

class Customer {
  const Customer({
    this.id = '',
    this.legalName = '',
    this.tradeName = '',
    this.gstin = '',
    this.address = '',
    this.stateCode = '',
    this.phone = '',
    this.gstStatus,
    this.sample = false,
  });

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: _s(j['id']),
    legalName: _s(j['legalName']),
    tradeName: _s(j['tradeName']),
    gstin: _s(j['gstin']),
    address: _s(j['address']),
    stateCode: _s(j['stateCode']),
    phone: _s(j['phone']),
    gstStatus: j['gstStatus'] as String?,
    sample: j['sample'] == true,
  );

  final String id, legalName, tradeName, gstin, address, stateCode, phone;
  final String? gstStatus;
  final bool sample;

  String get displayName => tradeName.isNotEmpty ? tradeName : legalName;

  Map<String, dynamic> toJson() => {
    'id': id,
    'legalName': legalName,
    'tradeName': tradeName,
    'gstin': gstin,
    'address': address,
    'stateCode': stateCode,
    'phone': phone,
    if (gstStatus != null) 'gstStatus': gstStatus,
    if (sample) 'sample': true,
  };
}

class InvoiceItem {
  const InvoiceItem({
    this.key,
    this.productId = '',
    this.name = '',
    this.hsn = '',
    this.unit = '',
    this.pack = '',
    this.qty = 0,
    this.rate = 0,
    this.discount = 0,
    this.gst = 18,
  });

  factory InvoiceItem.fromJson(Map<String, dynamic> j) => InvoiceItem(
    key: j['key'] as String?,
    productId: _s(j['productId']),
    name: _s(j['name']),
    hsn: _s(j['hsn']),
    unit: _s(j['unit']),
    pack: _s(j['pack']),
    qty: numOf(j['qty']),
    rate: numOf(j['rate']),
    discount: numOf(j['discount']),
    gst: numOf(j['gst']),
  );

  final String? key;
  final String productId, name, hsn, unit, pack;
  final double qty, rate, discount, gst;

  Map<String, dynamic> toJson() => {
    if (key != null) 'key': key,
    'productId': productId,
    'name': name,
    'hsn': hsn,
    'unit': unit,
    'pack': pack,
    'qty': qty,
    'rate': rate,
    'discount': discount,
    'gst': gst,
  };
}

class CalcLine {
  const CalcLine({
    required this.item,
    required this.gross,
    required this.disc,
    required this.taxable,
    required this.gstRate,
    required this.igst,
    required this.cgst,
    required this.sgst,
    required this.tax,
    required this.amount,
  });

  factory CalcLine.fromJson(Map<String, dynamic> j) => CalcLine(
    item: InvoiceItem.fromJson(j),
    gross: numOf(j['gross']),
    disc: numOf(j['disc']),
    taxable: numOf(j['taxable']),
    gstRate: numOf(j['gstRate']),
    igst: numOf(j['igst']),
    cgst: numOf(j['cgst']),
    sgst: numOf(j['sgst']),
    tax: numOf(j['tax']),
    amount: numOf(j['amount']),
  );

  final InvoiceItem item;
  final double gross, disc, taxable, gstRate, igst, cgst, sgst, tax, amount;

  Map<String, dynamic> toJson() => {
    ...item.toJson(),
    'gross': gross,
    'disc': disc,
    'taxable': taxable,
    'gstRate': gstRate,
    'igst': igst,
    'cgst': cgst,
    'sgst': sgst,
    'tax': tax,
    'amount': amount,
  };
}

class HsnRow {
  const HsnRow({required this.hsn, required this.rate, this.taxable = 0, this.cgst = 0, this.sgst = 0, this.igst = 0});

  factory HsnRow.fromJson(Map<String, dynamic> j) => HsnRow(
    hsn: _s(j['hsn']),
    rate: numOf(j['rate']),
    taxable: numOf(j['taxable']),
    cgst: numOf(j['cgst']),
    sgst: numOf(j['sgst']),
    igst: numOf(j['igst']),
  );

  final String hsn;
  final double rate, taxable, cgst, sgst, igst;

  Map<String, dynamic> toJson() => {'hsn': hsn, 'rate': rate, 'taxable': taxable, 'cgst': cgst, 'sgst': sgst, 'igst': igst};
}

class InvoiceCalc {
  const InvoiceCalc({
    this.lines = const [],
    this.hsn = const [],
    this.inter = false,
    this.gst = true,
    this.gross = 0,
    this.discount = 0,
    this.taxable = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.tax = 0,
    this.total = 0,
    this.roundOff = 0,
    this.grand = 0,
  });

  factory InvoiceCalc.fromJson(Map<String, dynamic> j) => InvoiceCalc(
    lines: [for (final l in (j['lines'] as List? ?? const [])) CalcLine.fromJson((l as Map).cast())],
    hsn: [for (final h in (j['hsn'] as List? ?? const [])) HsnRow.fromJson((h as Map).cast())],
    inter: j['inter'] == true,
    gst: j['gst'] == true,
    gross: numOf(j['gross']),
    discount: numOf(j['discount']),
    taxable: numOf(j['taxable']),
    cgst: numOf(j['cgst']),
    sgst: numOf(j['sgst']),
    igst: numOf(j['igst']),
    tax: numOf(j['tax']),
    total: numOf(j['total']),
    roundOff: numOf(j['roundOff']),
    grand: numOf(j['grand']),
  );

  final List<CalcLine> lines;
  final List<HsnRow> hsn;
  final bool inter, gst;
  final double gross, discount, taxable, cgst, sgst, igst, tax, total, roundOff, grand;

  Map<String, dynamic> toJson() => {
    'lines': [for (final l in lines) l.toJson()],
    'inter': inter,
    'gst': gst,
    'gross': gross,
    'discount': discount,
    'taxable': taxable,
    'cgst': cgst,
    'sgst': sgst,
    'igst': igst,
    'tax': tax,
    'total': total,
    'roundOff': roundOff,
    'grand': grand,
    'hsn': [for (final h in hsn) h.toJson()],
  };
}

class Payment {
  const Payment({required this.date, required this.amount, this.mode = 'Cash'});

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(date: _s(j['date']), amount: numOf(j['amount']), mode: _s(j['mode']));

  final String date, mode;
  final double amount;

  Map<String, dynamic> toJson() => {'date': date, 'amount': amount, 'mode': mode};
}

class Invoice {
  const Invoice({
    required this.id,
    required this.number,
    required this.date,
    required this.mode,
    required this.customer,
    required this.calc,
    this.vehicle = '',
    this.items = const [],
    this.payments = const [],
    this.createdAt = '',
    this.sample = false,
    this.deviceId,
  });

  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
    id: _s(j['id']),
    number: _s(j['number']),
    date: _s(j['date']),
    mode: _s(j['mode']),
    customer: Customer.fromJson((j['customer'] as Map? ?? const {}).cast()),
    calc: InvoiceCalc.fromJson((j['calc'] as Map? ?? const {}).cast()),
    vehicle: _s(j['vehicle']),
    items: [for (final i in (j['items'] as List? ?? const [])) InvoiceItem.fromJson((i as Map).cast())],
    payments: [for (final p in (j['payments'] as List? ?? const [])) Payment.fromJson((p as Map).cast())],
    createdAt: _s(j['createdAt']),
    sample: j['sample'] == true,
    deviceId: j['deviceId'] as String?,
  );

  /// The device that made the bill.
  final String? deviceId;

  /// [date] is yyyy-mm-dd; [mode] is 'gst' or 'simple'.
  final String id, number, date, mode, vehicle, createdAt;
  final Customer customer;
  final InvoiceCalc calc;
  final List<InvoiceItem> items;
  final List<Payment> payments;
  final bool sample;

  bool get isGst => mode == 'gst';

  Invoice withDevice(String device) => Invoice.fromJson({...toJson(), 'deviceId': device});

  Invoice withPayments(List<Payment> next) => Invoice(
    deviceId: deviceId,
    id: id,
    number: number,
    date: date,
    mode: mode,
    customer: customer,
    calc: calc,
    vehicle: vehicle,
    items: items,
    payments: next,
    createdAt: createdAt,
    sample: sample,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'date': date,
    'mode': mode,
    'customer': customer.toJson(),
    'vehicle': vehicle,
    'items': [for (final i in items) i.toJson()],
    'calc': calc.toJson(),
    'payments': [for (final p in payments) p.toJson()],
    'createdAt': createdAt,
    if (deviceId != null) 'deviceId': deviceId,
    if (sample) 'sample': true,
  };
}
