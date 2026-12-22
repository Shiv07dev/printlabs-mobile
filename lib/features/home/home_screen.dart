import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../services/document_service.dart';
import '../documents/document_preview.dart';
import '../documents/convert_pdf_screen.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';
import '../checkout/new_order_screen.dart';
import '../orders/order_detail_screen.dart';
import '../operator/collection_slots_screen.dart';
import '../shared/simple_screen.dart';
import '../profile/account_screens.dart';
import '../shops/shop_details.dart';

part 'customer_dashboard.dart';
part 'operator_dashboard.dart';
part 'admin_dashboard.dart';

class Home extends StatefulWidget {
  final Store store;
  final VoidCallback toggle;
  final VoidCallback? onSessionEnded;
  const Home({
    super.key,
    required this.store,
    required this.toggle,
    this.onSessionEnded,
  });
  @override
  State<Home> createState() => _HomeNewState();
}

bool documentMatches(String file, String filter) {
  final ext = file.split('.').last.toLowerCase();
  return switch (filter) {
    'PDF' => ext == 'pdf',
    'Word' => ['doc', 'docx', 'odt', 'rtf'].contains(ext),
    'Spreadsheets' => ['xls', 'xlsx', 'ods', 'csv', 'tsv'].contains(ext),
    'Slides' => ['ppt', 'pptx', 'odp'].contains(ext),
    'Images' => [
      'png',
      'jpg',
      'jpeg',
      'bmp',
      'gif',
      'tif',
      'tiff',
      'webp',
    ].contains(ext),
    'Converted' => false,
    _ => true,
  };
}

class _HomeNewState extends State<Home> {
  int tab = 0;
  final homeScaffold = GlobalKey<ScaffoldState>();
  String filter = 'All';
  bool get accepting => s.operatorShop?['instant'] == true;
  bool get shopOpen => s.operatorShop?['isOpen'] == true;
  final adminRecords = <bool, List<Map<String, dynamic>>>{};
  final adminLoading = <bool>{};
  String search = '';
  bool showDocuments = false;
  Store get s => widget.store;
  bool get customer => s.role == 'Customer';
  bool get operator => s.role == 'Operator';
  void order() => go(context, NewOrder(store: s));
  void convert() => go(context, ConvertPdfScreen(store: s));
  void detail(Map<String, dynamic> o) => go(
    context,
    OrderDetail(
      store: s,
      order: o,
      onReorder: customer ? () => reorder(o) : null,
    ),
  );
  Future<void> reorder(Map<String, dynamic> o) async {
    if (o['filesStatus'] != null) {
      notice(
        context,
        'Print files are no longer available for this order. Upload them again.',
      );
      if (mounted) go(context, NewOrder(store: s));
      return;
    }
    final ids = (o['documentIds'] as List?) ?? [];
    if (ids.isEmpty) {
      notice(
        context,
        'Original documents are no longer available. Upload them again.',
      );
      return;
    }
    try {
      final docs = <LocalDocument>[];
      for (final id in ids) {
        final doc = s.documents
            .where((d) => d['_id'] == id && d['removingAt'] == null)
            .firstOrNull;
        if (doc == null)
          throw Exception(
            'A document was removed. Upload the original files again.',
          );
        docs.add(
          await DocumentService(s).load(id.toString(), doc['name'].toString()),
        );
      }
      if (mounted) go(context, NewOrder(store: s, initialDocuments: docs));
    } catch (e) {
      if (mounted) notice(context, e.toString());
    }
  }

  Future<void> reject(Map<String, dynamic> o) async {
    final reason = await rejectionReason(context);
    if (reason != null && mounted)
      await s.transition(o, 'REJECTED', reason: reason);
  }

  void screen(String title, List<Widget> children) =>
      go(context, SimpleScreen(title, children));
  void pick(int i) {
    setState(() {
      tab = i;
      filter = 'All';
      search = '';
    });
    if (!customer && !operator && (i == 2 || i == 3)) adminList(i == 2);
    if (i == 0 && !customer && !operator && s.hasSession) loadOverview();
  }

  void changeSearch(String value) => setState(() => search = value);
  void setLibraryMode(bool value) => setState(() {
    showDocuments = value;
    search = '';
    filter = 'All';
  });
  void showAllOrders() {
    pick(1);
    setLibraryMode(false);
  }

  void showAllDocuments() {
    pick(1);
    setLibraryMode(true);
  }

  void showVersionHistory() => screen('Version History', [
    heading('Version History'),
    gap(20),
    for (final release in [
      (
        '1.6.0',
        'Brand and experience update',
        'New visual identity, animated onboarding and navigation, improved session restoration and Android notification setup.',
      ),
      (
        '1.5.1',
        'Reference UI',
        'Monochrome Figma layouts, document tiles and checkout screens.',
      ),
      (
        '1.5.0',
        'Connected Operations',
        'Partner website, private storage, Razorpay test checkout and file deletion.',
      ),
      ('1.4.3', 'Premium UI', 'Previous visual and motion update.'),
    ]) ...[
      bold(release.$1),
      gap(4),
      bold(release.$2, size: 14),
      sub(release.$3),
      gap(12),
      const Divider(),
      gap(12),
    ],
  ]);
  void returnToLogin() {
    if (!mounted) return;
    final callback = widget.onSessionEnded;
    if (callback != null) {
      callback();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  Future<void> signOut() async {
    try {
      await s.logout();
    } catch (_) {
      if (mounted)
        notice(
          context,
          'Signed out on this device. Server could not be reached.',
        );
    }
    returnToLogin();
  }

  void customerMenu() => homeScaffold.currentState?.openEndDrawer();
  Widget customerDrawer() => Drawer(
    width: (MediaQuery.sizeOf(context).width * .76)
        .clamp(240.0, 350.0)
        .toDouble(),
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(),
    child: SafeArea(
      child: Builder(
        builder: (drawerContext) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Close menu',
                onPressed: () => Navigator.pop(drawerContext),
                icon: const Icon(Icons.close),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                children: [
                  referenceTitle(s.name),
                  gap(22),
                  const Divider(),
                  gap(16),
                  for (final item in [
                    ('Profile', Icons.person, () => pick(3)),
                    ('Settings', Icons.settings, () => pick(2)),
                    (
                      'Help',
                      Icons.help_outline,
                      () => go(context, const HelpCenter()),
                    ),
                    ('Documents', Icons.grid_view, showAllDocuments),
                  ])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          item.$2,
                          color: Theme.of(context).colorScheme.onPrimary,
                          size: 21,
                        ),
                      ),
                      title: Text(item.$1),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.pop(drawerContext);
                        item.$3();
                      },
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: TextButton.icon(
                onPressed: () {
                  Navigator.pop(drawerContext);
                  signOut();
                },
                icon: const Icon(Icons.logout, color: Colors.red),
                label: const Text(
                  'Sign Out',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget referenceSearch(String hint, VoidCallback onFilter) => Row(
    children: [
      Expanded(
        child: TextField(
          key: ValueKey('search-$tab-$showDocuments'),
          onChanged: changeSearch,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search, size: 19),
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 12),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(7),
        child: IconButton(
          tooltip: 'Filter and sort',
          onPressed: onFilter,
          icon: const Icon(Icons.tune, size: 21),
        ),
      ),
    ],
  );
  void orderFilters() => showFilters([
    'All',
    'PLACED',
    'ACCEPTED',
    'PRINTING',
    'READY',
    'COMPLETED',
    'CANCELLED',
    'REJECTED',
  ]);
  void documentFilters() =>
      showFilters(['All', 'PDF', 'Word', 'Spreadsheets', 'Slides', 'Images']);
  void showFilters(List<String> values) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            heading('Filter & sort'),
            gap(10),
            Wrap(
              spacing: 7,
              children: [
                for (final v in values)
                  ChoiceChip(
                    label: Text(v),
                    selected: filter == v,
                    onSelected: (_) {
                      setState(() => filter = v);
                      Navigator.pop(sheet);
                    },
                  ),
              ],
            ),
            gap(12),
            ListTile(
              title: Text(newestFirst ? 'Newest first' : 'Oldest first'),
              leading: const Icon(Icons.sort),
              onTap: () {
                setState(() => newestFirst = !newestFirst);
                Navigator.pop(sheet);
              },
            ),
          ],
        ),
      ),
    ),
  );
  Widget customerNav() {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 230);
    const labels = ['Home', 'Documents', 'Settings', 'Profile'];
    const icons = [
      Icons.home_rounded,
      Icons.folder_open_rounded,
      Icons.settings_outlined,
      Icons.person_outline_rounded,
    ];
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 84,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 68,
              child: Material(
                color: scheme.surface,
                elevation: 6,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    for (final i in [0, 1, -1, 2, 3])
                      if (i == -1)
                        const SizedBox(width: 62)
                      else
                        Expanded(
                          child: Tooltip(
                            message: labels[i],
                            child: Semantics(
                              label: labels[i],
                              selected: tab == i,
                              button: true,
                              child: InkWell(
                                key: ValueKey('customer-nav-$i'),
                                onTap: () => pick(i),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AnimatedContainer(
                                      duration: duration,
                                      curve: Curves.easeOutCubic,
                                      width: 44,
                                      height: 31,
                                      decoration: BoxDecoration(
                                        color: tab == i
                                            ? scheme.primaryContainer
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: AnimatedScale(
                                        duration: duration,
                                        scale: tab == i ? 1.08 : 1,
                                        child: Icon(
                                          icons[i],
                                          size: 22,
                                          color: tab == i
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          labels[i],
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: tab == i
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                            color: tab == i
                                                ? scheme.onSurface
                                                : scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 28,
              child: FloatingActionButton(
                heroTag: 'customer-add',
                tooltip: 'Upload documents',
                elevation: 2,
                backgroundColor: brandAccent,
                foregroundColor: brandInk,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(19),
                ),
                onPressed: order,
                child: const Icon(Icons.add_rounded, size: 30),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> refreshDashboard() async {
    if (!s.hasSession) return;
    await s.refresh();
    if (!mounted) return;
    if (operator) {
      await loadOperator();
    } else if (!customer) {
      await loadOverview();
      if (mounted && (tab == 2 || tab == 3)) await adminList(tab == 2);
    } else {
      try {
        await s.refreshShops();
      } catch (e) {
        if (mounted) notice(context, e.toString());
      }
    }
  }

  Future<void> setAccepting(bool value) async {
    try {
      await s.request('PATCH', '/operator/shop', {'instant': value});
      await loadOperator();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  Future<void> setShopOpen(bool value) async {
    try {
      await s.request('PATCH', '/operator/shop', {'isOpen': value});
      await loadOperator();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  String get shopName => s.operatorShop?['name']?.toString() ?? 'Print shop';
  String get shopAddress => s.operatorShop?['address']?.toString() ?? '';
  bool? get approved =>
      s.operatorShop == null ? null : s.operatorShop?['approved'] == true;
  bool newestFirst = true;
  @override
  void initState() {
    super.initState();
    if (operator && s.hasSession) loadOperator();
    if (!customer && !operator && s.hasSession) loadOverview();
  }

  Map<String, dynamic>? overview;
  Future<void> loadOverview() async {
    try {
      final result =
          (await s.request('GET', '/admin/overview')) as Map<String, dynamic>;
      if (mounted) setState(() => overview = result);
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  Future<void> loadOperator() async {
    try {
      await s.refreshOperatorShop();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  Future<void> downloadDocument(
    Map<String, dynamic> doc, {
    bool original = false,
  }) async {
    try {
      final variant = original ? 'original' : 'pdf';
      final bytes = (await s.request(
        'GET',
        "/documents/${doc['_id']}/$variant",
      )) as Uint8List;
      final name = doc['name'].toString();
      final path = await FilePicker.platform.saveFile(
        fileName: original
            ? name
            : "${name.replaceFirst(RegExp(r'\.[^.]+$'), '')}.pdf",
        bytes: bytes,
      );
      if (path != null && Platform.isWindows)
        await File(path).writeAsBytes(bytes);
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  Future<void> editLabel(
    String title,
    String initial,
    Future<void> Function(String) save,
  ) async {
    var value = initial;
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          maxLength: 80,
          onChanged: (text) => value = text,
          decoration: const InputDecoration(labelText: 'Name'),
          onFieldSubmitted: (_) => Navigator.pop(dialog, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, value.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || result == null || result.isEmpty || result == initial)
      return;
    try {
      await save(result);
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  Future<void> printSavedDocument(Map<String, dynamic> doc) async {
    final done = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text('Preparing pages'),
          content: LinearProgressIndicator(),
        ),
      ),
    );
    LocalDocument? document;
    Object? failure;
    try {
      document = await DocumentService(s)
          .load(doc['_id'] as String, doc['name'] as String);
    } catch (error) {
      failure = error;
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
    await done;
    if (!mounted) return;
    if (document != null) {
      go(context, NewOrder(store: s, initialDocuments: [document]));
    } else {
      notice(context, failure.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> removeDocument(Map<String, dynamic> doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Remove document?'),
        content: const Text(
          'This removes the original and PDF preview. Documents needed by an active order cannot be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await s.removeDocument(doc);
      if (mounted) notice(context, 'Document removed');
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  Future<void> editShop() async {
    await editLabel('Shop name', shopName, (name) async {
      await s.request('PATCH', '/operator/shop', {'name': name});
      await loadOperator();
    });
  }

  Widget documentRow(Map<String, dynamic> doc) => doc['removingAt'] != null
      ? ListTile(
          title: Text(doc['name'].toString()),
          subtitle: const Text('Removal pending'),
          trailing: TextButton(
            onPressed: () => removeDocument(doc),
            child: const Text('Retry'),
          ),
        )
      : ListTile(
          contentPadding: EdgeInsets.zero,
          leading: tileIcon(Icons.description_outlined),
          title: Text(doc['name'].toString()),
          onTap: () => go(context, DocumentPreview(store: s, document: doc)),
          subtitle: Text("${doc['pageCount']} pages"),
          trailing: PopupMenuButton<String>(
            tooltip: 'Document actions',
            onSelected: (value) {
              switch (value) {
                case 'print':
                  printSavedDocument(doc);
                case 'pdf':
                  downloadDocument(doc);
                case 'original':
                  downloadDocument(doc, original: true);
                case 'rename':
                  editLabel(
                    'Rename document',
                    doc['name'].toString(),
                    (name) => s.renameDocument(doc, name),
                  );
                case 'remove':
                  removeDocument(doc);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'print', child: Text('Print again')),
              PopupMenuItem(value: 'pdf', child: Text('Save PDF')),
              PopupMenuItem(value: 'original', child: Text('Save original')),
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'remove', child: Text('Remove')),
            ],
          ),
        );

  Future<void> adminList(bool showShops) async {
    if (adminLoading.contains(showShops)) return;
    setState(() => adminLoading.add(showShops));
    try {
      final path = showShops ? '/admin/shops' : '/admin/customers';
      final records = (await s.request('GET', path) as List)
          .cast<Map<String, dynamic>>();
      if (mounted) setState(() => adminRecords[showShops] = records);
    } catch (error) {
      if (mounted)
        notice(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => adminLoading.remove(showShops));
    }
  }

  Future<void> changeShopApproval(Map<String, dynamic> record) async {
    try {
      await s.request('PATCH', "/admin/shops/${record['id']}", {
        'approved': record['approved'] != true,
      });
      await adminList(true);
    } catch (error) {
      if (mounted)
        notice(context, error.toString().replaceFirst('Exception: ', ''));
    }
  }

  List<Widget> adminDirectory(bool showShops) {
    final records = adminRecords[showShops]?.where(
      (record) => "${record['name']} ${record['email'] ?? ''}"
          .toLowerCase()
          .contains(search.toLowerCase()),
    );
    return [
      Row(
        children: [
          Expanded(child: heading(showShops ? 'Print shops' : 'Customers')),
          IconButton(
            onPressed: () => adminList(showShops),
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      gap(10),
      TextField(
        onChanged: (value) => setState(() => search = value),
        decoration: InputDecoration(
          hintText: showShops ? 'Search print shops' : 'Search customers',
          prefixIcon: const Icon(Icons.search),
        ),
      ),
      gap(14),
      if (adminLoading.contains(showShops)) ...[
        const LinearProgressIndicator(),
        gap(12),
      ] else if (records == null || records.isEmpty)
        panel(
          Text(
            records == null
                ? 'Tap refresh to load records.'
                : 'No matching records.',
          ),
        ),
      for (final record in records ?? <Map<String, dynamic>>[])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: panel(
            ListTile(
              leading: tileIcon(
                showShops ? Icons.storefront : Icons.person_outline,
              ),
              title: Text(record['name'].toString()),
              subtitle: Text(
                showShops
                    ? (record['approved'] == true ? 'Approved' : 'Pending')
                    : record['email'].toString(),
              ),
              trailing: showShops
                  ? TextButton(
                      onPressed: adminLoading.contains(true)
                          ? null
                          : () => changeShopApproval(record),
                      child: Text(
                        record['approved'] == true ? 'Suspend' : 'Approve',
                      ),
                    )
                  : null,
            ),
          ),
        ),
    ];
  }

  void showReadyShelf() {
    pick(2);
    setState(() => filter = 'READY');
  }

  List<Widget> dashboard() =>
      operator ? this.operatorDashboard() : this.adminDashboard();
  Widget fileRow(String name, String meta) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: tileIcon(Icons.description_outlined),
    title: bold(name, size: 13),
    subtitle: sub(meta),
    trailing: OutlinedButton(onPressed: order, child: const Text('Print')),
  );
  Widget shortcuts() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final e in [
        (Icons.picture_as_pdf_outlined, 'Convert to PDF', order),
        (Icons.folder_open, 'My Documents', () => pick(1)),
        (
          Icons.storefront_outlined,
          'Nearby Shops',
          () => screen('Nearby print shops', shopCards()),
        ),
        (Icons.replay, 'Reorder', () => pick(2)),
      ])
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: e.$3,
              child: Column(
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        e.$1,
                        color: Theme.of(context).colorScheme.primary,
                        size: 25,
                      ),
                    ),
                  ),
                  gap(6),
                  Text(
                    e.$2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
  List<Widget> shopCards() => [
    if (s.shops.isEmpty)
      emptyPanel(
        Icons.storefront_outlined,
        'No approved print shops yet',
        'Participating shops will appear here once approved.',
      ),
    for (final shop in s.shops)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: panel(
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => go(context, ShopDetails(shop: shop)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    tileIcon(Icons.storefront_rounded),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          bold(shop['name'].toString()),
                          if ((shop['address']?.toString() ?? '').isNotEmpty)
                            sub(shop['address'].toString()),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
                gap(12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    badge(
                      shop['isOpen'] == true ? '● Open' : '○ Closed',
                      color: shop['isOpen'] == true ? successGreen : orange,
                    ),
                    badge("B&W ₹${(shop['monoPaise'] as num) / 100}/page"),
                    badge(
                      "Colour ₹${(shop['colorPaise'] as num) / 100}/page",
                      color: const Color(0xffA54B21),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
  ];
  Widget orderTile(Map<String, dynamic> o) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      onTap: () => detail(o),
      borderRadius: BorderRadius.circular(16),
      child: panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: bold(o['id'].toString(), size: 13)),
                badge(
                  o['status'].toString(),
                  color: o['status'] == 'PRINTING' ? orange : violet,
                ),
              ],
            ),
            gap(8),
            Row(
              children: [
                tileIcon(Icons.description_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bold(o['file'].toString()),
                      sub(o['shop'].toString()),
                    ],
                  ),
                ),
              ],
            ),
            gap(10),
            Row(
              children: [
                if (o['code'] != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        sub('COLLECTION CODE'),
                        bold(o['code'].toString(), size: 24),
                      ],
                    ),
                  )
                else
                  const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    bold('₹${o['amount']}'),
                    badge(
                      o['paid'] == true ? 'Paid' : 'Unpaid',
                      color: o['paid'] == true
                          ? violet
                          : const Color(0xff9b7419),
                    ),
                  ],
                ),
              ],
            ),
            if (operator && o['status'] == 'PLACED') ...[
              gap(10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => reject(o),
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => s.transition(o, 'ACCEPTED'),
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
  List<Widget> orders({Iterable<Map<String, dynamic>>? items}) {
    final all = (items ?? s.orders).toList();
    return all.isEmpty
        ? [
            panel(
              Column(
                children: [
                  tileIcon(Icons.inbox_outlined),
                  gap(10),
                  bold('No orders yet'),
                  sub('Your print orders will appear here.'),
                  if (customer) ...[gap(10), full('Upload documents', order)],
                ],
              ),
            ),
          ]
        : all.map(orderTile).toList();
  }

  Widget filters(List<String> names) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: names
          .map(
            (n) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(n),
                selected: filter == n,
                onSelected: (_) => setState(() => filter = n),
              ),
            ),
          )
          .toList(),
    ),
  );
  Widget stat(String label, String value, String hint) => Expanded(
    child: panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 4,
            decoration: BoxDecoration(
              color: violet,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          gap(10),
          sub(label),
          gap(6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: bold(value, size: 27),
          ),
          gap(4),
          sub(hint),
        ],
      ),
    ),
  );
  int statusCount(String v) => s.orders.where((o) => o['status'] == v).length;
  num get received => s.orders
      .where((o) => o['paid'] == true)
      .fold<num>(0, (a, o) => a + (o['amount'] as num));
  num get outstanding => s.orders
      .where(
        (o) =>
            o['paid'] != true &&
            !['REJECTED', 'CANCELLED'].contains(o['status']),
      )
      .fold<num>(0, (a, o) => a + (o['amount'] as num));
  Future<void> confirmDeletion() async {
    var password = '';
    var confirmed = '';
    String? failure;
    var busy = false;
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => StatefulBuilder(
        builder: (context, setDialogState) => PopScope(
          canPop: !busy,
          child: AlertDialog(
            scrollable: true,
            title: const Text('Delete account'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  operator
                      ? 'Your login and public shop profile will be removed. Resolve all shop orders first. Historical accounting records are retained.'
                      : 'Your login and uploaded documents will be permanently deleted. Anonymous order and payment records are retained. Finish active orders before deleting.',
                ),
                gap(12),
                TextField(
                  obscureText: true,
                  enabled: !busy,
                  onChanged: (value) => password = value,
                  decoration: const InputDecoration(
                    labelText: 'Current password',
                  ),
                ),
                gap(12),
                TextField(
                  enabled: !busy,
                  onChanged: (value) => setDialogState(() => confirmed = value),
                  decoration: const InputDecoration(
                    labelText: 'Type DELETE to confirm',
                  ),
                ),
                if (failure != null) ...[
                  gap(12),
                  Text(
                    failure!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialog),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy || confirmed != 'DELETE'
                    ? null
                    : () async {
                        setDialogState(() {
                          busy = true;
                          failure = null;
                        });
                        try {
                          await s.deleteAccount(password);
                          if (dialog.mounted) Navigator.pop(dialog, true);
                        } catch (error) {
                          if (dialog.mounted)
                            setDialogState(() {
                              busy = false;
                              failure = error.toString().replaceFirst(
                                'Exception: ',
                                '',
                              );
                            });
                        }
                      },
                child: Text(busy ? 'Deleting…' : 'Delete account'),
              ),
            ],
          ),
        ),
      ),
    );
    if (deleted == true && mounted) returnToLogin();
  }

  List<Widget> profile() => [
    profileIdentity(
      context,
      name: operator ? shopName : s.name,
      email: s.email,
      role: s.role,
      onEdit: () => go(context, PersonalDetails(store: s)),
    ),
    gap(),
    panel(
      ListTile(
        leading: const Icon(Icons.person_outline),
        title: const Text('Personal details'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => go(context, PersonalDetails(store: s)),
      ),
    ),
    gap(10),
    panel(
      Column(
        children: [
          ListTile(
            title: const Text('Settings'),
            onTap: () =>
                go(context, AccountSettings(store: s, toggle: widget.toggle)),
            trailing: const Icon(Icons.chevron_right),
          ),
          if (operator) ...[
            ListTile(
              title: const Text('Shop name'),
              subtitle: Text(shopName),
              onTap: editShop,
              trailing: const Icon(Icons.edit_outlined),
            ),
            ListTile(
              title: const Text('Shop address'),
              subtitle: Text(
                shopAddress.isEmpty ? 'Not configured' : shopAddress,
              ),
              onTap: () => editLabel('Shop address', shopAddress, (
                value,
              ) async {
                await s.request('PATCH', '/operator/shop', {'address': value});
                await loadOperator();
              }),
              trailing: const Icon(Icons.edit_outlined),
            ),
            ListTile(
              title: const Text('Prices and services'),
              onTap: editPrices,
              trailing: const Icon(Icons.chevron_right),
            ),
            ListTile(
              title: const Text('Collection slots'),
              onTap: () => go(context, CollectionSlotsScreen(store: s)),
              trailing: const Icon(Icons.chevron_right),
            ),
          ],
          if (!customer && !operator) ...[
            ListTile(
              title: const Text('Reports and analytics'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => go(context, AdminReports(store: s)),
            ),
            ListTile(
              title: const Text('Collection schedule'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => screen(
                'Scheduled collections',
                orders(items: s.orders.where((o) => o['pickup'] != 'Instant')),
              ),
            ),
          ],
          ListTile(
            title: const Text('Help & FAQ'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => go(context, const HelpCenter()),
          ),
        ],
      ),
    ),
    gap(),
    if (customer && Platform.isAndroid)
      panel(
        SwitchListTile(
          title: const Text('Push notifications'),
          subtitle: const Text('Important updates for your print orders'),
          value: s.pushEnabled,
          onChanged: (enabled) async {
            try {
              await s.configurePush(enabled);
            } catch (error) {
              if (mounted)
                notice(
                  context,
                  error.toString().replaceFirst('Exception: ', ''),
                );
            }
          },
        ),
      ),
    if (customer || (operator && s.selfRegistered))
      OutlinedButton(
        onPressed: confirmDeletion,
        child: const Text('Delete account'),
      ),
    OutlinedButton(
      onPressed: () async {
        try {
          await s.logout();
        } catch (error) {
          if (mounted)
            notice(
              context,
              'Signed out on this device. Server could not be reached.',
            );
        }
        returnToLogin();
      },
      child: const Text('Log out'),
    ),
  ];
  Future<void> editPrices() async {
    try {
      final shop =
          (await s.request('GET', '/operator/shop')) as Map<String, dynamic>;
      if (!mounted) return;
      var mono = shop['monoPaise'].toString();
      var color = shop['colorPaise'].toString();
      final paper = <String, String>{
        for (final size in ['A4', 'A3', 'A5', 'Letter', 'Legal'])
          size: ((shop['paperRates'] as Map?)?[size] ?? '').toString(),
      };
      final finishing = <String, String>{
        for (final service in [
          'Staple',
          'Comb binding',
          'Spiral binding',
          'Lamination',
        ])
          service: ((shop['finishingRates'] as Map?)?[service] ?? '')
              .toString(),
      };
      Map<String, Object?> optionalRates(Map<String, String> fields) => {
        for (final field in fields.entries)
          if (field.value.trim().isNotEmpty)
            field.key: int.tryParse(field.value.trim()),
      };
      final selection = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const Text('Print prices and services'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: mono,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Black & white'),
                onChanged: (value) => mono = value,
              ),
              TextFormField(
                initialValue: color,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Colour'),
                onChanged: (value) => color = value,
              ),
              gap(10),
              sub(
                'Optional prices in paise. Leave an unsupported size or service blank.',
              ),
              for (final field in paper.entries)
                TextFormField(
                  initialValue: field.value,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: '${field.key} extra per sheet',
                  ),
                  onChanged: (value) => paper[field.key] = value,
                ),
              for (final field in finishing.entries)
                TextFormField(
                  initialValue: field.value,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText:
                        '${field.key} per ${field.key == 'Lamination' ? 'sheet' : 'copy'}',
                  ),
                  onChanged: (value) => finishing[field.key] = value,
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, {
                'monoPaise': int.tryParse(mono),
                'colorPaise': int.tryParse(color),
                'paperRates': optionalRates(paper),
                'finishingRates': optionalRates(finishing),
              }),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (selection == null) return;
      await s.request('PATCH', '/operator/shop', selection);
      if (mounted) notice(context, 'Prices saved.');
    } catch (error) {
      if (mounted) notice(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext c) => AnimatedBuilder(
    animation: s,
    builder: (c, _) {
      if (s.deletionPending) {
        return Scaffold(
          appBar: AppBar(title: const Text('Account deletion')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Text(
                  'An earlier deletion was interrupted. Confirm your password to finish it.',
                ),
                gap(16),
                full('Resume deletion', confirmDeletion),
              ],
            ),
          ),
        );
      }
      final labels = customer
          ? ['Home', 'Documents', 'Settings', 'Profile']
          : operator
          ? ['Today', 'Orders', 'Queue', 'Calendar', 'Shop']
          : ['Overview', 'Orders', 'Shops', 'Users', 'More'];
      final icons = customer
          ? [
              Icons.home_outlined,
              Icons.folder_outlined,
              Icons.receipt_long_outlined,
              Icons.person_outline,
            ]
          : operator
          ? [
              Icons.home_outlined,
              Icons.inbox_outlined,
              Icons.print_outlined,
              Icons.calendar_month_outlined,
              Icons.storefront_outlined,
            ]
          : [
              Icons.dashboard_outlined,
              Icons.receipt_long_outlined,
              Icons.storefront_outlined,
              Icons.groups_outlined,
              Icons.menu,
            ];
      List<Widget> content;
      if (tab == 0) {
        content = customer ? this.customerHome() : dashboard();
      } else if (tab == labels.length - 1) {
        content = customer ? customerProfile() : profile();
      } else if (customer && tab == 1) {
        content = customerLibrary();
      } else if (customer && tab == 2) {
        content = customerSettings();
      } else if (operator && tab == 3) {
        content = [
          heading('Scheduled collection'),
          gap(),
          full(
            'Manage collection slots',
            () => go(context, CollectionSlotsScreen(store: s)),
          ),
          gap(),
          ...orders(items: s.orders.where((o) => o['pickup'] != 'Instant')),
        ];
      } else if (!customer && !operator && (tab == 2 || tab == 3)) {
        content = adminDirectory(tab == 2);
      } else {
        content = [
          heading(operator && tab == 2 ? 'Print queue' : 'Orders'),
          gap(),
          TextField(
            key: const ValueKey('order-search'),
            onChanged: (value) => setState(() => search = value),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search order, file or shop',
            ),
          ),
          gap(8),
          filters([
            'All',
            'PLACED',
            'ACCEPTED',
            'PRINTING',
            'READY',
            'COMPLETED',
            'CANCELLED',
            'REJECTED',
          ]),
          gap(),
          ...orders(
            items: s.orders.where(
              (o) =>
                  (filter == 'All' || o['status'] == filter) &&
                  "${o['id']} ${o['file']} ${o['shop']}".toLowerCase().contains(
                    search.toLowerCase(),
                  ) &&
                  (!operator ||
                      tab != 2 ||
                      ['ACCEPTED', 'PRINTING', 'READY'].contains(o['status'])),
            ),
          ),
        ];
      }
      return Scaffold(
        key: homeScaffold,
        endDrawer: customer ? customerDrawer() : null,
        appBar: customer
            ? ReferenceHeader(
                onProfile: customerMenu,
                muted: tab == 2 || tab == 3,
              )
            : null,
        body: SafeArea(
          top: !customer,
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(c)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: RefreshIndicator(
              key: ValueKey(tab),
              onRefresh: refreshDashboard,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  customer ? (tab >= 2 ? 18 : 22) : 16,
                  12,
                  customer ? (tab >= 2 ? 18 : 22) : 16,
                  24,
                ),
                children: [
                  if (s.error != null) panel(Text(s.error!)),
                  ...content,
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: customer
            ? customerNav()
            : DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(c).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                child: NavigationBar(
                  animationDuration: MediaQuery.disableAnimationsOf(c)
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  labelBehavior:
                      (MediaQuery.sizeOf(c).width < 380 ||
                          MediaQuery.textScalerOf(c).scale(1) > 1.15)
                      ? NavigationDestinationLabelBehavior.onlyShowSelected
                      : NavigationDestinationLabelBehavior.alwaysShow,
                  selectedIndex: tab,
                  onDestinationSelected: pick,
                  destinations: List.generate(
                    labels.length,
                    (i) => NavigationDestination(
                      icon: Icon(icons[i]),
                      selectedIcon: Icon(
                        icons[i],
                        color: Theme.of(c).colorScheme.onPrimaryContainer,
                        size: 25,
                      ),
                      label: labels[i],
                    ),
                  ),
                ),
              ),
      );
    },
  );
}
