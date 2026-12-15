import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../copy.dart';
import '../data/font_size_store.dart';
import '../data/reader_font.dart';
import '../theme.dart';
import 'reader_font_picker.dart';

/// The reader's Aa button. Its text options grow out of it and settle under
/// the app bar, centered over the prayer, which changes behind them.
class TextOptionsButton extends HookWidget {
  const TextOptionsButton({
    super.key,
    required this.fontSize,
    required this.onResize,
    required this.readerFont,
  });

  final ValueListenable<double?> fontSize;

  /// Changes the size by a number of points. Null while the prayer loads.
  final ValueChanged<double>? onResize;
  final ReaderFontChoice readerFont;

  Future<void> _show(BuildContext context, ValueNotifier<bool> open) async {
    // Hidden but still there to tap while the panel shrinks back.
    if (open.value) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    Rect rectOf(BuildContext context) {
      final box = context.findRenderObject()! as RenderBox;
      return box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    }

    final button = rectOf(context);
    final scaffold = Scaffold.of(context);
    final reader = rectOf(scaffold.context);
    final page = Rect.fromLTRB(
      reader.left,
      reader.top + scaffold.appBarMaxHeight!,
      reader.right,
      reader.bottom,
    );
    final windowSize = overlay.size;

    open.value = true;
    final route = _TextOptionsRoute(
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      builder: (animation) => _ClosesOnResize(
        openedAt: windowSize,
        child: _Morph(
          animation: animation,
          from: button,
          page: page,
          child: _TextOptions(
            fontSize: fontSize,
            onResize: onResize!,
            readerFont: readerFont,
          ),
        ),
      ),
    );
    navigator.push(route);
    // Not just popped: the panel has shrunk back into the button.
    await route.completed;
    if (context.mounted) open.value = false;
  }

  @override
  Widget build(BuildContext context) {
    final open = useState(false);
    return Visibility.maintain(
      // The panel takes the button's place while it is open.
      visible: !open.value,
      child: IconButton(
        tooltip: Copy.textOptions,
        onPressed: onResize == null ? null : () => _show(context, open),
        icon: const _Glyph(),
      ),
    );
  }
}

class _TextOptionsRoute extends PopupRoute<void> {
  _TextOptionsRoute({
    required this.barrierLabel,
    required this.transitionDuration,
    required this.builder,
  });

  @override
  final String barrierLabel;
  @override
  final Duration transitionDuration;
  final Widget Function(Animation<double> animation) builder;

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => true;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(CurveTween(curve: Curves.easeInOutCubic).animate(animation));
}

class _Glyph extends StatelessWidget {
  const _Glyph();

  @override
  Widget build(BuildContext context) {
    final size = navigationIconSize(context, appBarIconSize);
    return SizedBox.square(
      dimension: size,
      child: Center(
        child: Text(
          'Aa',
          textScaler: TextScaler.noScaling,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            // Dims with the icons beside it when disabled.
            color: IconTheme.of(context).color,
            fontFamily: readingFont,
            // As wide as the icons beside it.
            fontSize: size * 0.78,
            height: 1,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// The panel is placed from where the button was, so it closes when the window
/// changes size or the device is turned.
class _ClosesOnResize extends StatelessWidget {
  const _ClosesOnResize({required this.openedAt, required this.child});

  final Size openedAt;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context) != openedAt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final route = ModalRoute.of(context);
        if (route != null && route.isCurrent) Navigator.pop(context);
      });
    }
    return child;
  }
}

/// Grows [child] from the button at [from] into the top of [page], the reader
/// below its app bar, which dims.
class _Morph extends StatelessWidget {
  const _Morph({
    required this.animation,
    required this.from,
    required this.page,
    required this.child,
  });

  final Animation<double> animation;
  final Rect from;
  final Rect page;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    // Light enough to still read the prayer, which previews the options.
    // The warm text color keeps the light theme from turning grey.
    final (backdrop, opacity) = Theme.of(context).brightness == Brightness.light
        ? (colors.text, 0.16)
        : (Colors.black, 0.35);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        return Stack(
          children: [
            Positioned.fromRect(
              rect: page,
              // Taps go through to the route's barrier, which closes it.
              child: IgnorePointer(
                child: ColoredBox(
                  key: const ValueKey('text-options-backdrop'),
                  color: backdrop.withValues(alpha: opacity * t),
                ),
              ),
            ),
            CustomSingleChildLayout(
              delegate: _MorphLayout(
                t: t,
                from: from,
                area: Rect.fromLTRB(
                  page.left + 16,
                  page.top + 8,
                  page.right - 16,
                  page.bottom - 8,
                ),
              ),
              child: Material(
                color: colors.surface,
                // The route's animation drives every change already.
                animationDuration: Duration.zero,
                elevation: 6 * t,
                shadowColor: Colors.black.withValues(alpha: 0.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24 - 10 * t),
                  side: BorderSide(
                    color: colors.dividerStrong.withValues(alpha: t),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: from.width,
                    minHeight: from.height,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        widthFactor: t,
                        heightFactor: t,
                        child: Opacity(
                          opacity: const Interval(0.4, 1).transform(t),
                          child: child,
                        ),
                      ),
                      if (t < 0.5)
                        ExcludeSemantics(
                          child: IconTheme(
                            data: IconThemeData(color: colors.text),
                            child: Opacity(
                              opacity: 1 - 2 * t,
                              child: const _Glyph(),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MorphLayout extends SingleChildLayoutDelegate {
  const _MorphLayout({required this.t, required this.from, required this.area});

  final double t;
  final Rect from;
  final Rect area;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(area.size);

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset.lerp(
    from.topLeft,
    Offset(area.center.dx - childSize.width / 2, area.top),
    t,
  )!;

  @override
  bool shouldRelayout(_MorphLayout oldDelegate) =>
      t != oldDelegate.t ||
      from != oldDelegate.from ||
      area != oldDelegate.area;
}

class _TextOptions extends StatelessWidget {
  const _TextOptions({
    required this.fontSize,
    required this.onResize,
    required this.readerFont,
  });

  final ValueListenable<double?> fontSize;
  final ValueChanged<double> onResize;
  final ReaderFontChoice readerFont;

  static const _step = 2.0;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    Widget sizeButton(
      String label,
      String tooltip,
      double delta,
      bool enabled,
    ) => IconButton(
      tooltip: tooltip,
      onPressed: enabled ? () => onResize(delta) : null,
      icon: Text(
        label,
        style: TextStyle(
          fontSize: 20,
          height: 1,
          fontWeight: FontWeight.w700,
          color: enabled ? colors.text : colors.textSecondary,
        ),
      ),
    );

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: Copy.textOptions,
      child: SizedBox(
        width: 304,
        child: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder(
                valueListenable: fontSize,
                builder: (context, value, _) {
                  final size = value!;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      sizeButton(
                        'A−',
                        Copy.decreaseTextSize,
                        -_step,
                        size > FontSizeStore.minimumFontSize,
                      ),
                      Text(
                        size.round().toString(),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colors.text,
                        ),
                      ),
                      sizeButton(
                        'A+',
                        Copy.increaseTextSize,
                        _step,
                        size < FontSizeStore.maximumFontSize,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              ReaderFontPicker(readerFont),
            ],
          ),
        ),
      ),
    );
  }
}
