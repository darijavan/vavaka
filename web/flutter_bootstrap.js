{{flutter_js}}
{{flutter_build_config}}

// iOS Safari keeps a full-page Flutter app above its floating toolbar, since
// only scrolling page content may go under it. So on iPhone and iPad run the
// app embedded in #app, which index.html sizes to the large viewport (under
// the toolbar), in a page kept scrolled by 2px; the app pads itself above the
// toolbar (lib/platform/safe_area_web.dart). Other browsers get the full page.
const iosSafari =
  navigator.vendor === 'Apple Computer, Inc.' && navigator.maxTouchPoints > 1;
if (iosSafari) document.documentElement.classList.add('ios-embed');

_flutter.loader.load({
  onEntrypointLoaded: async (engineInitializer) => {
    const appRunner = await engineInitializer.initializeEngine(
      iosSafari ? { hostElement: document.getElementById('app') } : {},
    );
    await appRunner.runApp();
    if (iosSafari) {
      const keepScrolled = () => {
        if (window.scrollY < 2) window.scrollTo(0, 2);
      };
      keepScrolled();
      window.addEventListener('resize', keepScrolled);
    }
  },
});
