import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';
import 'order_detail_screen.dart';

class PlacedScreen extends StatelessWidget {
  final Store store;
  final Map<String, dynamic> order;
  const PlacedScreen({super.key, required this.store, required this.order});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 50, 22, 20),
        children: [
          ReceiptPaper(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: Curves.easeOutBack,
                    builder: (_, value, __) => Transform.scale(
                      scale: value,
                      child: const CircleAvatar(
                        radius: 46,
                        backgroundColor: Color(0xffCFFCE6),
                        child: CircleAvatar(
                          radius: 27,
                          backgroundColor: successGreen,
                          child: Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 38,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                gap(16),
                Text(
                  order['paid'] == true ? 'Payment Success' : 'Order Placed',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                gap(4),
                Text(
                  '₹${order['amount']}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                gap(20),
                const Divider(),
                gap(10),
                receiptLine('Order ID', order['id'].toString()),
                receiptLine('Document', order['file'].toString()),
                receiptLine('Print shop', order['shop'].toString()),
                receiptLine('Collection', order['pickup'].toString()),
                receiptLine(
                  'Payment',
                  order['paid'] == true ? 'Paid' : 'Pay at shop',
                ),
                receiptLine('Sender Name', store.name),
                const Divider(),
                receiptLine('Total', '₹${order['amount']}', strong: true),
                gap(16),
                Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        go(context, OrderDetail(store: store, order: order)),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('Track order'),
                  ),
                ),
              ],
            ),
          ),
          gap(20),
          sub(
            'Your collection code will appear after the shop accepts your order.',
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(22, 12, 22, 26),
      child: full('Back to Home', () => Navigator.pop(context)),
    ),
  );
}
