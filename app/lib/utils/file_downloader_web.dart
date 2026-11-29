// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

/// Descarga un archivo directamente en el navegador (Chrome / Web)
Future<String?> downloadOrSaveBytes(List<int> bytes, String fileName) async {
  final blob = html.Blob([bytes]);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute('download', fileName)
    ..click();
  html.Url.revokeObjectUrl(url);
  return fileName;
}
