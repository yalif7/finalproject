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

  Stream<List<ProductEntry>> watch() => _products.onValue.map((event) {
    final entries = event.snapshot.children.map((child) {
      return (
        id: child.key!,
        product: Product.fromJson(child.value as Map<Object?, Object?>),
      );
    }).toList();
    entries.sort((a, b) => a.product.name.compareTo(b.product.name));
    return entries;
  });

  Future<void> update(ProductEntry entry, Product product) =>
      _saveIfCurrent(entry, product);

  Future<void> delete(ProductEntry entry) => _saveIfCurrent(entry, null);

  Future<void> adjustQuantity(String id, int change) async {
    if (change == 0 ||
        change < -Product.maxSafeInteger ||
        change > Product.maxSafeInteger) {
      throw ArgumentError.value(change, 'change', 'Invalid stock adjustment');
    }

    final quantity = _products.child(id).child('quantity');
    // Load the quantity before starting the transaction so the SDK has a value
    // even when the product-list listener is not active.
    if (!(await quantity.get()).exists) throw const ProductChanged();
    StockAdjustmentRejected? rejection;
    final result = await quantity.runTransaction((value) {
      rejection = null;
      if (value == null) return Transaction.success(null);
      final current = value as num;
      if (change < -current) {
        rejection = StockAdjustmentRejected.insufficientStock;
        return Transaction.abort();
      }
      if (change > Product.maxSafeInteger - current) {
        rejection = StockAdjustmentRejected.quantityTooLarge;
        return Transaction.abort();
      }
      return Transaction.success(current.toInt() + change);
    }, applyLocally: false);

    if (rejection case final reason?) throw reason;
    if (!result.committed || !result.snapshot.exists) {
      throw const ProductChanged();
    }
  }

  Future<void> _saveIfCurrent(ProductEntry entry, Product? replacement) async {
    final expected = entry.product.toJson();
    var matched = false;
    final result = await _products.child(entry.id).runTransaction((value) {
      matched =
          value is Map &&
          value.length == expected.length &&
          expected.entries.every((field) => value[field.key] == field.value);
      // A cold cache can start with null. Let Firebase check the server value
      // without ever turning a missing record into a new product.
      if (value == null) return Transaction.success(null);
      return matched
          ? Transaction.success(replacement?.toJson())
          : Transaction.abort();
    }, applyLocally: false);
    if (!result.committed || !matched) throw const ProductChanged();
  }
}

class ProductChanged implements Exception {
  const ProductChanged();
}

enum StockAdjustmentRejected implements Exception {
  insufficientStock,
  quantityTooLarge,
}
