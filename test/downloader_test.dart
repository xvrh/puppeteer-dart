import 'dart:io';
import 'package:puppeteer/puppeteer.dart';
import 'package:test/test.dart';

void main() {
  test('Download to path', () async {
    var revision = await downloadChrome(cachePath: '.local-chromium-test');

    expect(revision.executablePath, contains('.local-chromium-test'));
    expect(File(revision.executablePath).existsSync(), isTrue);

    var browser = await puppeteer.launch(
      executablePath: revision.executablePath,
    );
    var page = await browser.newPage();
    await page.close();
    await browser.close();
  }, timeout: Timeout.factor(4));

  test('Download chrome-headless-shell and launch it', () async {
    var shell = await downloadChromeHeadlessShell();

    expect(shell.executablePath, contains('local-chrome-headless-shell'));
    expect(
      shell.executablePath,
      endsWith(
        Platform.isWindows
            ? 'chrome-headless-shell.exe'
            : 'chrome-headless-shell',
      ),
    );
    expect(File(shell.executablePath).existsSync(), isTrue);

    var browser = await puppeteer.launch(executablePath: shell.executablePath);
    try {
      expect(await browser.userAgent, contains('HeadlessChrome'));
      var page = await browser.newPage();
      await page.setContent('<h1>Hello</h1>');
      expect(
        await page.evaluate<String>('() => document.body.innerText'),
        'Hello',
      );
      expect(await page.screenshot(), isNotEmpty);
      await page.close();
    } finally {
      await browser.close();
    }
  }, timeout: Timeout.factor(4));

  test('A version without a build fails with the HTTP status', () async {
    var cache = Directory.systemTemp.createTempSync('puppeteer-missing-');
    addTearDown(() => cache.deleteSync(recursive: true));

    await expectLater(
      downloadChromeHeadlessShell(version: '1.0.0', cachePath: cache.path),
      throwsA(isA<Exception>().having((e) => '$e', 'message', contains('404'))),
    );
    expect(
      cache.listSync().map((e) => e.path),
      isEmpty,
      reason: 'a failed download should leave nothing behind',
    );
  });
}
