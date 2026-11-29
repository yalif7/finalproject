class Product {
  static const lowStockThreshold = 5;

  bool get isLowStock => quantity < lowStockThreshold;
  static const maxSafeInteger = 9007199254740991;

  const Product({
    required this.name,
    required this.quantity,
    required this.pricePence,
  });

  final String name;
  final int quantity;
  final int pricePence;

  factory Product.fromJson(Map<Object?, Object?> data) => Product(
    name: data['name'] as String,
    quantity: (data['quantity'] as num).toInt(),
    pricePence: (data['pricePence'] as num).toInt(),
  );

  String get priceText =>
      '${pricePence ~/ 100}.${(pricePence % 100).toString().padLeft(2, '0')}';

  Map<String, Object> toJson() => {
    'name': name,
    'quantity': quantity,
    'pricePence': pricePence,
  };
}

typedef ProductEntry = ({String id, Product product});
