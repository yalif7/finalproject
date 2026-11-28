import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'product.dart';
import 'products.dart';

class AddProductForm extends StatefulWidget {
  const AddProductForm({
    super.key,
    required this.products,
    required this.onClose,
    this.entry,
  });

  final Products products;
  final ProductEntry? entry;
  final VoidCallback onClose;

  @override
  State<AddProductForm> createState() => _AddProductFormState();
}

class _AddProductFormState extends State<AddProductForm> {
  static const _maxSafeInteger = 9007199254740991;
  static final _wholeNumber = RegExp(r'^\d+$');
  static final _money = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$');

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.entry?.product.name);
  late final _quantity = TextEditingController(
    text: widget.entry?.product.quantity.toString(),
  );
  late final _price = TextEditingController(
    text: widget.entry?.product.priceText,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  int? _parseQuantity(String value) {
    final input = value.trim();
    if (!_wholeNumber.hasMatch(input)) return null;
    final quantity = int.tryParse(input);
    return quantity != null && quantity <= _maxSafeInteger ? quantity : null;
  }

  int? _parsePrice(String value) {
    final match = _money.firstMatch(value.trim());
    if (match == null) return null;
    final fraction = (match[2] ?? '').padRight(2, '0');
    final pence = int.tryParse('${match[1]}$fraction');
    return pence != null && pence <= _maxSafeInteger ? pence : null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final product = Product(
        name: _name.text.trim(),
        quantity: _parseQuantity(_quantity.text)!,
        pricePence: _parsePrice(_price.text)!,
      );
      final entry = widget.entry;
      if (entry == null) {
        await widget.products.add(product);
      } else {
        await widget.products.update(entry, product);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(entry == null ? 'Product added.' : 'Product updated.'),
        ),
      );
      widget.onClose();
    } on ProductChanged {
      if (!mounted) return;
      setState(
        () => _error =
            'This product changed. Reopen it to see the latest details.',
      );
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.code == 'permission-denied'
            ? 'Only managers can save products.'
            : 'Could not save the product. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                widget.entry == null ? 'Add product' : 'Edit product',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'Product name'),
                textInputAction: TextInputAction.next,
                validator: (value) =>
                    value!.trim().isEmpty ? 'Enter a product name.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _quantity,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: widget.entry == null
                      ? 'Starting quantity'
                      : 'Quantity',
                ),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                validator: (value) => _parseQuantity(value!) == null
                    ? 'Enter a non-negative whole number.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _price,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'Price (£)'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                validator: (value) => _parsePrice(value!) == null
                    ? 'Enter a non-negative price with up to two decimal places.'
                    : null,
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save product'),
              ),
              TextButton(
                onPressed: _saving ? null : widget.onClose,
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
