import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdfx/pdfx.dart' as px;

import '../data/local_store.dart';

class LocalDocument {
  const LocalDocument({
    required this.id,
    required this.name,
    required this.thumbnails,
    required this.retained,
  });
  final String id;
  final String name;
  final List<Uint8List> thumbnails;
  final bool retained;
}

class DocumentService {
  const DocumentService(this.store);
  final Store store;
  static const extensions = [
    'pdf',
    'jpg',
    'jpeg',
    'png',
    'doc',
    'docx',
    'ppt',
    'pptx',
    'txt',
    'xls',
    'xlsx',
    'csv',
    'tsv',
    'rtf',
    'odt',
    'ods',
    'odp',
    'bmp',
    'gif',
    'tif',
    'tiff',
    'webp',
  ];

  Future<LocalDocument> prepare(
    PlatformFile file, {
    required bool retain,
  }) async {
    if (file.bytes == null) throw Exception('File could not be read.');
    if (file.size > 20 * 1024 * 1024)
      throw Exception('Choose a file under 20 MB.');
    final record = await store.upload(file.name, file.bytes!, retain);
    return load(
      record['id'] as String,
      record['name'] as String,
      retain: retain,
    );
  }

  Future<LocalDocument> load(
    String id,
    String name, {
    bool retain = true,
  }) async {
    final bytes =
        (await store.request('GET', '/documents/$id/pdf')) as Uint8List;
    return LocalDocument(
      id: id,
      name: name,
      thumbnails: await render(bytes),
      retained: retain,
    );
  }

  Future<List<Uint8List>> render(Uint8List bytes) async {
    final doc = await px.PdfDocument.openData(bytes);
    final images = <Uint8List>[];
    try {
      for (var i = 1; i <= doc.pagesCount; i++) {
        final page = await doc.getPage(i);
        try {
          final scale =
              600.0 / (page.width > page.height ? page.width : page.height);
          final image = await page.render(
            width: page.width * scale,
            height: page.height * scale,
            format: px.PdfPageImageFormat.png,
          );
          if (image == null) throw Exception('Could not render page $i.');
          images.add(image.bytes);
        } finally {
          await page.close();
        }
      }
    } finally {
      await doc.close();
    }
    return images;
  }
}
