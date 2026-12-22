import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Creates a payment acknowledgement only for a backend-confirmed paid order.
/// Does not attempt to represent a GST/tax invoice or expose gateway secrets.
Future<bool> savePaymentReceipt(
  Map<String, dynamic> order,
  String customerName,
) async {
  if (order['paid'] != true || order['id'] == null) {
    throw StateError('Only confirmed payments have a receipt.');
  }
  final font = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Inter-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Inter-Bold.ttf'),
  );
  final amount = (order['amount'] as num).toStringAsFixed(2);
  final paymentEvents = (order['history'] as List? ?? const [])
      .whereType<Map>()
      .where((e) => e['status'] == 'PAYMENT_RECEIVED' && e['at'] != null);
  final paidAt =
      DateTime.tryParse(order['paidAt']?.toString() ?? '') ??
      (paymentEvents.isEmpty
          ? null
          : DateTime.tryParse(paymentEvents.last['at'].toString()));
  final date = paidAt?.toUtc().add(const Duration(hours: 5, minutes: 30));
  final method = order['paymentMethod'] == 'ONLINE'
      ? 'Razorpay test checkout'
      : order['paymentMethod'] == 'OFFLINE'
      ? 'Pay at shop'
      : 'Confirmed payment';
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: font, bold: bold),
  );
  pw.Widget line(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 8),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: pw.Text(label)),
        pw.SizedBox(width: 12),
        pw.Expanded(child: pw.Text(value, textAlign: pw.TextAlign.right)),
      ],
    ),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(30),
      build: (_) => [
        pw.Center(
          child: pw.Text(
            'PrintLabs',
            style: pw.TextStyle(font: bold, fontSize: 24),
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Center(
          child: pw.Text(
            'Payment receipt',
            style: pw.TextStyle(font: bold, fontSize: 16),
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Center(
          child: pw.Text(
            'INR $amount',
            style: pw.TextStyle(font: bold, fontSize: 22),
          ),
        ),
        pw.Divider(),
        line('Order ID', order['id'].toString()),
        line('Customer', order['customer']?.toString() ?? customerName),
        line('Print shop', order['shop'].toString()),
        line('Document(s)', order['file'].toString()),
        line('Payment method', method),
        if (date != null)
          line(
            'Payment time (IST)',
            date.toIso8601String().substring(0, 16).replaceFirst('T', ' '),
          ),
        line('Status', 'Payment confirmed'),
        pw.Divider(),
        line('Total received', 'INR $amount'),
        pw.SizedBox(height: 16),
        pw.Text(
          'Order payment acknowledgement. This is not a tax invoice.',
          style: const pw.TextStyle(fontSize: 9),
        ),
      ],
    ),
  );
  final bytes = await doc.save();
  final path = await FilePicker.platform.saveFile(
    fileName: '${order['id']}-receipt.pdf',
    type: FileType.custom,
    allowedExtensions: ['pdf'],
    bytes: Platform.isWindows ? null : bytes,
  );
  if (path == null) return false;
  if (Platform.isWindows) await File(path).writeAsBytes(bytes);
  return true;
}
