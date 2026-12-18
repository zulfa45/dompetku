// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

Future<({int statusCode, String body})> postJson(String url, String jsonBody) async {
  try {
    final req = await html.HttpRequest.request(
      url,
      method: 'POST',
      requestHeaders: {'Content-Type': 'application/json'},
      sendData: jsonBody,
    ).timeout(const Duration(seconds: 15));
    return (
      statusCode: req.status ?? 200,
      body: req.responseText ?? '',
    );
  } on html.ProgressEvent catch (e) {
    final target = e.target;
    if (target is html.HttpRequest) {
      return (
        statusCode: target.status ?? 0,
        body: target.responseText ?? '',
      );
    }
    rethrow;
  }
}
