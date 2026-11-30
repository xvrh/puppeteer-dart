import 'package:puppeteer/puppeteer.dart';

void main() async {
  // Downloads chrome-headless-shell once, into
  // `.dart_tool/puppeteer/local-chrome-headless-shell/`.
  var shell = await downloadChromeHeadlessShell();
  var browser = await puppeteer.launch(executablePath: shell.executablePath);
  var page = await browser.newPage();
  await page.setContent('<h1>Drawn without a display</h1>');
  await page.screenshot();
  await browser.close();
}
