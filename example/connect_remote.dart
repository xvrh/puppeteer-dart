import 'dart:io';
import 'package:puppeteer/puppeteer.dart';

Future<void> main() async {
  var endpoint = Platform.environment['CDP_URL'];
  if (endpoint == null || endpoint.isEmpty) {
    throw StateError('Set CDP_URL to the browser-level WebSocket URL.');
  }

  var browser = await puppeteer.connect(
    browserWsEndpoint: endpoint,
    defaultViewport: null,
  );
  try {
    for (var page in await browser.pages) {
      print(await page.title);
    }
  } finally {
    browser.disconnect();
  }
}
