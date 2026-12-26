import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import '../../../core/services/file_storage.dart';
import '../../../domain/entities/entities.dart';

/// A picture ready to embed in a document.
class ExportImage {
  const ExportImage(this.bytes, this.extension, this.width, this.height);
  final Uint8List bytes;
  final String extension; // jpeg | png
  final int width, height;
}

/// One attachment travelling with an exported note. [name] is its original
/// file name, made unique within the export.
class ExportFile {
  const ExportFile(this.attachment, this.name, this.file, {this.image});
  final Attachment attachment;
  final String name;
  final File file;
  final ExportImage? image;

  /// Checks which files still exist, settles duplicate names, and decodes
  /// pictures when [withImages] (for PDF and Word).
  static Future<List<ExportFile>> prepare(
    List<Attachment> attachments,
    Future<String> Function(Attachment) pathOf, {
    bool withImages = false,
  }) async {
    final used = <String>{};
    final out = <ExportFile>[];
    for (final a in attachments) {
      final file = File(await pathOf(a));
      if (!await file.exists()) continue;
      final clean = FileStorage.sanitizeFileName(a.fileName);
      final stem = p.basenameWithoutExtension(clean), ext = p.extension(clean);
      var name = clean;
      for (var i = 2; !used.add(name.toLowerCase()); i++) {
        name = '$stem ($i)$ext';
      }
      out.add(ExportFile(a, name, file, image: withImages && a.isImage ? await _decode(file, a.mimeType) : null));
    }
    return out;
  }

  static const _maxSide = 1600;

  /// JPEG goes in untouched when it's a sensible size; anything else is
  /// decoded by the system (HEIC, WebP…) and stored as PNG.
  static Future<ExportImage?> _decode(File file, String mime) async {
    try {
      final raw = await file.readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(raw);
      final info = await ui.ImageDescriptor.encoded(buffer);
      final w = info.width, h = info.height;
      final longest = w > h ? w : h;
      if (mime == 'image/jpeg' && longest <= _maxSide * 2) {
        final codec = await info.instantiateCodec(targetWidth: 8);
        final probe = (await codec.getNextFrame()).image;
        // The decoder applies the camera's rotation; the header doesn't.
        final turned = (probe.width > probe.height) != (w > h) && w != h;
        probe.dispose();
        if (!turned) return ExportImage(raw, 'jpeg', w, h);
      }
      final codec = longest > _maxSide
          ? await info.instantiateCodec(targetWidth: w >= h ? _maxSide : null, targetHeight: h > w ? _maxSide : null)
          : await info.instantiateCodec();
      final image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final result = png == null ? null : ExportImage(png.buffer.asUint8List(), 'png', image.width, image.height);
      image.dispose();
      return result;
    } catch (_) {
      return null; // unreadable picture: listed by name instead
    }
  }
}
