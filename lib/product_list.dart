import 'package:flutter/material.dart';

import 'product.dart';
import 'products.dart';
import 'stock_adjustment_dialog.dart';

class ProductList extends StatefulWidget {
  const ProductList({
    super.key,
    required this.products,
    this.actions,
    this.showManagerSummary = false,
  });

  final Products products;
  final bool showManagerSummary;
  final Widget Function(ProductEntry entry)? actions;

  @override
  State<ProductList> createState() => _ProductListState();
}

class _ProductListState extends State<ProductList> {
  late final _products = widget.products.watch();

  Future<void> _adjust(ProductEntry entry) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          StockAdjustmentDialog(entry: entry, products: widget.products),
    );
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Stock updated.')));
  }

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
        final lowStockCount = widget.showManagerSummary
            ? entries.where((entry) => entry.product.isLowStock).length
            : 0;
        final list = entries.isEmpty
            ? const Center(child: Text('No products yet.'))
            : ListView.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final product = entry.product;
                  return ListTile(
                    title: Text(product.name),
                    subtitle: Text(
                      'Quantity: ${product.quantity} · £${product.priceText}'
                      '${widget.showManagerSummary && product.isLowStock ? '\nLow stock' : ''}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Adjust stock for ${product.name}',
                          icon: const Icon(Icons.swap_vert),
                          onPressed: () => _adjust(entry),
                        ),
                        if (widget.actions case final actions?) actions(entry),
                      ],
                    ),
                  );
                },
              );
        return Column(
          children: [
            if (widget.showManagerSummary)
              ListTile(
                title: const Text('Inventory summary'),
                subtitle: Text(
                  'Total products: ${entries.length} · Low-stock products: $lowStockCount',
                ),
              ),
            if (lowStockCount > 0)
              ListTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: const Text('Low-stock alert'),
                subtitle: const Text(
                  'Restock products below ${Product.lowStockThreshold} units.',
                ),
                tileColor: Theme.of(context).colorScheme.tertiaryContainer,
                textColor: Theme.of(context).colorScheme.onTertiaryContainer,
                iconColor: Theme.of(context).colorScheme.onTertiaryContainer,
              ),
            Expanded(key: const ValueKey('products'), child: list),
          ],
        );
      },
    );
  }
}
