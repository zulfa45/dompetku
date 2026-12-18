import 'dart:convert';
import 'dart:io';

Future<({int statusCode, String body})> postJson(String url, String jsonBody) async {
  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 12);
  try {
    final request = await client.postUrl(Uri.parse(url));
    request.headers.contentType = ContentType.json;
    request.write(jsonBody);
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body = await response.transform(utf8.decoder).join();
    return (statusCode: response.statusCode, body: body);
  } finally {
    client.close();
  }
}
