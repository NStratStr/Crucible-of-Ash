import 'dart:js_interop';

@JS('toggleBrowserFullscreen')
external bool _toggleBrowserFullscreen();

@JS('hardReloadApp')
external bool _hardReloadApp();

bool toggleBrowserFullscreen() {
  try {
    return _toggleBrowserFullscreen();
  } catch (e) {
    return false;
  }
}

bool hardReloadApp() {
  try {
    return _hardReloadApp();
  } catch (e) {
    return false;
  }
}
