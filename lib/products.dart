import 'package:firebase_database/firebase_database.dart';

import 'product.dart';

class Products {
  Products(FirebaseDatabase database) : _products = database.ref('products');

  final DatabaseReference _products;

  Future<String> add(Product product) async {
    final reference = _products.push();
    await reference.set(product.toJson());
    return reference.key!;
  }
}
