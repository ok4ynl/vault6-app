import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

Future<void> exportWatchSnapshot(Map<String, dynamic> snapshot) async {
  if (kIsWeb) return;
  try {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/watch_snapshot.json');
    await file.writeAsString(jsonEncode(snapshot));
  } catch (_) {
    return;
  }
}
