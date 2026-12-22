part of 'home_screen.dart';

extension OperatorDashboard on _HomeNewState {
  Widget statusPipeline() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Today’s pipeline',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
            sub('${s.orders.length} orders'),
          ],
        ),
        gap(10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(5, (i) {
            final labels = ['New', 'Accepted', 'Printing', 'Ready', 'Done'];
            final states = [
              'PLACED',
              'ACCEPTED',
              'PRINTING',
              'READY',
              'COMPLETED',
            ];
            final bg = [
              const Color(0xffe2ecf3),
              mint,
              const Color(0xffffe0d0),
              violet,
              const Color(0xffeae7df),
            ];
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 2,
                  ),
                  decoration: BoxDecoration(
                    color: bg[i],
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${statusCount(states[i])}',
                        style: TextStyle(
                          color: i == 3 ? cream : ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          labels[i],
                          style: TextStyle(
                            color: i == 3 ? cream : ink,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
        gap(10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            minHeight: 5,
            value: s.orders.isEmpty
                ? 0
                : s.orders.where((o) => o['paid'] == true).length /
                      s.orders.length,
            color: violet,
            backgroundColor: const Color(0xffe6b94b),
          ),
        ),
        gap(7),
        Row(
          children: [
            Expanded(
              child: sub(
                '● ${s.orders.where((o) => o['paid'] == true).length} paid',
              ),
            ),
            sub('○ ${s.orders.where((o) => o['paid'] != true).length} unpaid'),
          ],
        ),
      ],
    ),
  );
  Widget shopAction(Map<String, dynamic> o) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: bold(o['id'].toString(), size: 13)),
            badge(
              o['pickup'] == 'Instant' ? 'Instant' : 'Scheduled',
              color: orange,
            ),
          ],
        ),
        gap(5),
        Text(
          '${o['file']} · ${(o['pages'] as List?)?.length ?? 0} pages · ${o['paper']} · ${o['copies']} copies',
          style: const TextStyle(fontSize: 12),
        ),
        gap(10),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            bold('₹${o['amount']}', size: 15),
            badge(
              o['paid'] == true ? '● Paid' : '○ Unpaid',
              color: o['paid'] == true ? violet : const Color(0xff8b6a13),
            ),
            OutlinedButton(
              onPressed: () => reject(o),
              child: const Text('Reject'),
            ),
            FilledButton(
              onPressed: () => s.transition(o, 'ACCEPTED'),
              child: const Text('Accept'),
            ),
          ],
        ),
      ],
    ),
  );
  List<Widget> operatorDashboard() => [
    reveal(
      Container(
        decoration: brandSurface(),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.storefront_rounded, color: mint, size: 19),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'PRINTLABS PARTNER',
                    style: TextStyle(
                      color: mint,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            gap(5),
            Text(
              shopName,
              style: const TextStyle(
                color: cream,
                fontWeight: FontWeight.w900,
                fontSize: 24,
              ),
            ),
            if (shopAddress.isNotEmpty)
              Text(
                shopAddress,
                style: const TextStyle(color: mint, fontSize: 12),
              ),
            gap(14),
            Material(
              color: navy,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    title: Text(
                      shopOpen ? 'Shop open' : 'Shop closed',
                      style: const TextStyle(
                        color: cream,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Live customer availability',
                      style: TextStyle(color: mint, fontSize: 12),
                    ),
                    value: shopOpen,
                    onChanged: s.operatorShop == null || approved != true
                        ? null
                        : setShopOpen,
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    title: const Text(
                      'Instant orders',
                      style: TextStyle(
                        color: cream,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Accept instant work when open',
                      style: TextStyle(color: mint, fontSize: 12),
                    ),
                    value: accepting,
                    onChanged: s.operatorShop == null ? null : setAccepting,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    gap(12),
    if (approved == false)
      panel(
        const ListTile(
          leading: Icon(Icons.schedule),
          title: Text('Shop approval pending'),
          subtitle: Text('Your shop is hidden from customers until approved.'),
        ),
      ),
    if (approved == false)
      TextButton(
        onPressed: loadOperator,
        child: const Text('Refresh approval status'),
      ),
    Row(
      children: [
        stat('Received · loaded orders', '₹$received', 'Paid orders'),
        const SizedBox(width: 10),
        stat('Outstanding · unpaid', '₹$outstanding', 'To collect at counter'),
      ],
    ),
    gap(12),
    statusPipeline(),
    gap(18),
    section('Needs your action', () => pick(1)),
    if (statusCount('PLACED') == 0)
      emptyPanel(
        Icons.inbox_outlined,
        'You’re all caught up',
        'New customer orders will appear here.',
      ),
    for (final o in s.orders.where((o) => o['status'] == 'PLACED').take(3))
      Padding(padding: const EdgeInsets.only(bottom: 9), child: shopAction(o)),
    gap(14),
    section('Ready shelf', showReadyShelf),
    if (statusCount('READY') == 0)
      emptyPanel(
        Icons.inventory_2_outlined,
        'Ready shelf is empty',
        'Prepared bundles will appear here by Collection Code.',
      ),
    LayoutBuilder(
      builder: (c, box) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: s.orders
            .where((o) => o['status'] == 'READY')
            .map(
              (o) => SizedBox(
                width: (box.maxWidth - 8) / 2,
                child: InkWell(
                  onTap: () => detail(o),
                  child: panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bold(o['code']?.toString() ?? '—', size: 24),
                        sub(o['id'].toString()),
                        badge(
                          o['paid'] == true ? '● Paid' : '₹${o['amount']} due',
                          color: o['paid'] == true ? violet : orange,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    ),
    gap(14),
    panel(
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.calendar_month, color: violet),
        title: const Text('Scheduled today'),
        subtitle: Text(
          '${s.orders.where((o) => o['pickup'] != 'Instant').length} orders',
        ),
        trailing: TextButton(
          onPressed: () => pick(3),
          child: const Text('View'),
        ),
      ),
    ),
  ];
}
