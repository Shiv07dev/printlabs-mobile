// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';

class OnlinePaymentButton extends StatefulWidget {
  const OnlinePaymentButton({
    super.key,
    required this.store,
    required this.order,
    this.autoOpen = false,
  });
  final bool autoOpen;
  final Store store;
  final Map<String, dynamic> order;

  @override
  State<OnlinePaymentButton> createState() => _OnlinePaymentButtonState();
}

class _OnlinePaymentButtonState extends State<OnlinePaymentButton> {
  final _razorpay = Razorpay();
  bool busy = false;
  String? message;

  @override
  void initState() {
    super.initState();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, confirm);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, failed);
    if (widget.autoOpen)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !busy && widget.order['paid'] != true) open();
      });
  }

  Future<void> open() async {
    if (busy || widget.order['paid'] == true) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final id = widget.order['id'];
      final config = (await widget.store.request(
        'POST',
        '/orders/$id/checkout',
      )) as Map<String, dynamic>;
      if (!mounted) return;
      _razorpay.open({
        'name': 'PrintLabs',
        'description': 'Test checkout',
        'key': config['key'],
        'order_id': config['gatewayId'],
        'amount': config['amount'],
        'currency': config['currency'],
        if (config['timeout'] is int) 'timeout': config['timeout'],
      });
    } catch (error) {
      if (mounted) finish(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> confirm(PaymentSuccessResponse payment) async {
    try {
      final id = widget.order['id'];
      final result = await widget.store.request('POST', '/orders/$id/payment-confirmation', {
        'paymentId': payment.paymentId,
        'signature': payment.signature,
      }) as Map<String, dynamic>;
      widget.order.addAll(result);
      await widget.store.refresh();
      if (mounted) finish(result['latePayment'] == true
          ? 'Payment captured after your reservation expired. Contact PrintLabs for the test refund.'
          : 'Payment confirmed.');
    } catch (_) {
      if (mounted)
        finish('Waiting for confirmation. Check your order shortly.');
    }
  }

  Future<void> check() async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final result = await widget.store.request(
        'POST',
        '/orders/${widget.order['id']}/payment-status',
      ) as Map<String, dynamic>;
      widget.order.addAll(result);
      await widget.store.refresh();
      if (mounted)
        finish(
          result['latePayment'] == true
              ? 'Payment captured after your reservation expired. Contact PrintLabs for the test refund.'
              : result['status'] == 'CANCELLED'
                  ? 'Collection reservation expired. Choose a new slot.'
                  : result['paid'] == true
                      ? 'Payment confirmed.'
                      : 'Payment is not yet confirmed. Check status before retrying.',
        );
    } catch (error) {
      if (mounted) finish(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  void failed(PaymentFailureResponse response) {
    finish(switch (response.code) {
      Razorpay.PAYMENT_CANCELLED =>
        'Checkout cancelled. You can retry this order.',
      Razorpay.NETWORK_ERROR =>
        'The payment connection failed. Check your connection and retry.',
      _ => 'Payment could not be confirmed. Check the order status before retrying.',
    });
  }

  void finish(String value) {
    if (!mounted) return;
    setState(() {
      busy = false;
      message = value;
    });
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (message != null) Text(message!),
      full(
        busy ? 'Connecting…' : 'Open Razorpay test checkout',
        busy ? null : open,
      ),
      OutlinedButton(
        onPressed: busy ? null : check,
        child: const Text('Check payment status'),
      ),
    ],
  );
}
