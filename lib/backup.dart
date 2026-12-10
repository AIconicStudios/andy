import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'models.dart';
import 'state.dart';

/// Backups are a plain JSON file you keep wherever you like: Google Drive,
/// WhatsApp to yourself, email. Photos are not included; everything else is.
class Backup {
  static const format = 'andy-backup';

  static String encode(AppState s) => jsonEncode({
        'format': format,
        'version': 1,
        'exported': DateTime.now().toIso8601String(),
        'data': s.toJson(),
      });

  /// The data inside a backup file, or null if it is not one.
  static Map<String, dynamic>? decode(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map || j['format'] != format || j['data'] is! Map) return null;
      return Map<String, dynamic>.from(j['data'] as Map);
    } catch (_) {
      return null;
    }
  }

  /// Writes a backup and opens the share sheet to save or send it.
  static Future<void> export(AppState s) async {
    if (kIsWeb) return;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/andy-backup-${dk(DateTime.now())}.json');
    await file.writeAsString(encode(s));
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: 'Andy backup',
      title: 'Save your Andy backup',
    ));
  }

  /// Lets you pick a backup file. Null if cancelled; throws
  /// [FormatException] if the file is not an Andy backup.
  static Future<Map<String, dynamic>?> pick() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    final data = decode(utf8.decode(await files.first.readAsBytes()));
    if (data == null) throw const FormatException('Not an Andy backup');
    return data;
  }
}
