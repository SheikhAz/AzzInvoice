// The business object of store.jsx (defaultBiz), with the same JSON keys.
import 'invoice.dart' show numOf;

String _s(Object? v) => v == null ? '' : '$v';

class Bank {
  const Bank({this.holder = '', this.account = '', this.ifsc = '', this.bank = ''});

  factory Bank.fromJson(Map<String, dynamic> j) =>
      Bank(holder: _s(j['holder']), account: _s(j['account']), ifsc: _s(j['ifsc']), bank: _s(j['bank']));

  final String holder, account, ifsc, bank;

  Map<String, dynamic> toJson() => {'holder': holder, 'account': account, 'ifsc': ifsc, 'bank': bank};
}

class Business {
  const Business({
    required this.id,
    this.name = '',
    this.owner = '',
    this.gstin = '',
    this.nonGst = false,
    this.address = '',
    this.stateCode = '',
    this.phone = '',
    this.bank = const Bank(),
    this.upi = '',
    this.upiQr = '',
    this.prefix = '',
    this.next = 1,
    this.paper = 'a4',
    this.showBank = true,
    this.pdfTheme = 'green',
  });

  factory Business.fromJson(Map<String, dynamic> j) => Business(
    id: _s(j['id']),
    name: _s(j['name']),
    owner: _s(j['owner']),
    gstin: _s(j['gstin']),
    nonGst: j['nonGst'] == true,
    address: _s(j['address']),
    stateCode: _s(j['stateCode']),
    phone: _s(j['phone']),
    bank: Bank.fromJson((j['bank'] as Map? ?? const {}).cast()),
    upi: _s(j['upi']),
    upiQr: _s(j['upiQr']),
    prefix: _s(j['prefix']),
    next: j['next'] == null ? 1 : numOf(j['next']).toInt(),
    paper: _s(j['paper']).isEmpty ? 'a4' : _s(j['paper']),
    showBank: j['showBank'] != false,
    pdfTheme: _s(j['pdfTheme']).isEmpty ? 'green' : _s(j['pdfTheme']),
  );

  final String id, name, owner, gstin, address, stateCode, phone, upi, upiQr, prefix, paper, pdfTheme;
  final bool nonGst, showBank;
  final Bank bank;
  final int next;

  Business copyWith({int? next, String? paper, bool? showBank, String? pdfTheme}) => Business.fromJson({
    ...toJson(),
    'next': ?next,
    'paper': ?paper,
    'showBank': ?showBank,
    'pdfTheme': ?pdfTheme,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'owner': owner,
    'gstin': gstin,
    'nonGst': nonGst,
    'address': address,
    'stateCode': stateCode,
    'phone': phone,
    'bank': bank.toJson(),
    'upi': upi,
    'upiQr': upiQr,
    'prefix': prefix,
    'next': next,
    'paper': paper,
    'showBank': showBank,
    'pdfTheme': pdfTheme,
  };
}
