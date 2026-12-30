import 'package:flutter/services.dart';

/// Not on the web: copy the report text, return false ("copied, not opened").
Future<bool> printHtml(String html, {required String plainText}) async {
  await Clipboard.setData(ClipboardData(text: plainText));
  return false;
}

Future<bool> downloadText(String fileName, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  return false;
}
