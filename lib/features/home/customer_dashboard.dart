part of 'home_screen.dart';

extension CustomerDashboard on _HomeNewState {
  void showOrderUpdates() {
    final entries = [
      for (final order in s.orders)
        for (final event in (order['history'] as List? ?? []))
          if (event is Map && event['at'] is String)
            (
              order: order,
              status: event['status'].toString(),
              date: event['at'] as String,
            ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    const labels = {
      'PLACED': 'Order placed',
      'ACCEPTED': 'Shop accepted your order',
      'PRINTING': 'Printing started',
      'READY': 'Ready for collection',
      'COMPLETED': 'Order collected',
      'CANCELLED': 'Order cancelled',
      'REJECTED': 'Shop declined the order',
      'PAYMENT_RECEIVED': 'Payment received',
    };
    final updates = entries
        .where((entry) => labels.containsKey(entry.status))
        .take(50);
    screen('Order updates', [
      if (updates.isEmpty) panel(const Text('No order updates yet.')),
      for (final update in updates)
        panel(
          ListTile(
            leading: tileIcon(Icons.notifications_outlined),
            title: Text(labels[update.status]!),
            subtitle: Text("${update.order['id']} · ${update.order['shop']}"),
            onTap: () => detail(update.order),
          ),
        ),
    ]);
  }

  Iterable<Map<String, dynamic>> get matchingOrders =>
      (newestFirst ? s.orders : s.orders.reversed).where(
        (o) =>
            (filter == 'All' || o['status'] == filter) &&
            "${o['file']} ${o['shop']} ${o['id']}".toLowerCase().contains(
              search.toLowerCase(),
            ),
      );
  Widget orderCard(Map<String, dynamic> o) => ReferenceFileTile(
    name: o['file'].toString(),
    meta: '${o['status'] ?? 'Order'} · ₹${o['amount'] ?? '–'}',
    onTap: () => detail(o),
  );
  List<Widget> customerHome() => [
    gap(8),
    Container(
      decoration: brandSurface(),
      padding: const EdgeInsets.all(17),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ready to print?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.6,
                  ),
                ),
                gap(4),
                const Text(
                  'Upload a document to get started.',
                  style: TextStyle(color: Color(0xffC5D5D9), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: order,
            style: FilledButton.styleFrom(
              backgroundColor: brandAccent,
              foregroundColor: brandInk,
              minimumSize: const Size(44, 44),
            ),
            child: const Icon(
              Icons.arrow_upward_rounded,
              semanticLabel: 'New print order',
            ),
          ),
        ],
      ),
    ),
    gap(20), bold('Recent Orders', size: 16), gap(16),
    referenceSearch('Try “MAD lab manual”', orderFilters), gap(20),
    if (matchingOrders.isEmpty)
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bold(s.orders.isEmpty ? 'No orders yet' : 'No matching orders'),
            gap(6),
            sub(
              s.orders.isEmpty
                  ? 'Tap + to select files and place your first print order.'
                  : 'Try another search or filter.',
            ),
          ],
        ),
      ),
    if (matchingOrders.isNotEmpty)
      Row(
        children: [
          for (final o in matchingOrders.take(2))
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: SizedBox(
                  height:
                      102.0 *
                      MediaQuery.textScalerOf(context)
                          .scale(1)
                          .clamp(1.0, 1.6)
                          .toDouble(),
                  child: orderCard(o),
                ),
              ),
            ),
          if (matchingOrders.length == 1) const Spacer(),
        ],
      ),
    gap(24),
    Center(
      child: SizedBox(
        width: 120,
        child: OutlinedButton(
          onPressed: showAllOrders,
          child: const Text('View all'),
        ),
      ),
    ),
    gap(24),
    Card(
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            Icons.picture_as_pdf_outlined,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
        title: const Text(
          'Convert to PDF',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        subtitle: const Text(
          'Word, Excel, slides, images and more',
          style: TextStyle(fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: convert,
      ),
    ),
    gap(16),
    // The reference has no shop discovery screen. Preserve the requested live shop availability as compact, real rows.
    Row(
      children: [
        Expanded(child: bold('Print shops', size: 16)),
        TextButton(
          onPressed: () => screen('Print shops', shopCards()),
          child: const Text('View all'),
        ),
      ],
    ),
    if (s.shops.isEmpty) sub('No approved print shops yet.'),
    for (final shop in s.shops.take(2))
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: Text(
              shop['name'].toString(),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            subtitle: Text(
              shop['isOpen'] == true ? 'Open' : 'Closed',
              style: TextStyle(
                color: shop['isOpen'] == true
                    ? successGreen
                    : const Color(0xff999999),
                fontSize: 12,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => go(context, ShopDetails(shop: shop)),
          ),
        ),
      ),
    gap(16),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.notifications_none),
      title: const Text('Order updates'),
      trailing: const Icon(Icons.chevron_right),
      onTap: showOrderUpdates,
    ),
  ];

  List<Widget> customerLibrary() {
    final entries = (newestFirst ? s.documents : s.documents.reversed)
        .where(
          (doc) =>
              documentMatches(doc['name'].toString(), filter) &&
              doc['name'].toString().toLowerCase().contains(
                search.toLowerCase(),
              ),
        )
        .toList();
    final orders = matchingOrders.toList();
    return [
      gap(14),
      bold(showDocuments ? 'My Documents' : 'Recent Orders', size: 16),
      gap(12),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Orders')),
          ButtonSegment(value: true, label: Text('Documents')),
        ],
        selected: {showDocuments},
        onSelectionChanged: (v) => setLibraryMode(v.first),
      ),
      gap(14),
      referenceSearch(
        showDocuments ? 'Search documents' : 'Try “MAD lab manual”',
        showDocuments ? documentFilters : orderFilters,
      ),
      gap(15),
      if (showDocuments) ...[full('Convert a file to PDF', convert), gap(12)],
      if (showDocuments && entries.isEmpty)
        panel(const Text('No matching documents. Upload with the + button.')),
      if (!showDocuments && orders.isEmpty)
        panel(const Text('No matching orders.')),
      if (showDocuments) ...[
        for (final doc in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(child: documentRow(doc)),
          ),
      ] else
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: orders.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent:
                105.0 *
                MediaQuery.textScalerOf(context)
                    .scale(1)
                    .clamp(1.0, 1.6)
                    .toDouble(),
          ),
          itemBuilder: (_, i) => orderCard(orders[i]),
        ),
    ];
  }

  Widget settingRow(String label, IconData icon, VoidCallback action) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        minLeadingWidth: 42,
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 21,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(label, style: const TextStyle(fontSize: 14)),
        trailing: const Icon(Icons.chevron_right, size: 21),
        onTap: action,
      );
  List<Widget> customerSettings() {
    final entries = <(String, IconData, VoidCallback)>[
      ('Profile', Icons.person, () => pick(3)),
      (
        'General',
        Icons.settings,
        () => go(context, AccountSettings(store: s, toggle: widget.toggle)),
      ),
      (
        'Preferences',
        Icons.tune,
        () => go(context, AccountSettings(store: s, toggle: widget.toggle)),
      ),
      ('Payments & History', Icons.receipt_long, showAllOrders),
      (
        'About the App',
        Icons.info_outline,
        () => screen('About PrintLabs', [
          heading('PrintLabs'),
          gap(10),
          sub('Version 1.6.0'),
          gap(16),
          const Text(
            'Upload, print and collect. Private documents are removed from server storage after printing is confirmed.',
          ),
          gap(12),
          TextButton(
            onPressed: showVersionHistory,
            child: const Text('See version history'),
          ),
        ]),
      ),
      (
        'Help & Support',
        Icons.help_outline,
        () => go(context, const HelpCenter()),
      ),
    ];
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
        decoration: brandSurface(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hello,',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            Text(
              s.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.2,
              ),
            ),
            gap(20),
            TextField(
              key: const ValueKey('settings-search'),
              onChanged: changeSearch,
              decoration: const InputDecoration(
                fillColor: Colors.white,
                hintStyle: TextStyle(color: Color(0xff65727A)),
                hintText: 'Try “Appearance”',
                prefixIcon: Icon(Icons.search, color: Colors.grey),
              ),
              style: const TextStyle(color: Colors.black),
            ),
          ],
        ),
      ),
      gap(12),
      for (final entry in entries.where(
        (e) =>
            e.$1.toLowerCase().contains(search.toLowerCase()) ||
            (['General', 'Preferences'].contains(e.$1) &&
                'appearance dark motion'.contains(search.toLowerCase())),
      )) ...[
        if ([
          'Payments & History',
          'About the App',
          'Help & Support',
        ].contains(entry.$1))
          const Divider(indent: 23, endIndent: 23),
        settingRow(entry.$1, entry.$2, entry.$3),
      ],
      gap(20),
      Center(
        child: TextButton(
          onPressed: showVersionHistory,
          child: const Text(
            'App version 1.6.0 · See version history',
            style: TextStyle(fontSize: 10, color: Colors.grey),
          ),
        ),
      ),
    ];
  }

  List<Widget> customerProfile() => [
    gap(8),
    profileIdentity(
      context,
      name: s.name,
      email: s.email,
      role: s.role,
      onEdit: () => go(context, PersonalDetails(store: s)),
    ),
    gap(20),
    bold('Your activity', size: 17),
    gap(10),
    panel(
      Column(
        children: [
          settingRow('Orders', Icons.receipt_long_outlined, showAllOrders),
          const Divider(),
          settingRow('Documents', Icons.folder_open_outlined, showAllDocuments),
        ],
      ),
    ),
    gap(20),
    bold('Account', size: 17),
    gap(10),
    panel(
      Column(
        children: [
          settingRow('Settings', Icons.settings_outlined, () => pick(2)),
          const Divider(),
          settingRow(
            'Help & Support',
            Icons.help_outline,
            () => go(context, const HelpCenter()),
          ),
        ],
      ),
    ),
    gap(20),
    panel(
      Column(
        children: [
          settingRow('Delete account', Icons.delete_outline, confirmDeletion),
          const Divider(),
          TextButton.icon(
            onPressed: signOut,
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('Sign Out', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ),
  ];
}
