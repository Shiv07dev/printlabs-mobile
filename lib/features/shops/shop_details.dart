// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';

class ShopDetails extends StatelessWidget {
  const ShopDetails({super.key, required this.shop, this.onSelect});
  final Map<String, dynamic> shop;
  final VoidCallback? onSelect;

  String rate(dynamic value) =>
      value is num ? '₹${(value / 100).toStringAsFixed(2)}' : 'Not offered';
  String clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final papers = shop['paperRates'] as Map? ?? {};
    final finishing = shop['finishingRates'] as Map? ?? {};
    final policy = shop['slotPolicy'] as Map?;
    final hours = policy?['hours'] as Map?;
    return Scaffold(
      appBar: AppBar(title: const Text('Print shop details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 170,
            decoration: BoxDecoration(
              color: violet,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
              child: Icon(Icons.storefront_rounded, size: 105, color: mint),
            ),
          ),
          gap(16),
          heading(shop['name'].toString()),
          if (shop['address'] != null) sub(shop['address'].toString()),
          gap(8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              badge('Approved shop'),
              badge(
                shop['isOpen'] == true ? '● Open' : '○ Closed',
                color: shop['isOpen'] == true ? violet : orange,
              ),
              badge(
                shop['instant'] == true && shop['isOpen'] != false
                    ? 'Instant available'
                    : 'Scheduled only',
                color: orange,
              ),
            ],
          ),
          gap(),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                eyebrow('PRICES PER PAGE'),
                gap(8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Black & white'),
                  trailing: bold(rate(shop['monoPaise'])),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Colour'),
                  trailing: bold(rate(shop['colorPaise'])),
                ),
                for (final entry in papers.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${entry.key} paper surcharge / sheet'),
                    trailing: Text(rate(entry.value)),
                  ),
                for (final entry in finishing.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${entry.key} / ${entry.key == 'Lamination' ? 'sheet' : 'copy'}',
                    ),
                    trailing: Text(rate(entry.value)),
                  ),
              ],
            ),
          ),
          gap(),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                eyebrow('SERVICES'),
                gap(8),
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  children: [
                    badge('A4'),
                    for (final paper in papers.keys.where((p) => p != 'A4'))
                      badge(paper.toString()),
                    badge('Double-sided'),
                    for (final service in finishing.keys)
                      badge(service.toString()),
                  ],
                ),
              ],
            ),
          ),
          gap(),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                eyebrow('WEEKLY COLLECTION HOURS · IST'),
                gap(8),
                for (final day in [
                  'mon',
                  'tue',
                  'wed',
                  'thu',
                  'fri',
                  'sat',
                  'sun',
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(child: Text(day.toUpperCase())),
                        Text(
                          hours == null
                              ? '09:00–21:00'
                              : hours[day] == null
                              ? 'Closed'
                              : '${clock((hours[day] as Map)['open'] as int)}–${clock((hours[day] as Map)['close'] as int)}',
                        ),
                      ],
                    ),
                  ),
                gap(8),
                sub('Actual slot availability is checked at checkout.'),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: onSelect == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: full('Select this shop', () {
                Navigator.pop(context);
                onSelect!();
              }),
            ),
    );
  }
}
