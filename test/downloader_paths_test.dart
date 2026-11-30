import 'package:path/path.dart' as p;
import 'package:puppeteer/src/downloader.dart';
import 'package:test/test.dart';

void main() {
  const version = '158.0.8127.88';
  const base = 'https://storage.googleapis.com/chrome-for-testing-public';

  group('chrome-headless-shell', () {
    var expectedUrls = {
      BrowserPlatform.macArm64:
          '$base/$version/mac-arm64/chrome-headless-shell-mac-arm64.zip',
      BrowserPlatform.macX64:
          '$base/$version/mac-x64/chrome-headless-shell-mac-x64.zip',
      BrowserPlatform.linux64:
          '$base/$version/linux64/chrome-headless-shell-linux64.zip',
      BrowserPlatform.windows32:
          '$base/$version/win32/chrome-headless-shell-win32.zip',
      BrowserPlatform.windows64:
          '$base/$version/win64/chrome-headless-shell-win64.zip',
    };
    var expectedExecutables = {
      BrowserPlatform.macArm64: p.join(
        'chrome-headless-shell-mac-arm64',
        'chrome-headless-shell',
      ),
      BrowserPlatform.macX64: p.join(
        'chrome-headless-shell-mac-x64',
        'chrome-headless-shell',
      ),
      BrowserPlatform.linux64: p.join(
        'chrome-headless-shell-linux64',
        'chrome-headless-shell',
      ),
      BrowserPlatform.windows32: p.join(
        'chrome-headless-shell-win32',
        'chrome-headless-shell.exe',
      ),
      BrowserPlatform.windows64: p.join(
        'chrome-headless-shell-win64',
        'chrome-headless-shell.exe',
      ),
    };

    for (var platform in BrowserPlatform.values) {
      test('download url on ${platform.name}', () {
        expect(
          headlessShellDownloadUrl(platform, version),
          expectedUrls[platform],
        );
      });

      test('executable path on ${platform.name}', () {
        expect(
          getHeadlessShellExecutablePath(platform),
          expectedExecutables[platform],
        );
      });

      test('installs apart from Chrome on ${platform.name}', () {
        expect(
          p.split(getHeadlessShellExecutablePath(platform)).first,
          isNot(p.split(getExecutablePath(platform)).first),
        );
      });
    }
  });

  group('chrome', () {
    for (var platform in BrowserPlatform.values) {
      test('download url on ${platform.name}', () {
        expect(
          chromeDownloadUrl(platform, version),
          '$base/$version/${platform.folder}/chrome-${platform.folder}.zip',
        );
      });
    }
  });
}
