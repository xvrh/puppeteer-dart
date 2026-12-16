# Puppeteer in Dart

A Dart library to automate the Chrome browser over the DevTools Protocol.

This is a port of the [Puppeteer Node.JS library](https://pptr.dev/) in the [Dart language](https://www.dartlang.org/).

[![pub package](https://img.shields.io/pub/v/puppeteer.svg)](https://pub.dartlang.org/packages/puppeteer)
[![Build Status](https://github.com/xvrh/puppeteer-dart/workflows/Build/badge.svg?branch=master)](https://github.com/xvrh/puppeteer-dart)
[![codecov](https://codecov.io/gh/xvrh/puppeteer-dart/graph/badge.svg?token=jC9QyD7GaJ)](https://codecov.io/gh/xvrh/puppeteer-dart)

<a href="https://buymeacoffee.com/xvrh" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="60" width="217"></a>

###### What can I do?

Most things that you can do manually in the browser can be done using Puppeteer! Here are a few examples to get you started:

* Generate screenshots and PDFs of pages.
* Crawl a SPA (Single-Page Application) and generate pre-rendered content (i.e. "SSR" (Server-Side Rendering)).
* Automate form submission, UI testing, keyboard input, etc.
* Create an up-to-date, automated testing environment. Run your tests directly in the latest version of Chrome using the latest JavaScript and browser features.

###### Flutter
See [limitations with Flutter](#limitations-with-flutter) section.

## API

* See the full API in a single-page document: [doc/api.md](doc/api.md)
* See the Dart Doc for this package: [API reference](https://pub.dartlang.org/documentation/puppeteer/latest/puppeteer/puppeteer-library.html)
* The Dart version of Puppeteer is very similar to the original Javascript code. Every sample available for Puppeteer Node.JS could be converted in Dart very easily. 

## Examples
* [Launch chrome](#launch-chrome)
* [Connect to a running Chrome](#connect-to-a-running-chrome)
* [Generate a PDF from an HTML page](#generate-a-pdf-from-a-page)
* [Take a screenshot of a page](#take-a-screenshot-of-a-complete-html-page)
* [Take a screenshot of an element in a page](#take-a-screenshot-of-a-specific-node-in-the-page)
* [Create a static version of a Single Page Application](#create-a-static-version-of-a-single-page-application)
* [Capture a screencast of the page](#capture-a-screencast-of-the-page)
* [Use locators to interact with the page](#use-locators-to-interact-with-the-page)
* [Run where there is no display](#run-where-there-is-no-display)
* [Test a Chrome extension](#test-a-chrome-extension)
* [Execute JavaScript code](#execute-javascript-code)

### Launch Chrome

Download the last revision of chrome and launch it.
```dart
import 'example/example.dart';
```

### Connect to a running Chrome

Use `puppeteer.connect` if Chrome is already running. The client connects over CDP without downloading a local copy of Chrome.

Set `CDP_URL` to the complete browser-level WebSocket URL. For hosted Chrome, get it from your provider's connection settings. The [Cloudbrowser connection guide](https://cloudbrowser.tv/docs/connections) shows one example. Keep authenticated URLs out of source control and shared logs.

This example reads the titles of open tabs and leaves their viewport settings alone with `defaultViewport: null`. Use `browser.disconnect()` to leave the browser and its tabs open.

```dart
import 'example/connect_remote.dart';
```

### Generate a PDF from a page

```dart
import 'example/print_to_pdf.dart';
```

### Take a screenshot of a complete HTML page

```dart
import 'example/screenshot_page.dart';
```

### Take a screenshot of a specific node in the page
```dart
import 'example/screenshot_element.dart';
```

### Interact with the page and scrap content
```dart
import 'example/search.dart';
```

### Use locators to interact with the page
A `Locator` auto-waits for the element to be visible, stable and enabled before
acting, and retries the whole action on failure. It also supports
Puppeteer-specific selectors such as `::-p-text(...)`, `::-p-xpath(...)` and the
deep `>>>` combinator that pierces shadow DOM.
```dart
import 'example/locator.dart';
```

### Create a static version of a Single Page Application
```dart
import 'example/capture_spa.dart';
```

### Capture a screencast of the page
The screencast feature is not part of the Puppeteer API.
This example uses the low-level protocol API to send the commands to the browser.

```dart
import 'example/screencast.dart';
```

### Launch with visible window
By default, puppeteer launch Chrome in "headless" mode, the browser is invisible.
For better development & debugging, you can force "headful" mode with parameter `headless: false`

```dart
import 'example/headful.dart';
```

### Run where there is no display
Chrome's default headless mode runs the full browser, and on macOS it still needs a display.
In an account that is logged in but not on screen, such as a CI runner started as a launch agent or over SSH,
Chrome fails while setting up the display and exits.

`downloadChromeHeadlessShell()` downloads [chrome-headless-shell](https://developer.chrome.com/blog/chrome-headless-shell),
the headless-only build that Chrome for Testing publishes beside Chrome, which draws without a display.
It is what Puppeteer for Node.js launches with `headless: 'shell'`. Pass its executable to `puppeteer.launch`:

```dart
import 'example/headless_shell.dart';
```

It is cached in `.dart_tool/puppeteer/local-chrome-headless-shell/`, apart from Chrome. Pass
`cachePath: userBrowserCachePath(headlessShell: true)` to share one download across projects.

### Test a Chrome extension
Pass the paths of unpacked extensions to `puppeteer.launch(extensions: [...])`, or install them later with
`browser.installExtension(path)` on a browser launched with `enableExtensions: true`.

Extensions are installed through the DevTools protocol, so this works in headless mode and with branded Google Chrome,
which ignores the `--load-extension` flag since Chrome 137.

```dart
import 'example/extension.dart';
```


### Low-level DevTools protocol
This package contains a fully typed API of the [Chrome DevTools protocol](https://chromedevtools.github.io/devtools-protocol/).
The code is generated from the [JSON Schema](https://github.com/ChromeDevTools/devtools-protocol) provided by Chrome.

With this API you have access to the entire capabilities of Chrome DevTools.

The code is in `lib/protocol`
```dart
import 'example/dev_tools_protocol.dart';
```

### Execute JavaScript code
The Puppeteer API exposes several functions to run some Javascript code in the browser.

Like in this example from the official Node.JS library:
```js
test(async () => {
  const result = await page.evaluate(x => {
    return Promise.resolve(8 * x);
  }, 7);
});
```

In the Dart port, you have to pass the JavaScript code as a string.
The example above will be written as:
```dart
main() async {
  var result = await page.evaluate('''x => {
    return Promise.resolve(8 * x);
  }''', args: [7]);
}
```

The javascript code can be:
- A function declaration (in the classical form with the `function` keyword
 or with the shorthand format (`() => `))
- An expression. In which case you cannot pass any arguments to the `evaluate` method.

```dart
import 'example/execute_javascript.dart';
```

If you are using IntellJ (or Webstorm), you can enable the syntax highlighter and the code-analyzer
for the Javascript snippet with a comment like `// language=js` before the string.

```dart
main() {
  page.evaluate(
  //language=js
  '''function _(x) {
    return x > 0;
  }''', args: [7]);
}
```

## Limitations with Flutter

This library does 2 things:

1) Download the Chrome binaries and launch a Chrome process.
2) Connect to this process with Websocket and send json commands to control the browser.

Due to limitations on mobile platforms (iOS and Android), **it is not possible to launch an external Chrome process on iOS and Android**.
So, step 1) does not work on mobile.

You can still use `puppeteer-dart` on Flutter either with:
- Flutter on Desktop (macOS, Windows, Linux)
- Flutter on Mobile BUT with the actual Chrome instance running on a server and accessed from the mobile app using `puppeteer.connect`

## Related work
 * [chrome-remote-interface](https://github.com/cyrus-and/chrome-remote-interface)
 * [puppeteer](https://github.com/GoogleChrome/puppeteer)
 * [webkit_inspection_protocol](https://github.com/google/webkit_inspection_protocol.dart)
 * [dart webdriver](https://github.com/google/webdriver.dart)
