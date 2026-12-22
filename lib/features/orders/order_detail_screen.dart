import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';
import '../../services/receipt_service.dart';
import '../../core/widgets/printer_art.dart';
import '../checkout/online_payment_button.dart';
import '../checkout/browser_payment_button.dart';

class OrderDetail extends StatelessWidget {
  final Store store;
  final Map<String, dynamic> order;
  const OrderDetail({
    super.key,
    required this.store,
    required this.order,
    this.onReorder,
    this.launchCheckout = false,
  });
  final bool launchCheckout;
  final VoidCallback? onReorder;
  @override
  Widget build(BuildContext c) => AnimatedBuilder(
    animation: store,
    builder: (c, _) {
      final o = order;
      final status = o['status'];
      final paid = o['paid'] == true;
      final ready = status == 'READY';
      final reduceMotion = MediaQuery.disableAnimationsOf(c);
      const timelineLabels = {
        'PLACED': 'Order placed',
        'ACCEPTED': 'Accepted by shop',
        'PRINTING': 'Printing',
        'READY': 'Ready for collection',
        'COMPLETED': 'Collected',
      };
      final times = <String, DateTime>{};
      for (final event in (o['history'] as List? ?? [])) {
        if (event is! Map || event['at'] is! String) continue;
        final time = DateTime.tryParse(event['at'] as String);
        if (time != null) times[event['status'].toString()] = time.toLocal();
      }
      final op = store.role == 'Operator';
      final states = ['PLACED', 'ACCEPTED', 'PRINTING', 'READY', 'COMPLETED'];
      Future<void> change(String v) async {
        if (v == 'READY') {
          final confirmed = await showDialog<bool>(
            context: c,
            builder: (dialog) => AlertDialog(
              title: const Text('Mark ready & delete files?'),
              content: const Text(
                'Confirm the print job is physically complete. The print bundle becomes unavailable immediately. Private server files are deleted unless another active order needs them. This cannot be undone.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  child: const Text('Confirm ready'),
                ),
              ],
            ),
          );
          if (confirmed != true) return;
        }
        await store.transition(o, v);
      }

      Future<void> download() async {
        late final Uint8List bytes;
        // Keep the operator informed while the backend renders monochrome pages.
        showDialog<void>(
          context: c,
          barrierDismissible: false,
          builder: (_) => const PopScope(
            canPop: false,
            child: AlertDialog(
              content: Row(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(width: 16),
                  Expanded(child: Text('Preparing print-ready PDF…')),
                ],
              ),
            ),
          ),
        );
        try {
          bytes = (await store.request(
            'GET',
            "/orders/${o['id']}/bundle",
          )) as Uint8List;
        } catch (error) {
          if (c.mounted) {
            Navigator.of(c, rootNavigator: true).pop();
            notice(c, error.toString().replaceFirst('Exception: ', ''));
          }
          return;
        }
        if (!c.mounted) return;
        Navigator.of(c, rootNavigator: true).pop();
        try {
          final path = await FilePicker.platform.saveFile(
            fileName: "${o['id']}.pdf",
            type: FileType.custom,
            allowedExtensions: ['pdf'],
            bytes: Platform.isWindows ? null : bytes,
          );
          if (path != null && Platform.isWindows) {
            await File(path).writeAsBytes(bytes);
          }
          if (path != null && c.mounted) notice(c, 'Print-ready PDF saved.');
        } catch (error) {
          if (c.mounted)
            notice(c, error.toString().replaceFirst('Exception: ', ''));
        }
      }

      Future<void> testRefund() async {
        final agreed = await showDialog<bool>(
          context: c,
          builder: (dialog) => AlertDialog(
            title: const Text('Issue a test refund?'),
            content: const Text(
              'This sends one full refund request to Razorpay test mode.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Request test refund'),
              ),
            ],
          ),
        );
        if (agreed != true) return;
        try {
          await store.request('POST', "/admin/orders/${o['id']}/refund", {
            'confirmation': 'TEST_REFUND',
          });
          await store.refresh();
        } catch (error) {
          if (c.mounted)
            notice(c, error.toString().replaceFirst('Exception: ', ''));
        }
      }

      return Scaffold(
        appBar: AppBar(title: Text('Order ${o['id']}')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (store.error != null) panel(Text(store.error!)),
            if (status == 'PENDING_PAYMENT' && store.role == 'Customer' && o['scheduledPaymentExpiresAt'] is String)
              panel(const Text('Your scheduled slot is reserved for up to 10 minutes, never past collection time. Complete the test checkout promptly.')),
            if (store.role == 'Customer' && o['scheduledPaymentExpired'] == true)
              panel(Text(o['latePayment'] == true
                  ? 'Your slot expired before the payment was confirmed. The payment was captured but no print order was booked. Contact PrintLabs for the test refund.'
                  : 'Your collection reservation expired. Choose a new slot. If you paid, check payment status before trying again.')),
            if (store.role == 'Customer' && o['scheduledPaymentExpired'] == true && !paid)
              full('Check payment status', () async {
                try {
                  final result = await store.request('POST', "/orders/${o['id']}/payment-status") as Map<String, dynamic>;
                  o.addAll(result);
                  await store.refresh();
                  if (c.mounted) notice(c, result['latePayment'] == true
                      ? 'Payment captured; contact PrintLabs for the test refund.'
                      : 'No captured payment confirmed for this expired reservation.');
                } catch (error) {
                  if (c.mounted) notice(c, error.toString().replaceFirst('Exception: ', ''));
                }
              }),
            if (status == 'PENDING_PAYMENT' && store.role == 'Customer')
              if (Platform.isAndroid)
                OnlinePaymentButton(
                  store: store,
                  order: o,
                  autoOpen: launchCheckout,
                )
              else if (Platform.isWindows)
                BrowserPaymentButton(
                  store: store,
                  order: o,
                  autoOpen: launchCheckout,
                )
              else
                panel(
                  const Text(
                    'Open this order on Android or Windows to pay online.',
                  ),
                ),
            if (store.role == 'Customer' && paid && o['latePayment'] != true) ...[
              ReceiptPaper(
                ticket: false,
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: Color(0xffCFFCE6),
                      child: Icon(
                        Icons.check_circle,
                        color: successGreen,
                        size: 36,
                      ),
                    ),
                    gap(8),
                    bold('Payment confirmed'),
                    gap(4),
                    heading('₹${o['amount']}'),
                    gap(8),
                    receiptLine('Order ID', o['id'].toString()),
                    receiptLine('Payment', 'Paid'),
                    TextButton.icon(
                      onPressed: () async {
                        try {
                          if (await savePaymentReceipt(o, store.name) &&
                              c.mounted)
                            notice(c, 'Receipt saved.');
                        } catch (e) {
                          if (c.mounted) notice(c, e.toString());
                        }
                      },
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Download Receipt'),
                    ),
                  ],
                ),
              ),
              gap(16),
            ],
            sub(o['shop'].toString()),
            gap(10),
            AnimatedContainer(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 270),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: ready ? mint : violet,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  AnimatedSwitcher(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 280),
                    child: switch (status) {
                      'PRINTING' => const PrintArt(key: ValueKey('printing')),
                      'READY' => _ReadyBundle(
                        code: o['code']?.toString() ?? '',
                      ),
                      'COMPLETED' => const Icon(
                        Icons.task_alt,
                        color: cream,
                        size: 60,
                      ),
                      _ => const Icon(
                        Icons.receipt_long,
                        color: cream,
                        size: 60,
                      ),
                    },
                  ),
                  gap(12),
                  Text(
                    status == 'READY'
                        ? 'Ready to collect!'
                        : status == 'PRINTING'
                        ? 'Printing your pages'
                        : status == 'COMPLETED'
                        ? 'Order collected'
                        : (timelineLabels[status] ??
                              status.toString().replaceAll('_', ' ')),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ready ? ink : cream,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  gap(6),
                  Text(
                    o['pickup'].toString(),
                    style: TextStyle(color: ready ? violet : mint),
                  ),
                ],
              ),
            ),
            gap(),
            if (o['code'] != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'COLLECTION CODE',
                      style: TextStyle(
                        color: mint,
                        letterSpacing: 1.6,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      o['code'].toString(),
                      style: const TextStyle(
                        color: cream,
                        fontSize: 34,
                        letterSpacing: 5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'Show or say this code at the counter.',
                      style: TextStyle(color: mint),
                    ),
                  ],
                ),
              ),
            gap(),
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bold('Order progress'),
                  if (states.contains(status)) ...[
                    gap(10),
                    StatusProgress(
                      value: (states.indexOf(status) + 1) / states.length,
                    ),
                  ],
                  gap(8),
                  for (final v in states)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        states.indexOf(v) <= states.indexOf(status.toString())
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        color: v == status
                            ? orange
                            : states.indexOf(v) <=
                                  states.indexOf(status.toString())
                            ? Theme.of(c).colorScheme.primary
                            : Theme.of(c).colorScheme.outline,
                      ),
                      title: Text(timelineLabels[v]!),
                      subtitle: times[v] == null
                          ? null
                          : Text(
                              MaterialLocalizations.of(c).formatTimeOfDay(
                                TimeOfDay.fromDateTime(times[v]!),
                              ),
                            ),
                    ),
                ],
              ),
            ),
            gap(),
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bold('Printing requirements'),
                  gap(8),
                  Text(o['file'].toString()),
                  Text('Pages: ${o['pages']}'),
                  Text('Colour pages: ${o['colorPages']}'),
                  Text('${o['paper']} · ${o['sides']} · ${o['copies']} copies'),
                  Text(
                    '${o['orientation'] ?? 'Portrait'} · ${o['perSheet'] ?? '1'} per side · ${o['scaling'] ?? 'Fit to page'}',
                  ),
                  Text(
                    '${o['finishing'] ?? 'None'} · ${o['collated'] == false ? 'Uncollated' : 'Collated'}',
                  ),
                  gap(),
                  Row(
                    children: [
                      Expanded(child: bold('₹${o['amount']}')),
                      badge(
                        paid ? 'Paid' : 'Unpaid',
                        color: paid ? violet : orange,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            gap(),
            if (o['filesStatus'] != null)
              panel(
                ListTile(
                  leading: Icon(
                    o['filesStatus'] == 'deleted'
                        ? Icons.verified_user_outlined
                        : Icons.lock_outline,
                  ),
                  title: Text(switch (o['filesStatus']) {
                    'deleted' => 'Private files deleted',
                    'shared' => 'Files retained for another active print job',
                    _ => 'Secure file deletion pending',
                  }),
                  subtitle: Text(
                    o['filesStatus'] == 'deleted'
                        ? 'The server no longer holds these uploaded files. Order and payment history remain.'
                        : 'The server will automatically retry cleanup when it is safe. This order can no longer be downloaded.',
                  ),
                ),
              ),
            if (o['refund'] is Map)
              panel(Text("Refund · ${(o['refund'] as Map)['status']}")),
            if (store.role == 'Administrator' &&
                o['refundAvailable'] == true &&
                (o['refund'] is! Map ||
                    (o['refund'] as Map)['status'] != 'processed'))
              full('Request test refund', testRefund),
            if (op && status == 'PLACED') ...[
              full('Accept order', () => change('ACCEPTED')),
              OutlinedButton(
                onPressed: () async {
                  final reason = await rejectionReason(c);
                  if (reason != null && c.mounted)
                    await store.transition(o, 'REJECTED', reason: reason);
                },
                child: const Text('Reject'),
              ),
            ],
            if (op && ['ACCEPTED', 'PRINTING'].contains(status))
              full('Download print-ready PDF', download),
            if (op && status == 'ACCEPTED')
              full('Mark printing', () => change('PRINTING')),
            if (op && status == 'PRINTING')
              full('Mark ready & delete files', () => change('READY')),
            if (op && status == 'READY' && !paid)
              full('Record payment received', () => store.receivePayment(o)),
            if (op && status == 'READY')
              full(
                'Hand over & mark completed',
                paid ? () => change('COMPLETED') : null,
              ),
            if (status == 'COMPLETED' && onReorder != null)
              full(
                o['filesStatus'] != null
                    ? 'Upload files to print again'
                    : 'Print again',
                onReorder,
              ),
            if (store.role == 'Administrator' || status == 'REJECTED')
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    bold('Order activity'),
                    for (final event in (o['history'] as List? ?? []))
                      if (event is Map)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(event['status'].toString()),
                          subtitle: Text(
                            "${event['at'] ?? ''}${event['reason'] == null ? '' : ' · ${event['reason']}'}",
                          ),
                        ),
                  ],
                ),
              ),
            if (store.role == 'Customer' &&
                ['PLACED', 'PENDING_PAYMENT'].contains(status))
              OutlinedButton(
                onPressed: () => change('CANCELLED'),
                child: const Text('Cancel order'),
              ),
          ],
        ),
      );
    },
  );
}

class _ReadyBundle extends StatelessWidget {
  const _ReadyBundle({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 118,
    height: 99,
    child: Stack(
      children: [
        Positioned(
          left: 13,
          top: 10,
          right: 19,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: cream,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: violet, width: 2),
            ),
          ),
        ),
        Positioned(
          left: 20,
          top: 4,
          right: 12,
          bottom: 7,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 9, 8, 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: violet, width: 2),
            ),
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: navy,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        code,
                        style: const TextStyle(
                          color: cream,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Container(height: 5, color: orange),
                const SizedBox(height: 7),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(height: 3, width: 34, color: mint),
                ),
              ],
            ),
          ),
        ),
        const Positioned(
          right: 0,
          top: 0,
          child: CircleAvatar(
            radius: 13,
            backgroundColor: Colors.white,
            child: Icon(Icons.check, color: violet, size: 20),
          ),
        ),
      ],
    ),
  );
}
