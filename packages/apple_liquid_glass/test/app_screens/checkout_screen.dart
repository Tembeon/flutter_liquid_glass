import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

enum Shipping() {
  standard,
  express,
}

enum Payment() {
  card,
  invoice,
}

class const CheckoutScreen({super.key}) extends StatefulWidget {
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState() extends State<CheckoutScreen> {
  int count = 1;
  Shipping shipping = Shipping.standard;

  Future<void> pay() async {
    final payment = await showGlassActionSheet(
      context: context,
      title: const Text('Pay with'),
      actions: const [
        GlassAlertAction(value: Payment.card, child: Text('Card')),
        GlassAlertAction(value: Payment.invoice, child: Text('Invoice')),
        GlassAlertCancel(child: Text('Cancel')),
      ],
    );
    if (payment == null || !mounted) return;
    showGlassToast(
      context: context,
      toast: const GlassToast(
        icon: Icon(CupertinoIcons.checkmark_circle_fill),
        title: Text('Order placed'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(title: Text('Checkout')),
    child: ListView(
      children: [
        GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Beans'),
              subtitle: Text('$count bags'),
              accessories: [
                .custom(
                  GlassStepper(
                    value: count.toDouble(),
                    min: 1,
                    max: 9,
                    onChanged: (v) => setState(() => count = v.round()),
                  ),
                ),
              ],
            ),
          ],
        ),
        GlassListSection(
          header: const Text('Shipping'),
          children: [
            for (final option in Shipping.values)
              GlassListRow(
                title: Text(option.name),
                accessories: [if (option == shipping) const .checkmark()],
                onPressed: () => setState(() => shipping = option),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: GlassButton.prominent(
            onPressed: pay,
            child: Text('Pay ${count * 12} EUR'),
          ),
        ),
      ],
    ),
  );
}
