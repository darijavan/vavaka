{{flutter_js}}
{{flutter_build_config}}

// iOS browsers keep a full-page Flutter app above their floating toolbar,
// since only scrolling page content may go under it. So in an iPhone or iPad
// browser tab, run the app embedded in #app, which reaches under the toolbar
// (sized here and in index.html), in a page kept scrolled by 2px; the app
// pads itself above the toolbar (lib/platform/safe_area_web.dart). Home
// Screen apps have no toolbar, and other browsers get the full page.
const iosTab =
  navigator.vendor === 'Apple Computer, Inc.' &&
  navigator.maxTouchPoints > 1 &&
  !navigator.standalone;
if (iosTab) {
  document.documentElement.classList.add('ios-embed');
  // Restoring an old scroll position would shift the app up.
  history.scrollRestoration = 'manual';
  // 100lvh stops at the top of the minimized toolbar, but the page never
  // scrolls enough to minimize it, so on iPhones (toolbar at the bottom,
  // page from the top of the screen) reach down to the bottom of the screen.
  // iOS doesn't swap screen.width and height on rotation.
  const [short, long] = [screen.width, screen.height].sort((a, b) => a - b);
  if (short < 600) {
    const sizeApp = () =>
      document.documentElement.style.setProperty(
        '--screen-height',
        `${innerWidth > innerHeight ? short : long}px`,
      );
    sizeApp();
    window.addEventListener('resize', sizeApp);
  }
}

// Flutter serves its WebAssembly build only to Chromium by default. Safari
// 26.2+ can run it too (https://docs.flutter.dev/platform-integration/web/wasm),
// so opt WebKit in; older Safari falls back to the JavaScript build by itself.
_flutter.loader.load({
  config: { wasmAllowList: { webkit: true } },
  onEntrypointLoaded: async (engineInitializer) => {
    const appRunner = await engineInitializer.initializeEngine(
      iosTab ? { hostElement: document.getElementById('app') } : {},
    );
    await appRunner.runApp();
    if (iosTab) {
      // iOS may scroll the page (to show a focused field, or on a tap on the
      // status bar); scroll back.
      const keepScrolled = () => {
        if (window.scrollY !== 2) window.scrollTo(0, 2);
      };
      keepScrolled();
      window.addEventListener('resize', keepScrolled);
      window.addEventListener('scroll', keepScrolled);
      window.visualViewport?.addEventListener('resize', keepScrolled);
      document.addEventListener('focusout', keepScrolled);
    }
  },
});
