import 'dart:async';
import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'io/io.dart';

const _lastVersion = '158.0.8127.107';

class DownloadedBrowserInfo {
  final String executablePath;
  final String folderPath;
  final String version;

  DownloadedBrowserInfo({
    required this.executablePath,
    required this.folderPath,
    required this.version,
  });
}

const _chromeCacheFolder = 'local-chrome';
const _headlessShellCacheFolder = 'local-chrome-headless-shell';

String _cacheFolder({required bool headlessShell}) =>
    headlessShell ? _headlessShellCacheFolder : _chromeCacheFolder;

/// Returns the default cache directory used by [downloadChrome] when no
/// `cachePath` is provided, or with [headlessShell] the one used by
/// [downloadChromeHeadlessShell].
///
/// When a Dart package config is available at runtime (the normal case for
/// `dart test`, `flutter test`, `dart run`, `flutter run`, …), this resolves
/// to `<workspace-root>/.dart_tool/puppeteer/local-chrome` per Dart's
/// project-specific tool caching convention. In a workspace this is the
/// workspace root, so all member packages share a single Chrome download.
/// With [headlessShell], the folder is `local-chrome-headless-shell` instead,
/// beside it.
///
/// When no package config is available — which is the case for AOT-compiled
/// executables — this falls back to [userBrowserCachePath].
String defaultBrowserCachePath({bool headlessShell = false}) {
  final config = packageConfigSync();
  if (config != null) {
    final folder = _cacheFolder(headlessShell: headlessShell);
    return config.resolve('puppeteer/$folder/').toFilePath();
  }
  return userBrowserCachePath(headlessShell: headlessShell);
}

/// Returns a machine-wide cache directory under the OS user cache, suitable
/// for sharing a single Chrome installation across multiple Dart projects or
/// git worktrees.
///
/// macOS: `~/Library/Caches/puppeteer/local-chrome`
/// Linux: `$XDG_CACHE_HOME/puppeteer/local-chrome` (or `~/.cache/...`)
/// Windows: `%LOCALAPPDATA%\puppeteer\local-chrome`
///
/// With [headlessShell], the folder is `local-chrome-headless-shell` instead,
/// beside `local-chrome`, for [downloadChromeHeadlessShell]:
///
/// ```dart
/// await downloadChromeHeadlessShell(
///   cachePath: userBrowserCachePath(headlessShell: true),
/// );
/// ```
String userBrowserCachePath({bool headlessShell = false}) => p.join(
  _userCacheRoot(),
  'puppeteer',
  _cacheFolder(headlessShell: headlessShell),
);

String _userCacheRoot() {
  final env = Platform.environment;
  if (Platform.isMacOS) {
    final home = env['HOME'];
    if (home != null && home.isNotEmpty) {
      return p.join(home, 'Library', 'Caches');
    }
  } else if (Platform.isWindows) {
    final localAppData = env['LOCALAPPDATA'];
    if (localAppData != null && localAppData.isNotEmpty) {
      return localAppData;
    }
  } else {
    // Linux / other POSIX.
    final xdgCache = env['XDG_CACHE_HOME'];
    if (xdgCache != null && xdgCache.isNotEmpty) {
      return xdgCache;
    }
    final home = env['HOME'];
    if (home != null && home.isNotEmpty) {
      return p.join(home, '.cache');
    }
  }
  // Last resort: temp dir. Not ideal (potentially wiped on reboot) but better
  // than failing.
  return Directory.systemTemp.path;
}

///
/// Downloads the chrome revision specified by [version] to the [cachePath]
/// directory.
///
/// ```dart
/// await downloadChrome(
///   version: '112.0.5615.121',
///   cachePath: '.local-chrome',
///   onDownloadProgress: (received, total) {
///     print('downloaded $received of $total bytes');
///   });
/// ```
///
/// When [cachePath] is omitted, the default location is
/// `.dart_tool/puppeteer/local-chrome/` under the current Dart project (or
/// workspace root). For executables compiled to AOT — where the package
/// config isn't available at runtime — the default falls back to an OS
/// user cache directory (e.g. `~/Library/Caches/puppeteer` on macOS,
/// `~/.cache/puppeteer` on Linux, `%LOCALAPPDATA%\puppeteer` on Windows).
///
/// Concurrent calls (within the same isolate, across isolates in the same VM,
/// and across separate processes) are coordinated so that only one actually
/// downloads and unzips Chrome. Other callers wait for the in-flight download
/// to finish, then return a path to the same shared installation.
///
/// To run where there is no display, see [downloadChromeHeadlessShell].
Future<DownloadedBrowserInfo> downloadChrome({
  String? version,
  String? cachePath,
  void Function(int received, int total)? onDownloadProgress,
  BrowserPlatform? platform,
}) async {
  version ??= _lastVersion;
  cachePath ??= defaultBrowserCachePath();
  platform ??= BrowserPlatform.current;

  final url = chromeDownloadUrl(platform, version);
  final executableRelPath = getExecutablePath(platform);
  return ensureBrowserDownloaded(
    cachePath: cachePath,
    version: version,
    executableRelPath: executableRelPath,
    download: (partialDir) async {
      final executableFile = await _downloadAndUnzip(
        url: url,
        partialDir: partialDir,
        executableRelPath: executableRelPath,
        onDownloadProgress: onDownloadProgress,
      );
      if (Platform.isMacOS) {
        final chromeAppPath = executableFile.absolute.parent.parent.parent.path;
        await Process.run('xattr', [
          '-d',
          'com.apple.quarantine',
          chromeAppPath,
        ]);
      }
    },
  );
}

/// Downloads chrome-headless-shell, the headless-only build of Chrome that
/// Chrome for Testing publishes beside Chrome for each [version] and
/// platform, to the [cachePath] directory.
///
/// Launch it by passing its executable to `puppeteer.launch`:
///
/// ```dart
/// var shell = await downloadChromeHeadlessShell();
/// var browser = await puppeteer.launch(executablePath: shell.executablePath);
/// ```
///
/// Use it instead of [downloadChrome] to run where there is no display.
/// Chrome's default headless mode runs the full browser, which on macOS still
/// sets up a display: in an account that is logged in but not on screen, such
/// as a CI runner started as a launch agent or over SSH, that fails and Chrome
/// exits. chrome-headless-shell draws without a display. It is the browser
/// that Puppeteer for Node.js runs with `headless: 'shell'`. It only runs
/// headless (`headless: false` has no effect on it), and being a separate
/// build it can differ from full Chrome in features and rendering.
///
/// When [cachePath] is omitted, the default location is
/// `.dart_tool/puppeteer/local-chrome-headless-shell/` under the current Dart
/// project (or workspace root), apart from the folder of [downloadChrome].
/// For executables compiled to AOT it falls back to
/// [userBrowserCachePath] with `headlessShell: true`. [version] defaults to
/// the same Chrome version as [downloadChrome].
///
/// Concurrent calls are coordinated like those of [downloadChrome], so only
/// one caller on the machine downloads a given version and platform.
Future<DownloadedBrowserInfo> downloadChromeHeadlessShell({
  String? version,
  String? cachePath,
  void Function(int received, int total)? onDownloadProgress,
  BrowserPlatform? platform,
}) async {
  version ??= _lastVersion;
  cachePath ??= defaultBrowserCachePath(headlessShell: true);
  platform ??= BrowserPlatform.current;

  final url = headlessShellDownloadUrl(platform, version);
  final executableRelPath = getHeadlessShellExecutablePath(platform);
  return ensureBrowserDownloaded(
    cachePath: cachePath,
    version: version,
    executableRelPath: executableRelPath,
    download: (partialDir) async {
      final executableFile = await _downloadAndUnzip(
        url: url,
        partialDir: partialDir,
        executableRelPath: executableRelPath,
        onDownloadProgress: onDownloadProgress,
      );
      if (Platform.isMacOS) {
        // No app bundle here: the executable sits beside the libraries it
        // loads, so clear the whole folder.
        await Process.run('xattr', [
          '-d',
          '-r',
          'com.apple.quarantine',
          executableFile.absolute.parent.path,
        ]);
      }
    },
  );
}

/// Downloads the zip at [url] into [partialDir], unzips it there and makes
/// its executable at [executableRelPath] runnable.
Future<File> _downloadAndUnzip({
  required String url,
  required String partialDir,
  required String executableRelPath,
  required void Function(int received, int total)? onDownloadProgress,
}) async {
  final zipPath = p.join(partialDir, p.url.basename(url));
  await _downloadFile(url, zipPath, onDownloadProgress);
  _unzip(zipPath, partialDir);
  File(zipPath).deleteSync();

  final exePath = p.join(partialDir, executableRelPath);
  final executableFile = File(exePath);
  if (!executableFile.existsSync()) {
    throw Exception("$exePath doesn't exist");
  }

  if (!Platform.isWindows) {
    await Process.run('chmod', ['+x', executableFile.absolute.path]);
  }
  return executableFile;
}

/// Coordinates a browser download into [cachePath]/[version], ensuring at most
/// one caller (across isolates and processes) actually runs [download].
///
/// Coordination uses the filesystem so it works across processes, and is keyed
/// per-platform: the install lives in `<version>/<subfolder>` where `subfolder`
/// is the first path segment of [executableRelPath] (e.g. `chrome-win64`).
/// Several platforms of the same Chrome version therefore share a single
/// `<version>/` directory but never contend, which matters when (for example)
/// `windows32` and `windows64` of one version are fetched at once.
///
/// The owning caller grabs a per-platform lock file (atomic create-exclusive),
/// runs [download] inside a `<version>.<subfolder>.downloading` directory, then
/// publishes the result: if `<version>/` does not exist yet it atomically
/// renames the whole temp directory into place (so `<version>` appears only
/// when fully populated); otherwise it moves just its own `<subfolder>` into the
/// existing `<version>/`. Other concurrent callers for the same platform poll
/// until the executable appears (or until the lock is cleaned up after a
/// failure).
///
/// [staleThreshold] guards against an orphaned lock file left behind by a
/// crashed prior caller; if the lock's mtime is older than this, it is removed
/// and ownership is retried.
///
/// [waitTimeout] caps the total time a waiter will block.
Future<DownloadedBrowserInfo> ensureBrowserDownloaded({
  required String cachePath,
  required String version,
  required String executableRelPath,
  required Future<void> Function(String partialDir) download,
  Duration waitTimeout = const Duration(minutes: 15),
  Duration staleThreshold = const Duration(minutes: 15),
  Duration pollInterval = const Duration(milliseconds: 100),
}) {
  final key = '$cachePath|$version|$executableRelPath';
  final existing = _inFlightDownloads[key];
  if (existing != null) return existing;
  final future = _runEnsureDownloaded(
    cachePath: cachePath,
    version: version,
    executableRelPath: executableRelPath,
    download: download,
    waitTimeout: waitTimeout,
    staleThreshold: staleThreshold,
    pollInterval: pollInterval,
  );
  _inFlightDownloads[key] = future;
  // Use whenComplete to clear the cache entry whether the download succeeded
  // or failed. The Future returned by whenComplete is intentionally ignored
  // to avoid an "unhandled error" warning if the download throws — error
  // handling is the caller's responsibility on `future` itself.
  future.whenComplete(() {
    if (identical(_inFlightDownloads[key], future)) {
      _inFlightDownloads.remove(key);
    }
  }).ignore();
  return future;
}

final Map<String, Future<DownloadedBrowserInfo>> _inFlightDownloads = {};

Future<DownloadedBrowserInfo> _runEnsureDownloaded({
  required String cachePath,
  required String version,
  required String executableRelPath,
  required Future<void> Function(String partialDir) download,
  required Duration waitTimeout,
  required Duration staleThreshold,
  required Duration pollInterval,
}) async {
  final versionDir = Directory(p.join(cachePath, version));
  final exeFile = File(p.join(versionDir.path, executableRelPath));
  // Top-level folder the archive extracts into, e.g. `chrome-win64`. Each
  // platform of a given version owns a distinct subfolder, so coordination is
  // keyed on it: `windows32` and `windows64` of the same version share the
  // `<version>/` directory but never collide on the marker/lock below.
  final installSubdir = p.split(executableRelPath).first;
  final installDir = Directory(p.join(versionDir.path, installSubdir));
  final marker = '$version.$installSubdir';
  final downloadingDir = Directory(p.join(cachePath, '$marker.downloading'));
  // Lock file is the atomic mutex. File.createSync(exclusive: true) maps to
  // O_CREAT|O_EXCL on POSIX and CREATE_NEW on Windows, both atomic across
  // processes and isolates.
  final lockFile = File(p.join(cachePath, '$marker.downloading.lock'));

  DownloadedBrowserInfo result() => DownloadedBrowserInfo(
    executablePath: exeFile.path,
    folderPath: versionDir.path,
    version: version,
  );

  if (exeFile.existsSync()) return result();

  Directory(cachePath).createSync(recursive: true);

  final deadline = DateTime.now().add(waitTimeout);

  while (true) {
    if (exeFile.existsSync()) return result();
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException(
        'Timed out waiting for browser download to ${versionDir.path}. '
        'If a previous download crashed, delete ${lockFile.path} to retry.',
      );
    }

    var weOwn = false;
    try {
      lockFile.createSync(exclusive: true);
      weOwn = true;
    } on PathExistsException {
      // Another caller holds the lock — fall through to the waiter path.
    }

    if (weOwn) {
      try {
        // Clean any leftover state from a prior failed attempt. Only touch our
        // own platform's subfolder — sibling platforms share <version>/.
        _safeDelete(downloadingDir);
        if (installDir.existsSync() && !exeFile.existsSync()) {
          // Our <version>/<subfolder> exists without exe — anomalous (the
          // publish step is atomic). Clean it so we can republish below.
          _safeDelete(installDir);
        }
        downloadingDir.createSync(recursive: true);

        await download(downloadingDir.path);
        final partialExe = File(p.join(downloadingDir.path, executableRelPath));
        if (!partialExe.existsSync()) {
          throw Exception(
            'Download callback completed but executable was not produced at '
            "'$executableRelPath' inside '${downloadingDir.path}'.",
          );
        }

        await _publish(
          downloadingDir: downloadingDir,
          versionDir: versionDir,
          installDir: installDir,
          installSubdir: installSubdir,
          exeFile: exeFile,
        );
        return result();
      } finally {
        _safeDelete(downloadingDir); // no-op if rename succeeded
        try {
          if (lockFile.existsSync()) lockFile.deleteSync();
        } on FileSystemException {
          // ignore
        }
      }
    }

    // Waiter path: poll until exe appears, lock disappears, or it goes stale.
    while (true) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException(
          'Timed out waiting for another process to finish downloading '
          'browser to ${versionDir.path}. If a previous download crashed, '
          'delete ${lockFile.path} to retry.',
        );
      }
      await Future<void>.delayed(pollInterval);
      if (exeFile.existsSync()) return result();
      if (!lockFile.existsSync()) break;
      if (_isStaleFile(lockFile, staleThreshold)) {
        try {
          lockFile.deleteSync();
        } on FileSystemException {
          // Another caller already cleaned it up.
        }
        break;
      }
    }
  }
}

/// Moves a freshly downloaded platform from [downloadingDir] into the shared
/// `<version>/` cache.
///
/// When `<version>/` doesn't exist yet, the whole temp directory is renamed
/// atomically so the version directory only ever appears fully populated (the
/// common single-platform case). When it already exists — because another
/// platform of the same version is installed or installing — only this
/// platform's `<subfolder>` is moved in, leaving siblings untouched.
Future<void> _publish({
  required Directory downloadingDir,
  required Directory versionDir,
  required Directory installDir,
  required String installSubdir,
  required File exeFile,
}) async {
  if (!versionDir.existsSync()) {
    try {
      await downloadingDir.rename(versionDir.path);
      return;
    } on FileSystemException {
      // A sibling platform created <version>/ in between, or the rename across
      // the (now-existing) target failed; fall through to the per-subfolder
      // move below.
    }
  }

  // <version>/ already holds another platform — graft just our subfolder in.
  versionDir.createSync(recursive: true);
  if (installDir.existsSync() && exeFile.existsSync()) {
    // Another caller already produced our platform's install; nothing to do.
    return;
  }
  _safeDelete(installDir); // clear any partial leftover
  await Directory(
    p.join(downloadingDir.path, installSubdir),
  ).rename(installDir.path);
}

bool _isStaleFile(File f, Duration threshold) {
  try {
    final mtime = f.statSync().modified;
    return DateTime.now().difference(mtime) > threshold;
  } on FileSystemException {
    return false;
  }
}

void _safeDelete(FileSystemEntity entity) {
  try {
    if (entity is Directory) {
      if (entity.existsSync()) entity.deleteSync(recursive: true);
    } else if (entity is File) {
      if (entity.existsSync()) entity.deleteSync();
    }
  } on FileSystemException {
    // Ignore: another caller likely cleaned it up.
  }
}

Future<void> _downloadFile(
  String url,
  String output,
  void Function(int, int)? onReceiveProgress,
) async {
  final client = http.Client();
  try {
    final response = await client.send(http.Request('get', Uri.parse(url)));
    if (response.statusCode != 200) {
      throw Exception(
        'Download of $url failed with HTTP status ${response.statusCode}',
      );
    }
    final totalBytes = response.contentLength ?? 0;
    final outputFile = File(output);
    var receivedBytes = 0;

    await response.stream
        .map((s) {
          receivedBytes += s.length;
          onReceiveProgress?.call(receivedBytes, totalBytes);
          return s;
        })
        .pipe(outputFile.openWrite());

    if (!outputFile.existsSync() || outputFile.lengthSync() == 0) {
      throw Exception('File was not downloaded from $url to $output');
    }
  } finally {
    client.close();
  }
}

void _unzip(String path, String targetPath) {
  if (!Platform.isWindows) {
    // The _simpleUnzip doesn't support symlinks so we prefer a native command
    Process.runSync('unzip', [path, '-d', targetPath]);
  } else {
    try {
      var result = Process.runSync('tar', ['-xf', path, '-C', targetPath]);
      if (result.exitCode != 0) {
        throw Exception('Failed to unzip chrome binaries:\n${result.stderr}');
      }
    } on ProcessException {
      _simpleUnzip(path, targetPath);
    }
  }
}

//TODO(xha): implement a more complete unzip
//https://github.com/maxogden/extract-zip/blob/master/index.js
void _simpleUnzip(String path, String targetPath) {
  var targetDirectory = Directory(targetPath);
  if (targetDirectory.existsSync()) {
    targetDirectory.deleteSync(recursive: true);
  }

  var bytes = File(path).readAsBytesSync();
  var archive = ZipDecoder().decodeBytes(bytes);

  for (var file in archive) {
    var filename = file.name;
    var data = file.content as List<int>;
    if (data.isNotEmpty) {
      File(p.join(targetPath, filename))
        ..createSync(recursive: true)
        ..writeAsBytesSync(data);
    }
  }
}

const _baseUrl = 'https://storage.googleapis.com/chrome-for-testing-public';

/// The Chrome for Testing zip of Chrome [version] for [platform].
String chromeDownloadUrl(BrowserPlatform platform, String version) {
  return '$_baseUrl/$version/${platform.folder}/chrome-${platform.folder}.zip';
}

/// The Chrome for Testing zip of chrome-headless-shell [version] for
/// [platform].
String headlessShellDownloadUrl(BrowserPlatform platform, String version) {
  return '$_baseUrl/$version/${platform.folder}/'
      'chrome-headless-shell-${platform.folder}.zip';
}

/// Where Chrome's executable is, relative to a version folder of the cache.
String getExecutablePath(BrowserPlatform platform) {
  return switch (platform) {
    BrowserPlatform.macArm64 || BrowserPlatform.macX64 => p.join(
      'chrome-${platform.folder}',
      'Google Chrome for Testing.app',
      'Contents',
      'MacOS',
      'Google Chrome for Testing',
    ),
    BrowserPlatform.linux64 => p.join('chrome-${platform.folder}', 'chrome'),
    BrowserPlatform.windows32 || BrowserPlatform.windows64 => p.join(
      'chrome-${platform.folder}',
      'chrome.exe',
    ),
  };
}

/// Where chrome-headless-shell's executable is, relative to a version folder
/// of the cache.
String getHeadlessShellExecutablePath(BrowserPlatform platform) {
  final executable = switch (platform) {
    BrowserPlatform.macArm64 ||
    BrowserPlatform.macX64 ||
    BrowserPlatform.linux64 => 'chrome-headless-shell',
    BrowserPlatform.windows32 ||
    BrowserPlatform.windows64 => 'chrome-headless-shell.exe',
  };
  return p.join('chrome-headless-shell-${platform.folder}', executable);
}

/// A platform Chrome for Testing publishes builds for.
enum BrowserPlatform {
  macArm64._('macos_arm64', 'mac-arm64'),
  macX64._('macos_x64', 'mac-x64'),
  linux64._('linux_x64', 'linux64'),
  windows32._('windows_ia32', 'win32'),
  windows64._('windows_x64', 'win64');

  final String dartPlatform;
  final String folder;

  const BrowserPlatform._(this.dartPlatform, this.folder);

  factory BrowserPlatform.fromDartPlatform(String versionStringFull) {
    final split = versionStringFull.split('"');
    if (split.length < 2) {
      throw FormatException(
        "Unknown version from Platform.version '$versionStringFull'.",
      );
    }
    final versionString = split[1];
    return values.firstWhere(
      (e) => e.dartPlatform == versionString,
      orElse: () => throw FormatException(
        "Unknown '$versionString' from Platform.version"
        " '$versionStringFull'.",
      ),
    );
  }

  static final BrowserPlatform current = BrowserPlatform.fromDartPlatform(
    Platform.version,
  );
}
