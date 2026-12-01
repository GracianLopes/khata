import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app_config.dart';
import '../models.dart';

class SavedAttachment {
  const SavedAttachment({
    required this.path,
    required this.mime,
    required this.sizeBytes,
    required this.sha256,
  });

  final String path;
  final String mime;
  final int sizeBytes;
  final String sha256;
}

/// Copies a picked file into the app's private documents directory and records
/// its hash/size so it can be verified and later synced.
class AttachmentService {
  Future<SavedAttachment> save(String sourcePath) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'attachments'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final extension = p.extension(sourcePath);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final safeName = p.basenameWithoutExtension(sourcePath).replaceAll(
          RegExp(r'[^A-Za-z0-9_\-]'),
          '_',
        );
    final destination = File(p.join(dir.path, '${stamp}_$safeName$extension'));
    final bytes = await File(sourcePath).readAsBytes();
    await destination.writeAsBytes(bytes, flush: true);
    return SavedAttachment(
      path: destination.path,
      mime: _mimeFor(extension),
      sizeBytes: bytes.length,
      sha256: sha256.convert(bytes).toString(),
    );
  }

  static const _bucket = 'attachments';

  /// Uploads [localPath] to Supabase Storage and returns the object path.
  /// Path layout is `<userId>/<attachmentId><ext>` to match the storage RLS
  /// policy that keys on the first path segment.
  Future<String> upload({
    required String localPath,
    required String attachmentId,
    required String userId,
    required String mime,
  }) async {
    final extension = p.extension(localPath);
    final remotePath = '$userId/$attachmentId$extension';
    final bytes = await File(localPath).readAsBytes();
    await Supabase.instance.client.storage.from(_bucket).uploadBinary(
          remotePath,
          bytes,
          fileOptions: FileOptions(contentType: mime, upsert: true),
        );
    return remotePath;
  }

  /// Returns a usable local file path, downloading from Storage when the file
  /// is not present on this device.
  Future<String?> resolveLocal(Attachment attachment) async {
    final local = attachment.localPath;
    if (local != null && await File(local).exists()) return local;

    final remote = attachment.remotePath;
    if (remote == null || !AppConfig.cloudEnabled) return null;

    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'attachments'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final data =
        await Supabase.instance.client.storage.from(_bucket).download(remote);
    final file = File(p.join(dir.path, p.basename(remote)));
    await file.writeAsBytes(data, flush: true);
    return file.path;
  }

  Future<void> deleteIfExists(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  static String _mimeFor(String extension) {
    switch (extension.toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.heic':
        return 'image/heic';
      case '.pdf':
        return 'application/pdf';
      default:
        return 'application/octet-stream';
    }
  }
}
