// Phone and desktop: one JSON file in the app's private folder.
import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<File> _file() async => File('${(await getApplicationSupportDirectory()).path}/rangbill.v1.json');

Future<String?> readData() async {
  final f = await _file();
  return await f.exists() ? f.readAsString() : null;
}

/// Written to a temporary file first, so a killed app never leaves half a file.
Future<void> writeData(String json) async {
  final f = await _file();
  final tmp = File('${f.path}.tmp');
  await tmp.writeAsString(json, flush: true);
  await tmp.rename(f.path);
}

Future<void> clearData() async {
  final f = await _file();
  if (await f.exists()) await f.delete();
}
