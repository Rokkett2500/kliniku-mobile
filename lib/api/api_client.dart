/// Klien HTTP native: memakai `dart:io` di Android/desktop dan `dart:html` di web.
library;

export 'api_client_io.dart' if (dart.library.html) 'api_client_web.dart';
