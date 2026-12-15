import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import 'search_highlight.dart';
import 'vavaka_tab_bar.dart';

const _splitViewWidth = 720.0;
const _splitViewHeight = 360.0;
const _minimumMasterPaneWidth = 384.0;
const _maximumMasterPaneWidth = 480.0;
const _minimumFoldPaneWidth = 320.0;

/// The list pane takes 30% of a wide window, so the tab bar has room.
double _masterPaneWidth(double windowWidth) =>
    (windowWidth * 0.3).clamp(_minimumMasterPaneWidth, _maximumMasterPaneWidth);

/// Where a dragged list pane width is kept between launches.
const masterPaneWidthKey = 'master_pane_width';

/// The list pane width dragged in an earlier session, read before the first
/// frame so the pane doesn't jump at launch.
Future<double?> loadMasterPaneWidth() async {
  final preferences = await SharedPreferences.getInstance();
  final width = preferences.getDouble(masterPaneWidthKey);
  return width != null && width.isFinite ? width : null;
}

/// A dragged list pane keeps at least the fold minimum and leaves the reader
/// at least half the window.
double _clampDraggedWidth(double width, double windowWidth) =>
    width.clamp(_minimumFoldPaneWidth, windowWidth / 2);

List<Rect> _displayPanes(MediaQueryData media) =>
    DisplayFeatureSubScreen.subScreensInBounds(
      Offset.zero & media.size,
      media.displayFeatures
          .where(
            (feature) =>
                feature.type == DisplayFeatureType.hinge ||
                feature.type == DisplayFeatureType.fold,
          )
          .map((feature) => feature.bounds),
    ).toList();

Rect _largestPane(List<Rect> panes) => panes.reduce(
  (first, next) =>
      next.width * next.height > first.width * first.height ? next : first,
);

MediaQueryData _paneMedia(MediaQueryData media, Rect pane) =>
    media.removeDisplayFeatures(pane).copyWith(size: pane.size);

/// Keeps a standalone route within one panel when a fold divides the display.
class SingleDisplayPane extends StatelessWidget {
  const SingleDisplayPane({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final pane = _largestPane(_displayPanes(media));
    return ColoredBox(
      color: VavakaColors.of(context).background,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          pane.left,
          pane.top,
          media.size.width - pane.right,
          media.size.height - pane.bottom,
        ),
        child: MediaQuery(data: _paneMedia(media, pane), child: child),
      ),
    );
  }
}

/// The selected prayer is opened inside the detail pane when one is available.
class PrayerSelection extends InheritedNotifier<ValueNotifier<String?>> {
  const PrayerSelection({
    super.key,
    required super.notifier,
    required this.enabled,
    required this.searchHighlight,
    required super.child,
  });

  final bool enabled;

  /// What the reader highlights, whichever way it is opened.
  final ValueNotifier<SearchHighlight?> searchHighlight;

  static ValueNotifier<String?>? maybeOf(BuildContext context) {
    final selection = context
        .dependOnInheritedWidgetOfExactType<PrayerSelection>();
    return selection != null && selection.enabled ? selection.notifier : null;
  }

  @override
  bool updateShouldNotify(PrayerSelection oldWidget) =>
      enabled != oldWidget.enabled || super.updateShouldNotify(oldWidget);
}

bool isInMasterPane(BuildContext context) =>
    PrayerSelection.maybeOf(context) != null;

/// Opens a prayer, highlighting the search [query] it was found with, if any.
void openPrayer(BuildContext context, String prayerId, {String query = ''}) {
  context
      .getInheritedWidgetOfExactType<PrayerSelection>()
      ?.searchHighlight
      .value = query.isEmpty
      ? null
      : SearchHighlight(prayerId: prayerId, query: query);
  final selection = PrayerSelection.maybeOf(context);
  if (selection != null) {
    selection.value = prayerId;
  } else {
    context.push('/prayers/$prayerId');
  }
}

class AdaptiveShell extends HookWidget {
  const AdaptiveShell({
    super.key,
    required this.shell,
    required this.location,
    required this.selection,
    required this.searchHighlight,
    required this.readerBuilder,
    this.initialMasterPaneWidth,
  });

  final StatefulNavigationShell shell;

  /// The current address, whose ?prayer= follows [selection].
  final Uri location;

  /// The prayer open in the reader pane, if any.
  final ValueNotifier<String?> selection;
  final ValueNotifier<SearchHighlight?> searchHighlight;
  final Widget Function(String prayerId, bool embedded, VoidCallback onBack)
  readerBuilder;

  /// The list pane width dragged in an earlier session, if any.
  final double? initialMasterPaneWidth;

  @override
  Widget build(BuildContext context) {
    useListenable(selection);
    // Opening or closing a prayer replaces the address rather than adding to
    // the browser history.
    final latestLocation = useRef(location)..value = location;
    useEffect(() {
      void reflect() {
        final uri = latestLocation.value;
        final id = selection.value;
        if (uri.queryParameters['prayer'] == id) return;
        final query = {...uri.queryParameters}..remove('prayer');
        if (id != null) query['prayer'] = id;
        final target = Uri(
          path: uri.path,
          queryParameters: query.isEmpty ? null : query,
        );
        Router.neglect(context, () => context.go(target.toString()));
      }

      selection.addListener(reflect);
      return () => selection.removeListener(reflect);
    }, [selection]);
    final draggedWidth = useState(initialMasterPaneWidth);
    final dragStart = useRef<({double x, double width})?>(null);
    Future<void> saveWidth() async {
      final width = draggedWidth.value;
      if (width == null) return;
      final preferences = await SharedPreferences.getInstance();
      await preferences.setDouble(masterPaneWidthKey, width);
    }

    final media = MediaQuery.of(context);
    final panes = _displayPanes(media);
    final largest = _largestPane(panes);
    final paneWidth = draggedWidth.value == null
        ? _masterPaneWidth(largest.width)
        : _clampDraggedWidth(draggedWidth.value!, largest.width);
    final (Rect master, Rect? detail) = switch (panes) {
      [final left, final right]
          when left.right <= right.left &&
              left.top == right.top &&
              left.width >= _minimumFoldPaneWidth &&
              right.width >= _minimumFoldPaneWidth =>
        (left, right),
      _
          when largest.width >= _splitViewWidth &&
              largest.height >= _splitViewHeight =>
        (
          Rect.fromLTWH(largest.left, largest.top, paneWidth, largest.height),
          Rect.fromLTRB(
            largest.left + paneWidth,
            largest.top,
            largest.right,
            largest.bottom,
          ),
        ),
      _ => (largest, null),
    };
    final inPane = detail != null;
    final prayerId = selection.value;
    final readerCoversTabs = !inPane && prayerId != null;
    final theme = Theme.of(context);
    final colors = VavakaColors.of(context);
    final masterTheme = inPane
        ? theme.copyWith(
            scaffoldBackgroundColor: colors.surface,
            appBarTheme: theme.appBarTheme.copyWith(
              centerTitle: false,
              shape: theme.brightness == Brightness.dark
                  ? Border(bottom: BorderSide(color: colors.divider))
                  : theme.appBarTheme.shape,
            ),
          )
        : theme;

    void closeReader() => selection.value = null;

    return BackButtonListener(
      onBackButtonPressed: () async {
        if (!readerCoversTabs || ModalRoute.isCurrentOf(context) == false) {
          return false;
        }
        closeReader();
        return true;
      },
      child: ColoredBox(
        color: colors.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fromRect(
              rect: master,
              child: Offstage(
                offstage: readerCoversTabs,
                child: ExcludeFocus(
                  excluding: readerCoversTabs,
                  child: MediaQuery(
                    data: _paneMedia(media, master),
                    child: Theme(
                      data: masterTheme,
                      child: PrayerSelection(
                        notifier: selection,
                        enabled: inPane,
                        searchHighlight: searchHighlight,
                        child: Scaffold(
                          extendBody: true,
                          body: shell,
                          bottomNavigationBar: VavakaTabBar(
                            currentIndex: shell.currentIndex,
                            inPane: inPane,
                            onSelected: (index) => shell.goBranch(
                              index,
                              initialLocation: index == shell.currentIndex,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (inPane || prayerId != null)
              Positioned.fromRect(
                rect: detail ?? master,
                child: MediaQuery(
                  data: _paneMedia(media, detail ?? master),
                  child: prayerId == null
                      ? const _Welcome()
                      : readerBuilder(prayerId, inPane, closeReader),
                ),
              ),
            if (detail != null && master.right == detail.left)
              Positioned(
                left: master.right - 1,
                top: master.top,
                height: master.height,
                width: 1,
                child: IgnorePointer(child: ColoredBox(color: colors.divider)),
              ),
            // A fold fixes the panes; elsewhere desktop users can drag the
            // divider, and double-click it to go back to the automatic width.
            if (isDesktop && detail != null && !panes.contains(master))
              Positioned(
                // Over the reader's edge, clear of the list's scrollbar.
                left: master.right - 1,
                top: master.top,
                height: master.height,
                width: 8,
                // Pointer only: there is no keyboard or screen reader resize.
                child: ExcludeSemantics(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeColumn,
                    child: GestureDetector(
                      key: const ValueKey('split-view-resize-handle'),
                      behavior: HitTestBehavior.translucent,
                      // Measured from where the pointer went down, so the
                      // divider stays under it past the drag threshold.
                      dragStartBehavior: DragStartBehavior.down,
                      onHorizontalDragStart: (details) => dragStart.value = (
                        x: details.globalPosition.dx,
                        width: master.width,
                      ),
                      onHorizontalDragUpdate: (details) {
                        final start = dragStart.value!;
                        draggedWidth.value = _clampDraggedWidth(
                          start.width + details.globalPosition.dx - start.x,
                          largest.width,
                        );
                      },
                      onHorizontalDragEnd: (_) => saveWidth(),
                      onHorizontalDragCancel: saveWidth,
                      onDoubleTap: () async {
                        draggedWidth.value = null;
                        final preferences =
                            await SharedPreferences.getInstance();
                        await preferences.remove(masterPaneWidthKey);
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    // Text outside a Material falls back to the yellow double-underline style.
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: SizedBox(
            // Grows with the text, or larger text wraps into a thin column.
            width: MediaQuery.textScalerOf(context).scale(280),
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NinePointedStar(size: 40, color: colors.accent),
                  const SizedBox(height: 24),
                  Text(
                    'Vavaka Baháʼí',
                    textAlign: TextAlign.center,
                    style: VavakaText.title.copyWith(color: colors.text),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "Safidio ny sokajy iray eo amin'ny ankavia mba hamakiana ireo "
                    'vavaka misy ao aminy.',
                    textAlign: TextAlign.center,
                    style: VavakaText.callout.copyWith(
                      color: colors.textSecondary,
                      height: 24 / 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined nine-pointed star, the symbol used on the split-view welcome pane.
class NinePointedStar extends StatelessWidget {
  const NinePointedStar({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _StarPainter(color));
}

class _StarPainter extends CustomPainter {
  const _StarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2;
    final inner = outer * 0.84;
    final path = Path();
    for (var i = 0; i < 18; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = -math.pi / 2 + i * math.pi / 9;
      final point =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path..close(),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) => oldDelegate.color != color;
}
