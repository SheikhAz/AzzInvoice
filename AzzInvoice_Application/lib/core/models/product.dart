// A catalogue product, with the same JSON keys as screens/Products.jsx.
import 'invoice.dart' show numOf;

String _s(Object? v) => v == null ? '' : '$v';

class Product {
  const Product({
    required this.id,
    this.name = '',
    this.brand = '',
    this.hsn = '',
    this.unit = 'Litre',
    this.pack = '',
    this.price = 0,
    this.shade = '',
    this.gst,
    this.sample = false,
  });

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: _s(j['id']),
    name: _s(j['name']),
    brand: _s(j['brand']),
    hsn: _s(j['hsn']),
    unit: _s(j['unit']),
    pack: _s(j['pack']),
    price: numOf(j['price']),
    shade: _s(j['shade']),
    gst: j['gst'] == null ? null : numOf(j['gst']),
    sample: j['sample'] == true,
  );

  final String id, name, brand, hsn, unit, pack, shade;
  final double price;

  /// Null means the product has no slab saved; a bill then uses 18.
  final double? gst;
  final bool sample;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'brand': brand,
    'hsn': hsn,
    'unit': unit,
    'pack': pack,
    'price': price,
    'shade': shade,
    'gst': ?gst,
    if (sample) 'sample': true,
  };
}
