import 'dart:typed_data';
import 'dart:async';
import 'dart:math';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';
import '../../models/print_selection.dart';
import '../../services/document_service.dart';
import '../orders/placed_screen.dart';
import '../orders/order_detail_screen.dart';
import 'print_settings_screen.dart';
import '../shops/shop_details.dart';
import '../profile/account_screens.dart';

class NewOrder extends StatefulWidget {
  const NewOrder({
    super.key,
    required this.store,
    this.initialDocuments = const [],
  });
  final Store store;
  final List<LocalDocument> initialDocuments;
  @override
  State<NewOrder> createState() => _NewOrderState();
}

class _NewOrderState extends State<NewOrder> {
  late final documents = [...widget.initialDocuments];
  late final service = DocumentService(widget.store);
  final requestId = createRequestId();
  Map<String, dynamic>? quote;
  bool onlineAvailable = false;
  String paymentUnavailableReason = 'Razorpay test checkout is not configured.';
  bool isOpen(Map<String, dynamic>? entry) =>
      entry != null &&
      (entry['isOpen'] == true ||
          (entry['isOpen'] == null && entry['instant'] == true));
  bool instantAvailable(Map<String, dynamic>? entry) =>
      entry?['instant'] == true && isOpen(entry);
  bool online = false;
  int step = 0;
  bool busy = false;
  Completer<void>? uploadAbort;
  bool stopBatch = false;
  double? uploadProgress;
  String? uploadLabel;
  final failedUploads = <(PlatformFile, bool, String)>[];
  void cancelUpload() {
    stopBatch = true;
    final abort = uploadAbort;
    if (abort != null && !abort.isCompleted) abort.complete();
    if (mounted) setState(() => uploadLabel = 'Stopping upload…');
  }

  Timer? shopPoll;
  @override
  void initState() {
    super.initState();
    if (widget.store.hasSession) {
      shopPoll = Timer.periodic(const Duration(seconds: 15), (_) async {
        if (step != 2 && step != 3) return;
        try {
          await widget.store.refreshShops();
          if (mounted)
            setState(() {
              if (pickup == 'Instant' && !instantAvailable(selectedShop))
                pickup = 'Scheduled';
            });
        } catch (_) {}
      });
    }
  }

  @override
  void dispose() {
    shopPoll?.cancel();
    final abort = uploadAbort;
    if (abort != null && !abort.isCompleted) abort.complete();
    super.dispose();
  }

  Future<void> prepareFile(PlatformFile file, bool retain, String id) async {
    if (file.bytes == null || file.size > 20 * 1024 * 1024)
      throw Exception('Choose a readable file under 20 MB.');
    final abort = Completer<void>();
    uploadAbort = abort;
    if (mounted)
      setState(() {
        uploadProgress = 0;
        uploadLabel = 'Uploading ${file.name}';
      });
    try {
      final record = await widget.store.upload(
        file.name,
        file.bytes!,
        retain,
        uploadId: id,
        abortTrigger: abort.future,
        onProgress: (value) {
          if (mounted && !stopBatch)
            setState(() {
              uploadProgress = value;
              if (value >= 1) uploadLabel = 'Processing ${file.name}';
            });
        },
      );
      if (!mounted || stopBatch) return;
      final document = await service.load(
        record['id'] as String,
        record['name'] as String,
        retain: retain,
      );
      if (!mounted || stopBatch) return;
      if (thumbnails.length + document.thumbnails.length > 100)
        throw Exception('Limit: 100 pages per order.');
      setState(() {
        documents.add(document);
        selection = null;
        failedUploads.removeWhere((entry) => entry.$3 == id);
      });
    } finally {
      uploadAbort = null;
    }
  }

  Future<void> retryUpload((PlatformFile, bool, String) item) async {
    if (busy || documents.length >= 8) return;
    setState(() {
      busy = true;
      stopBatch = false;
    });
    try {
      await prepareFile(item.$1, item.$2, item.$3);
    } catch (e) {
      if (mounted && !stopBatch) notice(context, e.toString());
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          uploadProgress = null;
          uploadLabel = null;
        });
    }
  }

  PrintSelection? selection;
  String? shopId;
  String shopSearch = '';
  bool instantOnly = false;
  bool lowestPrice = false;
  List<Map<String, dynamic>> get visibleShops {
    final list = eligibleShops
        .where(
          (shop) =>
              (!instantOnly || instantAvailable(shop)) &&
              "${shop['name']} ${shop['address'] ?? ''}".toLowerCase().contains(
                shopSearch.toLowerCase(),
              ),
        )
        .toList();
    if (lowestPrice)
      list.sort(
        (a, b) => (a['monoPaise'] as num).compareTo(b['monoPaise'] as num),
      );
    return list;
  }

  void selectShop(Map<String, dynamic> entry) => setState(() {
    if (shopId != entry['id']) slot = null;
    shopId = entry['id'] as String;
    pickup = instantAvailable(entry) ? 'Instant' : 'Scheduled';
  });
  List<Map<String, dynamic>> get eligibleShops {
    final config = selection;
    if (config == null) return [];
    return widget.store.shops.where((shop) {
      final paper = shop['paperRates'] as Map?;
      final finish = shop['finishingRates'] as Map?;
      return (config.paper == 'A4' ||
              paper?.containsKey(config.paper) == true) &&
          (config.finishing == 'None' ||
              finish?.containsKey(config.finishing) == true);
    }).toList();
  }

  Map<String, dynamic>? get selectedShop =>
      eligibleShops.where((entry) => entry['id'] == shopId).firstOrNull;
  String get shop => selectedShop?['name'] as String? ?? 'Choose a print shop';
  String pickup = 'Instant';
  DateTime? slot;
  List<Uint8List> get thumbnails =>
      documents.expand((d) => d.thumbnails).toList();
  String get total =>
      (((quote?['totalPaise'] as num?) ?? 0) / 100).toStringAsFixed(2);
  static String createRequestId() {
    final random = Random.secure();
    final pieces = List.generate(16, (_) => random.nextInt(256));
    pieces[6] = (pieces[6] & 15) | 64;
    pieces[8] = (pieces[8] & 63) | 128;
    final value = pieces
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
  }

  Map<String, dynamic> get configuration {
    final config = selection!;
    return {
      'documentIds': documents.map((document) => document.id).toList(),
      'shopId': shopId,
      'slot': pickup == 'Instant' ? null : slot?.toUtc().toIso8601String(),
      'pages': config.pages,
      'colorPages': config.colourPages,
      'copies': config.copies,
      'paper': config.paper,
      'sides': config.sides,
      if (config.sides == 'Double-sided') 'binding': config.binding,
      'orientation': config.orientation,
      'scaling': config.scaling,
      'finishing': config.finishing,
      'perSheet': config.perSheet,
      'collated': config.collated,
    };
  }

  String get slotLabel {
    final time = slot;
    if (time == null) return 'Choose date and time';
    final india = time.toUtc().add(const Duration(hours: 5, minutes: 30));
    final date = MaterialLocalizations.of(context).formatShortDate(india);
    return '$date · ${slotTime(time, context)} IST';
  }

  Future<void> choose({bool imagesOnly = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      stopBatch = false;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: imagesOnly
            ? ['jpg', 'jpeg', 'png', 'bmp', 'gif', 'tif', 'tiff', 'webp']
            : DocumentService.extensions,
        allowMultiple: true,
        withData: true,
      );
      if (result == null || !mounted) return;
      for (final file in result.files.take(
        (8 - documents.length - failedUploads.length).clamp(0, 8).toInt(),
      )) {
        if (!mounted || stopBatch) return;
        bool retain = false;
        if (file.extension?.toLowerCase() != 'pdf') {
          final choice = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            builder: (sheet) => SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading('This is a ${file.extension?.toUpperCase()} file'),
                    gap(8),
                    const Text(
                      'Convert to PDF to lock the layout, or keep the original and create a print preview.',
                    ),
                    gap(),
                    full('Convert to PDF', () => Navigator.pop(sheet, false)),
                    gap(8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheet, true),
                        child: const Text('Continue with original'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          if (choice == null || !mounted) continue;
          retain = choice;
        }
        final attempt = (file, retain, createRequestId());
        try {
          await prepareFile(file, retain, attempt.$3);
          if (stopBatch && mounted) setState(() => failedUploads.add(attempt));
        } catch (error) {
          if (mounted) {
            setState(() => failedUploads.add(attempt));
            if (!stopBatch) notice(context, '${file.name}: $error');
          }
        }
      }
    } catch (error) {
      if (mounted) notice(context, 'File picker failed: $error');
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          uploadProgress = null;
          uploadLabel = null;
        });
    }
  }

  Future<void> chooseSlot() async {
    final nowIndia = DateTime.now().toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    final today = DateTime(nowIndia.year, nowIndia.month, nowIndia.day);
    final date = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return;
    final day =
        "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
    setState(() => busy = true);
    try {
      final response = await widget.store.request(
        'GET',
        '/shops/$shopId/slots?date=$day',
      ) as Map;
      if (!mounted) return;
      final times = (response['slots'] as List).cast<Map>();
      final chosen = await showModalBottomSheet<DateTime>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheet) => FractionallySizedBox(
          heightFactor: .82,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              heading('Available collection slots'),
              sub('$day · India time'),
              gap(12),
              if (times.isEmpty)
                panel(const Text('No collection slots remain for this date.')),
              for (final entry in times)
                ListTile(
                  enabled: (entry['remaining'] as int) > 0,
                  leading: tileIcon(Icons.schedule),
                  title: Text(
                    slotTime(
                      DateTime.parse(entry['startsAt'] as String),
                      sheet,
                    ),
                  ),
                  subtitle: Text(
                    entry['paused'] == true
                        ? 'Paused by shop'
                        : entry['remaining'] == 0
                        ? 'Fully booked'
                        : "${entry['remaining']} places left",
                  ),
                  onTap: entry['remaining'] == 0
                      ? null
                      : () => Navigator.pop(
                          sheet,
                          DateTime.parse(entry['startsAt'] as String),
                        ),
                ),
            ],
          ),
        ),
      );
      if (chosen != null && mounted) setState(() => slot = chosen);
    } catch (error) {
      if (mounted)
        notice(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String slotTime(DateTime time, BuildContext context) =>
      TimeOfDay.fromDateTime(
        time.toUtc().add(const Duration(hours: 5, minutes: 30)),
      ).format(context);

  bool get canContinue =>
      !busy &&
      (switch (step) {
        0 => documents.isNotEmpty,
        1 => (selection?.count ?? 0) > 0,
        2 => selectedShop != null,
        3 =>
          pickup == 'Instant' ? instantAvailable(selectedShop) : slot != null,
        _ => quote != null,
      });

  bool get supportsOnlineCheckout => Platform.isAndroid || Platform.isWindows;
  Future<(bool, String)> paymentAvailability() async {
    if (!supportsOnlineCheckout)
      return (false, 'Online checkout is available on Android and Windows.');
    try {
      final payment = await widget.store.request(
        'GET',
        '/checkout/options',
      ) as Map<String, dynamic>;
      if (pickup == 'Scheduled' && payment['scheduledOnline'] != true)
        return (false, 'Online payment for scheduled collection is unavailable. Pay at the shop.');
      return payment['online'] == true
          ? (true, '')
          : (
              false,
              'Test gateway not configured. Add your Razorpay test keys to backend/.env and restart the backend.',
            );
    } catch (_) {
      return (
        false,
        'Could not check the payment gateway. Retry or pay at the shop.',
      );
    }
  }

  Future<void> refreshPaymentOptions() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final state = await paymentAvailability();
      if (mounted)
        setState(() {
          onlineAvailable = state.$1;
          paymentUnavailableReason = state.$2;
          if (!onlineAvailable) online = false;
        });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> next() async {
    if (!canContinue) return;
    if (step < 3) {
      setState(() {
        if (step == 0) selection ??= PrintSelection(thumbnails.length);
        step++;
      });
      return;
    }
    if (step == 4) {
      setState(() => step = 5);
      return;
    }
    setState(() => busy = true);
    try {
      if (step == 3) {
        final result = await widget.store.request(
          'POST',
          '/quotes',
          configuration,
        );
        final availability = await paymentAvailability();
        if (mounted) {
          setState(() {
            quote = result as Map<String, dynamic>;
            onlineAvailable = availability.$1;
            paymentUnavailableReason = availability.$2;
            online = onlineAvailable && online;
            step++;
          });
        }
      } else {
        final order = await widget.store.place({
          ...configuration,
          'expectedPaise': quote!['totalPaise'],
          'method': online ? 'ONLINE' : 'OFFLINE',
          'requestId': requestId,
        });
        if (mounted)
          Navigator.pushReplacement(
            context,
            slide(
              order['status'] == 'PENDING_PAYMENT' ||
                      order['status'] == 'CANCELLED'
                  ? OrderDetail(
                      store: widget.store,
                      order: order,
                      launchCheckout: order['status'] == 'PENDING_PAYMENT',
                    )
                  : PlacedScreen(store: widget.store, order: order),
            ),
          );
      }
    } catch (error) {
      if (mounted)
        notice(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void previewDocument(LocalDocument document) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(document.name),
      content: SizedBox(
        width: 320,
        height: 430,
        child: ListView(
          children: [
            for (final page in document.thumbnails)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Image.memory(page, fit: BoxFit.contain),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Close'),
        ),
      ],
    ),
  );
  void editDocument() {
    if (documents.isEmpty || busy) return;
    setState(() {
      selection ??= PrintSelection(thumbnails.length);
      step = 1;
    });
  }

  Widget uploadHeading() => Column(
    children: [
      Icon(
        Icons.ios_share_rounded,
        size: documents.isEmpty ? 100 : 88,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      gap(15),
      Text(
        'Select or add the files you want to print from your system. Make sure they are in the correct format.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
          height: 1.35,
        ),
      ),
      gap(13),
      const Text(
        'Maximum file size limit is 20 MB.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Colors.grey),
      ),
    ],
  );
  List<Widget> upload() => [
    gap(
      documents.isEmpty && failedUploads.isEmpty && !busy
          ? (MediaQuery.sizeOf(context).height * .17)
                .clamp(24.0, 135.0)
                .toDouble()
          : 12,
    ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: uploadHeading(),
    ),
    if (busy) ...[
      gap(20),
      if (uploadProgress == null || uploadProgress == 1)
        const LinearProgressIndicator()
      else
        StatusProgress(value: uploadProgress!, color: successGreen),
      gap(8),
      Text(
        uploadLabel ?? 'Preparing page previews…',
        textAlign: TextAlign.center,
      ),
      if (uploadLabel != null)
        TextButton(
          onPressed: stopBatch ? null : cancelUpload,
          child: const Text('Cancel upload'),
        ),
    ],
    if (documents.isEmpty && failedUploads.isEmpty) ...[
      gap(58),
      full('Browse file', busy ? null : () => choose()),
      gap(10),
    ],
    if (documents.isNotEmpty || failedUploads.isNotEmpty) gap(24),
    for (final document in documents) ...[
      Row(
        children: [
          Icon(
            fileIcon(document.name),
            color: fileColors(document.name).first,
            size: 27,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  document.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${document.thumbnails.length} pages · uploaded',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Preview ${document.name}',
            onPressed: () => previewDocument(document),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.visibility_outlined, size: 19),
          ),
          IconButton(
            tooltip: 'Edit print settings',
            onPressed: busy ? null : editDocument,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit, size: 18),
          ),
          IconButton(
            tooltip: 'Remove ${document.name}',
            onPressed: busy
                ? null
                : () => setState(() {
                    documents.remove(document);
                    selection = null;
                  }),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, color: Colors.red, size: 21),
          ),
        ],
      ),
      const LinearProgressIndicator(
        value: 1,
        minHeight: 1.3,
        color: successGreen,
      ),
      gap(15),
    ],
    for (final item in failedUploads) ...[
      Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.$1.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Text(
                  'Upload failed',
                  style: TextStyle(fontSize: 10, color: Colors.red),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Retry upload',
            onPressed: busy ? null : () => retryUpload(item),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Dismiss',
            onPressed: busy
                ? null
                : () => setState(() => failedUploads.remove(item)),
            icon: const Icon(Icons.close, color: Colors.red),
          ),
        ],
      ),
      const LinearProgressIndicator(
        value: 1,
        minHeight: 1.3,
        color: Colors.red,
      ),
      gap(14),
    ],
  ];
  List<Widget> shops() => [
    TextField(
      onChanged: (value) => setState(() => shopSearch = value),
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.search),
        hintText: 'Search shop or area',
      ),
    ),
    gap(10),
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        FilterChip(
          label: const Text('Instant'),
          selected: instantOnly,
          onSelected: (value) => setState(() => instantOnly = value),
        ),
        FilterChip(
          label: const Text('Lowest B&W rate'),
          selected: lowestPrice,
          onSelected: (value) => setState(() => lowestPrice = value),
        ),
        ActionChip(
          label: const Text('Refresh'),
          onPressed: () async {
            try {
              await widget.store.refreshShops();
              if (mounted) setState(() {});
            } catch (e) {
              if (mounted) notice(context, e.toString());
            }
          },
        ),
      ],
    ),
    gap(10),
    if (eligibleShops.isNotEmpty && visibleShops.isEmpty)
      panel(const Text('No shops match these filters.')),
    if (eligibleShops.isEmpty)
      panel(
        const Text(
          'No approved shop supports this paper and finishing. Go back to adjust your print settings.',
        ),
      ),
    for (final entry in visibleShops)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: entry['id'] as String,
                title: Text(entry['name'] as String),
                subtitle: Text(
                  "${entry['address'] ?? 'Participating print shop'}\nB&W ₹${(entry['monoPaise'] as num) / 100} · Colour ₹${(entry['colorPaise'] as num) / 100} per page",
                ),
              ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  badge(
                    isOpen(entry) ? '● Open' : '○ Closed',
                    color: isOpen(entry) ? successGreen : orange,
                  ),
                  badge(instantAvailable(entry) ? 'Instant' : 'Scheduled'),
                  TextButton(
                    onPressed: () => go(
                      context,
                      ShopDetails(
                        shop: entry,
                        onSelect: () => selectShop(entry),
                      ),
                    ),
                    child: const Text('View details'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
  ];

  List<Widget> collection() => [
    heading('When will you collect?'),
    gap(),
    panel(
      Column(
        children: [
          if (instantAvailable(selectedShop))
            RadioListTile<String>(
              title: const Text('Instant printing'),
              value: 'Instant',
            ),
          RadioListTile<String>(
            title: const Text('Schedule collection'),
            subtitle: const Text('Available shop slots · India time'),
            value: 'Scheduled',
          ),
          if (pickup == 'Scheduled')
            OutlinedButton.icon(
              onPressed: busy ? null : chooseSlot,
              icon: const Icon(Icons.calendar_month),
              label: Text(slotLabel),
            ),
        ],
      ),
    ),
  ];

  Widget summaryDocument({bool payment = false}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 84,
        height: 116,
        child: Image.memory(
          thumbnails[selection!.pages.first - 1],
          fit: BoxFit.contain,
        ),
      ),
      const SizedBox(width: 17),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bold(payment ? 'Order Summary' : documents.first.name, size: 14),
            gap(7),
            if (payment) ...[
              sub(documents.first.name),
              gap(7),
              sub(
                'Qty. - ${selection!.copies}\n${selection!.sides}\n${selection!.colourCount == 0 ? 'B&W' : 'Colour: ${selection!.colourCount} pages'}',
              ),
            ] else ...[
              sub(shop),
              gap(5),
              sub(
                '${selection!.count} selected pages · ${documents.length} file(s)',
              ),
            ],
            Wrap(
              spacing: 12,
              children: [
                link('Edit', editDocument),
                link('View', () => previewDocument(documents.first)),
              ],
            ),
          ],
        ),
      ),
    ],
  );
  Widget link(String label, VoidCallback onTap) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: referenceBlue,
      padding: EdgeInsets.zero,
      minimumSize: const Size(32, 38),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        decoration: TextDecoration.underline,
      ),
    ),
  );
  List<Widget> review() => [
    referenceTitle('Order Details'),
    gap(20),
    ReceiptPaper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          summaryDocument(),
          gap(12),
          const Divider(),
          gap(8),
          receiptLine('Quantity', '${selection!.copies}'),
          receiptLine('Side', selection!.sides),
          receiptLine(
            'Mode',
            selection!.colourCount == 0
                ? 'B&W'
                : '${selection!.colourCount} colour pages',
          ),
          receiptLine(
            'File Type',
            documents.length == 1
                ? documents.first.name.split('.').last.toUpperCase()
                : 'Multiple',
          ),
          receiptLine('Sender Name', widget.store.name),
          receiptLine('Collection', pickup == 'Instant' ? pickup : slotLabel),
          receiptLine(
            'Paper',
            '${selection!.paper} · ${selection!.orientation}',
          ),
          receiptLine(
            'Layout',
            '${selection!.perSheet} per side · ${selection!.scaling}',
          ),
          receiptLine('Finishing', selection!.finishing),
          receiptLine(
            'B&W / Colour',
            '${quote?['monoImpressions']} / ${quote?['colorImpressions']} impressions',
          ),
          receiptLine('Estimated sheets', '${quote?['sheets']}'),
          const Divider(),
          if (quote?['paperExtraPaise'] != null)
            receiptLine(
              'Paper surcharge',
              '₹${((quote!['paperExtraPaise'] as num) / 100).toStringAsFixed(2)}',
            ),
          if (quote?['finishingExtraPaise'] != null)
            receiptLine(
              'Finishing surcharge',
              '₹${((quote!['finishingExtraPaise'] as num) / 100).toStringAsFixed(2)}',
            ),
          receiptLine('Subtotal', '₹$total'),
          const Divider(),
          receiptLine('Total', '₹$total', strong: true),
        ],
      ),
    ),
  ];
  List<Widget> payment() => [
    referenceTitle('Payment Methods'),
    gap(28),
    ReceiptPaper(
      ticket: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          summaryDocument(payment: true),
          gap(14),
          Row(
            children: [
              Expanded(child: bold('Total amount', size: 14)),
              bold('₹$total', size: 14),
            ],
          ),
        ],
      ),
    ),
    gap(24),
    RadioListTile<bool>(
      value: true,
      enabled: onlineAvailable && !busy,
      contentPadding: EdgeInsets.zero,
      secondary: const Icon(Icons.credit_card_outlined),
      title: const Text('Online payment · Razorpay'),
      subtitle: Text(
        onlineAvailable
            ? (pickup == 'Scheduled'
                ? 'TEST MODE · Slot held for up to 10 minutes. Complete payment before the reservation expires.'
                : 'TEST MODE · UPI, cards or net banking as available in Razorpay checkout.')
            : paymentUnavailableReason,
        style: const TextStyle(fontSize: 11),
      ),
    ),
    if (!onlineAvailable && supportsOnlineCheckout)
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: busy ? null : refreshPaymentOptions,
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('Refresh payment options'),
        ),
      ),
    const RadioListTile<bool>(
      value: false,
      contentPadding: EdgeInsets.zero,
      title: Text('Cash / pay at shop'),
      subtitle: Text(
        'Pay when you collect your order.',
        style: TextStyle(fontSize: 11),
      ),
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final buttons = [
      'Continue',
      'Choose print shop',
      'Continue to collection',
      'Review order',
      'Continue',
      online ? 'Pay & Print' : 'Print',
    ];
    final content = switch (step) {
      0 => upload(),
      1 => <Widget>[
        PrintSettings(
          selection: selection!,
          thumbnails: thumbnails,
          names: documents.map((d) => d.name).join(', '),
          onChanged: () => setState(() {}),
        ),
      ],
      2 => [heading('Choose a print shop'), gap(20), ...shops()],
      3 => collection(),
      4 => review(),
      _ => payment(),
    };
    final pageList = ListView(
      key: ValueKey(step),
      padding: EdgeInsets.fromLTRB(22, step >= 4 ? 43 : 28, 22, 18),
      children: content,
    );
    final Widget groupedContent = switch (step) {
      2 => RadioGroup<String>(
        groupValue: shopId,
        onChanged: (value) {
          if (value == null) return;
          final entry = eligibleShops
              .where((item) => item['id'] == value)
              .firstOrNull;
          if (entry != null) selectShop(entry);
        },
        child: pageList,
      ),
      3 => RadioGroup<String>(
        groupValue: pickup,
        onChanged: (value) {
          if (value != null) setState(() => pickup = value);
        },
        child: pageList,
      ),
      5 => RadioGroup<bool>(
        groupValue: online,
        onChanged: (value) {
          if (value != null && (!value || onlineAvailable))
            setState(() => online = value);
        },
        child: pageList,
      ),
      _ => pageList,
    };
    return Scaffold(
      appBar: ReferenceHeader(
        onProfile: () {
          if (!busy) go(context, PersonalDetails(store: widget.store));
        },
        onBack: () {
          if (busy) return;
          if (step > 0) {
            setState(() => step--);
          } else {
            Navigator.pop(context);
          }
        },
      ),
      body: Column(
        children: [
          Expanded(
            child: TweenAnimationBuilder<double>(
              key: ValueKey('checkout-step-$step'),
              tween: Tween<double>(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (context, progress, child) => Transform.translate(
                offset: Offset(10 * (1 - progress), 0),
                child: child,
              ),
              child: groupedContent,
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (step == 0 &&
                      (documents.isNotEmpty || failedUploads.isNotEmpty)) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: busy ? null : () => choose(),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xffDDDDDD),
                          foregroundColor: Colors.black,
                        ),
                        child: const Text('Select more'),
                      ),
                    ),
                    gap(9),
                  ],
                  if (step == 1) ...[
                    Text(
                      '${selection!.count} selected · ${selection!.colourCount} colour · ${selection!.copies} copies',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                    gap(6),
                  ],
                  if (step != 0 || documents.isNotEmpty)
                    full(
                      busy ? 'Please wait…' : buttons[step],
                      canContinue ? next : null,
                    ),
                  if (step == 0 || step >= 4) ...[
                    gap(18),
                    const Text(
                      'Supported: PDF, Word, Excel, PowerPoint, OpenDocument, text and common images.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 9, color: Colors.grey),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
