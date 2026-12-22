import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';

class BrowserPaymentButton extends StatefulWidget {
  const BrowserPaymentButton({
    super.key,
    required this.store,
    required this.order,
    this.autoOpen = false,
  });
  final bool autoOpen;
  final Store store;
  final Map<String, dynamic> order;
  @override
  State<BrowserPaymentButton> createState() => _BrowserPaymentButtonState();
}

class _BrowserPaymentButtonState extends State<BrowserPaymentButton> {
  bool busy = false;
  String? message;
  Uri? link;

  @override
  void initState() {
    super.initState();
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
      link = null;
    });
    try {
      final result = await widget.store.request(
        'POST',
        '/orders/${widget.order['id']}/browser-checkout',
      ) as Map<String, dynamic>;
      final token = result['token'] as String;
      final uri = Uri.parse('$api/checkout/browser').replace(fragment: token);
      // Only the configured PrintLabs API receives this short-lived order-scoped token.
      if (!['http', 'https'].contains(uri.scheme) ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(token)) {
        throw Exception('Invalid checkout link.');
      }
      if (!mounted) return;
      setState(() => link = uri);
      await Process.start('rundll32.exe', [
        'url.dll,FileProtocolHandler',
        uri.toString(),
      ], mode: ProcessStartMode.detached);
      if (mounted)
        setState(
          () => message = 'Complete the test payment in your browser, then return here to check status.',
        );
    } catch (e) {
      if (mounted)
        setState(() => message = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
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
        setState(
          () => message = result['latePayment'] == true
              ? 'Payment captured after your reservation expired. Contact PrintLabs for the test refund.'
              : result['status'] == 'CANCELLED'
                  ? 'Collection reservation expired. Choose a new slot.'
                  : result['paid'] == true
                      ? 'Payment confirmed.'
                      : 'Payment is not yet confirmed. Check your browser checkout.',
        );
    } catch (e) {
      if (mounted)
        setState(() => message = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        bold('Razorpay test payment'),
        gap(6),
        const Text('Secure browser checkout. No real charge in test mode.'),
        gap(12),
        full(
          busy ? 'Connecting…' : 'Open Razorpay test checkout',
          busy ? null : open,
        ),
        OutlinedButton(
          onPressed: busy ? null : check,
          child: const Text('Check payment status'),
        ),
        if (link != null)
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: link.toString()));
              if (context.mounted)
                notice(
                  context,
                  'Checkout link copied. Open in your browser within 15 minutes.',
                );
            },
            child: const Text('Copy checkout link'),
          ),
        if (message != null) Text(message!),
      ],
    ),
  );
}
