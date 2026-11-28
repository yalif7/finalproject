import 'package:flutter/material.dart';

import 'product.dart';
import 'products.dart';

class ProductList extends StatefulWidget {
  const ProductList({super.key, required this.products, this.actions});

  final Products products;
  final Widget Function(ProductEntry entry)? actions;

  @override
  State<ProductList> createState() => _ProductListState();
}

class _ProductListState extends State<ProductList> {
  late final _products = widget.products.watch();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ProductEntry>>(
      stream: _products,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load products.'));
        }
        final entries = snapshot.data;
        if (entries == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (entries.isEmpty) {
          return const Center(child: Text('No products yet.'));
        }
        return ListView.builder(
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final product = entry.product;
            return ListTile(
              title: Text(product.name),
              subtitle: Text(
                'Quantity: ${product.quantity} · £${product.priceText}',
              ),
              trailing: widget.actions?.call(entry),
            );
          },
        );
      },
    );
  }
}
