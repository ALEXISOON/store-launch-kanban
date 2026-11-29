import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';

/// Guarda y abre el archivo en dispositivos móviles (Android / iOS) y Escritorio (Windows / macOS / Linux)
Future<String?> downloadOrSaveBytes(List<int> bytes, String fileName) async {
  Directory directory;
  try {
    directory = (await getDownloadsDirectory()) ?? await getApplicationDocumentsDirectory();
  } catch (_) {
    try {
      directory = await getApplicationDocumentsDirectory();
    } catch (_) {
      directory = await getTemporaryDirectory();
    }
  }

  final filePath = '${directory.path}/$fileName';
  final file = File(filePath);
  await file.writeAsBytes(bytes);

  if (await file.exists()) {
    await OpenFile.open(filePath);
  }
  return filePath;
}
