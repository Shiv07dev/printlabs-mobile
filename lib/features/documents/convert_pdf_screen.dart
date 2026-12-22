import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart' as px;

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';
import '../../services/document_service.dart';
import '../checkout/new_order_screen.dart';
import '../profile/account_screens.dart';

class ConvertPdfScreen extends StatefulWidget {
  const ConvertPdfScreen({super.key, required this.store});
  final Store store;
  @override
  State<ConvertPdfScreen> createState() => _ConvertPdfScreenState();
}

class _ConvertPdfScreenState extends State<ConvertPdfScreen> {
  PlatformFile? source;
  Uint8List? result, preview;
  int? pageCount;
  bool busy = false;
  double progress = 0;
  String? error;
  Completer<void>? abort;
  String get outputName =>
      '${source!.name.replaceFirst(RegExp(r'\.[^.]+$'), '')}.pdf';
  String size(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(1)} KB';
  @override
  void dispose() {
    final pending = abort;
    if (pending != null && !pending.isCompleted) pending.complete();
    super.dispose();
  }

  Future<void> pick() async {
    if (busy) return;
    try {
      final files = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: DocumentService.extensions,
        allowMultiple: false,
        withData: true,
      );
      if (!mounted || files == null) return;
      final file = files.files.single;
      if (file.bytes == null ||
          file.size == 0 ||
          file.size > 20 * 1024 * 1024) {
        setState(
          () => error = 'Please choose a readable, non-empty file up to 20 MB.',
        );
        return;
      }
      setState(() {
        source = file;
        result = preview = null;
        pageCount = null;
        error = null;
        progress = 0;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> convert() async {
    final file = source;
    if (busy || file?.bytes == null) return;
    final pending = Completer<void>();
    abort = pending;
    setState(() {
      busy = true;
      result = preview = null;
      pageCount = null;
      error = null;
      progress = 0;
    });
    try {
      final bytes = await widget.store.convertToPdf(
        file!.name,
        file.bytes!,
        abortTrigger: pending.future,
        onProgress: (value) {
          if (mounted && !pending.isCompleted) setState(() => progress = value);
        },
      );
      if (!mounted || pending.isCompleted) return;
      setState(() => result = bytes);
      // Preview is optional: a valid converted PDF remains saveable if the local renderer fails.
      try {
        final doc = await px.PdfDocument.openData(bytes);
        try {
          final count = doc.pagesCount;
          final page = await doc.getPage(1);
          try {
            final scale =
                500.0 / (page.height > page.width ? page.height : page.width);
            final rendered = await page.render(
              width: page.width * scale,
              height: page.height * scale,
              format: px.PdfPageImageFormat.png,
            );
            if (mounted && !pending.isCompleted)
              setState(() {
                preview = rendered?.bytes;
                pageCount = count;
              });
          } finally {
            await page.close();
          }
        } finally {
          await doc.close();
        }
      } catch (_) {
        /* Local PDF preview is optional. */
      }
    } catch (e) {
      if (mounted && !pending.isCompleted)
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          abort = null;
        });
    }
  }

  Future<void> save() async {
    final bytes = result;
    if (bytes == null || busy) return;
    try {
      final path = await FilePicker.platform.saveFile(
        fileName: outputName,
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        bytes: Platform.isWindows ? null : bytes,
      );
      if (path == null) return;
      if (Platform.isWindows) await File(path).writeAsBytes(bytes);
      if (mounted) notice(context, 'PDF saved successfully.');
    } catch (e) {
      if (mounted) notice(context, e.toString());
    }
  }

  Future<void> printPdf() async {
    final bytes = result;
    if (bytes == null || busy) return;
    if (bytes.length > 20 * 1024 * 1024) {
      notice(
        context,
        'This PDF exceeds the print upload limit. Save and split it before printing.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final document = await DocumentService(widget.store).prepare(
        PlatformFile(name: outputName, size: bytes.length, bytes: bytes),
        retain: false,
      );
      if (mounted)
        go(
          context,
          NewOrder(store: widget.store, initialDocuments: [document]),
        );
    } catch (e) {
      if (mounted)
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: ReferenceHeader(
      onProfile: () {
        if (!busy) go(context, PersonalDetails(store: widget.store));
      },
      onBack: () {
        Navigator.pop(context);
      },
    ),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
        children: [
          referenceTitle('Convert to PDF'),
          gap(8),
          sub(
            'Convert documents, spreadsheets, slides, and images to a downloadable PDF. No print order required.',
          ),
          gap(22),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: BrandMark(size: 54)),
                  gap(14),
                  Center(
                    child: bold(
                      source == null ? 'Choose a file' : 'Selected file',
                      size: 17,
                    ),
                  ),
                  gap(10),
                  if (source != null) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        fileIcon(source!.name),
                        color: fileColors(source!.name).first,
                      ),
                      title: Text(
                        source!.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(size(source!.size)),
                    ),
                    gap(8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : pick,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: Text(
                        source == null ? 'Browse file' : 'Choose another file',
                      ),
                    ),
                  ),
                  gap(8),
                  full(
                    'Convert to PDF',
                    !busy && source != null ? convert : null,
                  ),
                  if (busy) ...[
                    gap(14),
                    LinearProgressIndicator(
                      value: abort != null && progress < 1 ? progress : null,
                    ),
                    gap(8),
                    Text(
                      abort != null
                          ? (progress < 1
                                ? 'Uploading… ${(progress * 100).round()}%'
                                : 'Converting your file…')
                          : 'Preparing print order…',
                      textAlign: TextAlign.center,
                    ),
                    if (abort != null)
                      TextButton(
                        onPressed: () {
                          final active = abort;
                          if (active != null && !active.isCompleted)
                            active.complete();
                        },
                        child: const Text('Cancel conversion'),
                      ),
                  ],
                ],
              ),
            ),
          ),
          if (error != null) ...[
            gap(12),
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (result != null) ...[
            gap(18),
            ReceiptPaper(
              ticket: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: successGreen,
                        size: 26,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: bold('PDF is ready')),
                    ],
                  ),
                  gap(12),
                  if (preview != null)
                    Center(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        constraints: const BoxConstraints(
                          maxHeight: 230,
                          maxWidth: 200,
                        ),
                        child: Image.memory(preview!, fit: BoxFit.contain),
                      ),
                    ),
                  gap(10),
                  Text(
                    outputName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  sub(
                    '${size(result!.length)}${pageCount != null ? ' · $pageCount page(s)' : ''}',
                  ),
                  gap(14),
                  full('Download PDF', busy ? null : save),
                  gap(8),
                  OutlinedButton.icon(
                    onPressed: busy || result!.length > 20 * 1024 * 1024
                        ? null
                        : printPdf,
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Print converted PDF'),
                  ),
                  if (result!.length > 20 * 1024 * 1024)
                    sub('Save and split this PDF before printing.'),
                ],
              ),
            ),
          ],
          gap(22),
          bold('Supported file types', size: 14),
          gap(10),
          for (final item in [
            ('Documents', 'PDF, DOC, DOCX, ODT, RTF, TXT'),
            ('Spreadsheets', 'XLS, XLSX, CSV, TSV, ODS'),
            ('Presentations', 'PPT, PPTX, ODP'),
            ('Images', 'JPG, JPEG, PNG, BMP, GIF, TIFF, WEBP'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.$1,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(item.$2, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          gap(8),
          sub(
            'Maximum 20 MB per input and 100 output pages. Converted files are not added to your document library unless you choose to print them. Animated images convert to a static page; review the PDF before printing.',
          ),
        ],
      ),
    ),
  );
}
