import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'product.dart';
import 'products.dart';

class StockAdjustmentDialog extends StatefulWidget {
  const StockAdjustmentDialog({
    super.key,
    required this.entry,
    required this.products,
  });

  final ProductEntry entry;
  final Products products;

  @override
  State<StockAdjustmentDialog> createState() => _StockAdjustmentDialogState();
}

class _StockAdjustmentDialogState extends State<StockAdjustmentDialog> {
  final _formKey = GlobalKey<FormState>();
  int? _change;
  String? _error;
  bool _saving = false;

  int? _parseChange(String? value) {
    final input = value?.trim() ?? '';
    if (!RegExp(r'^[+-]?\d+$').hasMatch(input)) return null;
    final change = int.tryParse(input);
    return change != null &&
            change != 0 &&
            change >= -Product.maxSafeInteger &&
            change <= Product.maxSafeInteger
        ? change
        : null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() {
      _saving = true;
      _error = null;
    });

    String message;
    try {
      await widget.products.adjustQuantity(widget.entry.id, _change!);
      if (mounted) Navigator.pop(context, true);
      return;
    } on StockAdjustmentRejected catch (reason) {
      message = switch (reason) {
        StockAdjustmentRejected.insufficientStock =>
          'There is not enough stock for this adjustment.',
        StockAdjustmentRejected.quantityTooLarge =>
          'This adjustment would make the quantity too large.',
      };
    } on ProductChanged {
      message = 'This product is no longer available.';
    } on FirebaseException {
      message = 'Could not adjust stock. Check your access and try again.';
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.entry.product;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text('Adjust stock for ${product.name}'),
        scrollable: true,
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Quantity when opened: ${product.quantity}'),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Change in quantity',
                  helperText: 'Enter 3 to add or -3 to remove.',
                ),
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                ),
                validator: (value) => _parseChange(value) == null
                    ? 'Enter a non-zero whole number.'
                    : null,
                onSaved: (value) => _change = _parseChange(value),
                onFieldSubmitted: (_) => _save(),
              ),
              if (_error case final error?)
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
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save adjustment'),
          ),
        ],
      ),
    );
  }
}
