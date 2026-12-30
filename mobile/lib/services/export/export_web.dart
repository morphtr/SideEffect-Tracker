import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Opens the report in a new tab and starts the browser's print dialog
/// (there the user can choose "Save as PDF").
Future<bool> printHtml(String html, {required String plainText}) async {
  final blob = web.Blob([html.toJS].toJS, web.BlobPropertyBag(type: 'text/html'));
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank');
  return true;
}

/// Downloads [text] as a file (e.g. a CSV).
Future<bool> downloadText(String fileName, String text) async {
  // BOM so Excel opens Turkish / special characters correctly.
  final blob = web.Blob(['\uFEFF$text'.toJS].toJS, web.BlobPropertyBag(type: 'text/csv'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(a);
  a.click();
  a.remove();
  return true;
}
