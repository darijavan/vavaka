{{flutter_js}}
{{flutter_build_config}}

// Flutter serves its WebAssembly build only to Chromium by default. Safari
// 26.2+ can run it too (https://docs.flutter.dev/platform-integration/web/wasm),
// so opt WebKit in; older Safari falls back to the JavaScript build by itself.
_flutter.loader.load({
  config: { wasmAllowList: { webkit: true } },
});
