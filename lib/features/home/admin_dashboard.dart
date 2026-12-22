part of 'home_screen.dart';

extension AdministratorDashboard on _HomeNewState {
  List<Widget> adminDashboard() {
    final counts =
        (overview?['counts'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final byStatus = {
      for (final group in counts) group['_id']: group['count'] as int,
    };
    final count = byStatus.values.fold<int>(0, (sum, value) => sum + value);
    final value = counts
        .where((group) => !['REJECTED', 'CANCELLED'].contains(group['_id']))
        .fold<int>(0, (sum, group) => sum + (group['valuePaise'] as int));
    final paid = counts.fold<int>(
      0,
      (sum, group) => sum + (group['paidPaise'] as int),
    );
    final refunded = counts.fold<int>(
      0,
      (sum, group) => sum + ((group['refundedPaise'] as num?)?.toInt() ?? 0),
    );
    final unpaid = counts
        .where((group) => !['REJECTED', 'CANCELLED'].contains(group['_id']))
        .fold<int>(
          0,
          (sum, group) =>
              sum + (group['valuePaise'] as int) - (group['paidPaise'] as int),
        );
    final net = paid - refunded;
    final active = [
      'PLACED',
      'ACCEPTED',
      'PRINTING',
      'READY',
    ].fold<int>(0, (sum, status) => sum + (byStatus[status] ?? 0));
    return [
      reveal(
        Container(
          padding: const EdgeInsets.all(20),
          decoration: brandSurface(deep: true),
          child: const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PRINTLABS • ADMIN',
                      style: TextStyle(
                        color: mint,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Platform overview',
                      style: TextStyle(
                        color: cream,
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Monitor orders, partners and payments.',
                      style: TextStyle(color: mint, fontSize: 13),
                    ),
                  ],
                ),
              ),
              CircleAvatar(
                backgroundColor: orange,
                foregroundColor: ink,
                child: Text('AD'),
              ),
            ],
          ),
        ),
      ),
      gap(14),
      Row(
        children: [
          stat(
            'Order value',
            overview == null ? '—' : '₹${(value / 100).toStringAsFixed(2)}',
            'Placed orders',
          ),
          const SizedBox(width: 8),
          stat(
            'Total orders',
            overview == null ? '—' : '$count',
            'All records',
          ),
        ],
      ),
      gap(8),
      Row(
        children: [
          stat('Active', overview == null ? '—' : '$active', 'In progress'),
          const SizedBox(width: 8),
          stat(
            'Completed',
            overview == null ? '—' : '${byStatus['COMPLETED'] ?? 0}',
            'Handed over',
          ),
        ],
      ),
      gap(8),
      Row(
        children: [
          stat('Customers', '${overview?['customers'] ?? '—'}', 'Registered'),
          const SizedBox(width: 8),
          stat('Print shops', '${overview?['shopCount'] ?? '—'}', 'All shops'),
        ],
      ),
      gap(10),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bold('Paid vs unpaid', size: 18),
            gap(10),
            StatusProgress(
              value: net + unpaid == 0 ? 0.0 : net / (net + unpaid),
            ),
            gap(10),
            Text(
              '₹${(net / 100).toStringAsFixed(2)} paid after refunds · ₹${(unpaid / 100).toStringAsFixed(2)} unpaid',
            ),
            if (refunded > 0)
              sub('₹${(refunded / 100).toStringAsFixed(2)} refunded'),
          ],
        ),
      ),
      gap(10),
      section('Needs attention', () => pick(1)),
      ...orders(items: s.orders.where((order) => order['status'] == 'PLACED')),
    ];
  }
}

// Reports are calculated by the backend, not the 100-order mobile list.
class AdminReports extends StatefulWidget {
  const AdminReports({super.key, required this.store});
  final Store store;
  @override
  State<AdminReports> createState() => _AdminReportsState();
}

class _AdminReportsState extends State<AdminReports> {
  Map<String, dynamic>? report;
  String? failure;
  bool loading = false;
  int days = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (loading) return;
    setState(() {
      loading = true;
      failure = null;
      report = null;
    });
    try {
      final result = await widget.store.request(
        'GET',
        '/admin/overview?days=$days',
      ) as Map<String, dynamic>;
      if (mounted) setState(() => report = result);
    } catch (e) {
      if (mounted) setState(() => failure = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String money(num paise) => '₹${(paise / 100).toStringAsFixed(2)}';
  @override
  Widget build(BuildContext context) {
    final groups =
        (report?['counts'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final count = groups.fold<num>(
      0,
      (sum, row) => sum + (row['count'] as num),
    );
    final gross = groups.fold<num>(
      0,
      (sum, row) => sum + (row['paidPaise'] as num),
    );
    final refunds = groups.fold<num>(
      0,
      (sum, row) => sum + ((row['refundedPaise'] as num?) ?? 0),
    );
    final unpaid = groups
        .where((row) => !['CANCELLED', 'REJECTED'].contains(row['_id']))
        .fold<num>(
          0,
          (sum, row) =>
              sum + (row['valuePaise'] as num) - (row['paidPaise'] as num),
        );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & analytics'),
        actions: [
          IconButton(
            onPressed: loading ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          eyebrow('ORDER PERFORMANCE'),
          gap(10),
          Wrap(
            spacing: 8,
            children: [
              for (final range in [0, 7, 30, 90])
                ChoiceChip(
                  label: Text(range == 0 ? 'All time' : '$range days'),
                  selected: days == range,
                  onSelected: loading
                      ? null
                      : (_) {
                          setState(() => days = range);
                          load();
                        },
                ),
            ],
          ),
          gap(),
          if (loading) const LinearProgressIndicator(),
          if (failure != null)
            panel(Column(children: [Text(failure!), full('Retry', load)])),
          if (report != null) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: navy,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Collected after refunds',
                    style: TextStyle(color: mint),
                  ),
                  gap(6),
                  Text(
                    money(gross - refunds),
                    style: const TextStyle(
                      fontSize: 30,
                      color: cream,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  gap(12),
                  Text(
                    '$count placed orders · ${money(refunds)} refunded',
                    style: const TextStyle(color: mint),
                  ),
                ],
              ),
            ),
            gap(),
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bold('Payment overview'),
                  gap(8),
                  Text('Paid: ${money(gross)}'),
                  Text('Outstanding: ${money(unpaid)}'),
                  Text('Processed refunds: ${money(refunds)}'),
                ],
              ),
            ),
            gap(),
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bold('Order activity'),
                  gap(),
                  if (groups.isEmpty) const Text('No orders in this period.'),
                  for (final row in groups) ...[
                    Row(
                      children: [
                        Expanded(child: Text(row['_id'].toString())),
                        Text('${row['count']}'),
                      ],
                    ),
                    gap(5),
                    LinearProgressIndicator(
                      value: count == 0 ? 0 : (row['count'] as num) / count,
                      color: violet,
                      backgroundColor: mint,
                    ),
                    gap(12),
                  ],
                ],
              ),
            ),
            gap(),
            sub(
              'Date range is based on order creation time. Payments and refunds show their current state, not cash-flow dates.',
            ),
          ],
        ],
      ),
    );
  }
}
