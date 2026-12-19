import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:puppeteer/puppeteer.dart';
import 'package:test/test.dart';

// Test all the dart scripts in the example/ folder.
void main() {
  for (var exampleFile
      in Directory('example').listSync().whereType<File>().where(
        (f) => f.path.endsWith('.dart') && !p.basename(f.path).startsWith('_'),
      )) {
    var fileContent = exampleFile.readAsStringSync();
    var exampleName = p.basename(exampleFile.path);

    if (fileContent.contains('main()')) {
      test(
        'Text example/$exampleName',
        () async {
          var environment = <String, String>{};
          Page? existingPage;
          if (exampleName == 'connect_remote.dart') {
            var browser = await puppeteer.launch();
            addTearDown(browser.close);
            existingPage = await browser.newPage();
            await existingPage.setContent(
              '<title>Existing browser tab</title>',
            );
            environment['CDP_URL'] = browser.wsEndpoint;
          }

          var result = await Process.run(Platform.resolvedExecutable, [
            '--enable-asserts',
            exampleFile.absolute.path,
          ], environment: environment);
          if (result.exitCode != 0) {
            print(result.stdout);
            print(result.stderr);
            fail('Exit code is ${result.exitCode}');
          }
          if (existingPage != null) {
            expect(result.stdout, contains('Existing browser tab'));
            expect(await existingPage.title, 'Existing browser tab');
          }
        },
        // Don't test some examples that are too complex and not reliable
        skip: const ['search.dart'].contains(exampleName) ? 'Skip' : null,
      );
    }
  }
}
