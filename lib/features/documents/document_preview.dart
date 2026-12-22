import 'dart:typed_data';

// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../data/local_store.dart';

class DocumentPreview extends StatefulWidget {
  const DocumentPreview({
    super.key,
    required this.store,
    required this.document,
  });

  final Store store;
  final Map<String, dynamic> document;

  @override
  State<DocumentPreview> createState() => _DocumentPreviewState();
}

class _DocumentPreviewState extends State<DocumentPreview> {
  PdfControllerPinch? controller;
  bool loading = true;
  int page = 1;
  int? pageCount;
  Object? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    controller?.dispose();
    controller = null;
    setState(() {
      error = null;
      loading = true;
    });
    try {
      final id = widget.document['_id'];
      final bytes = (await widget.store.request(
        'GET',
        '/documents/$id/pdf',
      )) as Uint8List;
      if (!mounted) return;
      final next = PdfControllerPinch(document: PdfDocument.openData(bytes));
      setState(() {
        controller = next;
        loading = false;
      });
    } catch (failure) {
      if (mounted) {
        setState(() {
          error = failure;
          loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = controller;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.document['name'].toString(),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('The PDF could not be opened.'),
                      TextButton(
                        onPressed: load,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: PdfViewPinch(
                      controller: active!,
                      onDocumentLoaded: (document) =>
                          setState(() => pageCount = document.pagesCount),
                      onDocumentError: (failure) {
                        if (mounted) setState(() => error = failure);
                      },
                      onPageChanged: (value) => setState(() => page = value),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      pageCount == null
                          ? 'Loading pages…'
                          : 'Page $page of $pageCount',
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
