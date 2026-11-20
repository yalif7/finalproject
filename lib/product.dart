class Product {
  const Product({
    required this.name,
    required this.quantity,
    required this.pricePence,
  });

  final String name;
  final int quantity;
  final int pricePence;

  Map<String, Object> toJson() => {
    'name': name,
    'quantity': quantity,
    'pricePence': pricePence,
  };
}
