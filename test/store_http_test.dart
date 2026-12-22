import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:printlabs/data/local_store.dart';

void main() {
  final operatorEmail = Platform.environment['PRINTLABS_TEST_OPERATOR_EMAIL'];
  final adminEmail = Platform.environment['PRINTLABS_TEST_ADMIN_EMAIL'];
  final password = Platform.environment['PRINTLABS_TEST_PASSWORD'];

  test(
    'Flutter stores complete a live pay-at-shop workflow over HTTP',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final customer = Store();
      final operator = Store();
      final admin = Store();
      addTearDown(customer.dispose);
      addTearDown(operator.dispose);
      addTearDown(admin.dispose);

      await admin.signIn(adminEmail!, password!);
      expect(admin.role, 'Administrator');
      final shops = (await admin.request('GET', '/admin/shops')) as List;
      final shop = shops.singleWhere(
        (entry) => entry['name'] == 'Flutter integration shop',
      ) as Map;
      await admin.request('PATCH', "/admin/shops/${shop['id']}", {
        'approved': true,
      });

      final nonce = Random.secure().nextInt(1 << 31);
      await customer.signIn(
        'flutter-$nonce@example.test',
        password,
        newName: 'Test customer',
      );
      await operator.signIn(operatorEmail!, password);
      expect(customer.role, 'Customer');
      expect(operator.role, 'Operator');

      await operator.request('PATCH', '/operator/shop', {
        'paperRates': {'Letter': 25},
        'finishingRates': {'Staple': 50},
      });
      final officeFixture = await File('../backend/test/fixtures/sample.docx')
          .readAsBytes();
      final converted = await customer.upload(
        'sample.docx',
        officeFixture,
        false,
      );
      expect(converted['pageCount'], 1);
      final pdfFile = pdf.Document()
        ..addPage(pdf.Page(build: (_) => pdf.Text('PrintLabs integration')));
      final uploaded = await customer.upload(
        'client-upload.pdf',
        await pdfFile.save(),
        false,
      );
      final config = <String, dynamic>{
        'documentIds': [uploaded['id']],
        'shopId': shop['id'],
        'pages': [1],
        'colorPages': [1],
        'copies': 1,
        'paper': 'Letter',
        'sides': 'Single-sided',
        'orientation': 'Landscape',
        'scaling': 'Fit to page',
        'finishing': 'Staple',
        'perSheet': '2',
        'collated': true,
        'slot': null,
      };
      final quote = await customer.request('POST', '/quotes', config) as Map;
      expect(quote['paperExtraPaise'], 25);
      expect(quote['finishingExtraPaise'], 50);
      final order = await customer.place({
        ...config,
        'expectedPaise': quote['totalPaise'],
        'requestId': 'e1e61055-a509-4140-94b1-0cb4950a1130',
      });
      expect(order['paid'], false);
      final id = order['id'];
      final operatorOrders = await operator.request('GET', '/orders') as List;
      final job = operatorOrders.singleWhere(
        (entry) => entry['id'] == id,
      ) as Map<String, dynamic>;
      await operator.transition(job, 'ACCEPTED');
      expect(job['code'], matches(RegExp(r'^\d{4}$')));
      final bundle =
          await operator.request('GET', '/orders/$id/bundle') as List<int>;
      expect(String.fromCharCodes(bundle.take(4)), '%PDF');
      await operator.transition(job, 'PRINTING');
      await operator.transition(job, 'READY');
      expect(job['paid'], false);
      await operator.receivePayment(job);
      await operator.transition(job, 'COMPLETED');
      expect(job['status'], 'COMPLETED');
      final finalOrders = await customer.request('GET', '/orders') as List;
      expect(
        (finalOrders.singleWhere((entry) => entry['id'] == id)
            as Map)['status'],
        'COMPLETED',
      );
      await customer.logout();
      await operator.logout();
      await admin.logout();
    },
    skip: operatorEmail == null || adminEmail == null || password == null,
    timeout: const Timeout(Duration(seconds: 50)),
  );
}
