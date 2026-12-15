import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderParagraph, SelectedContent;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';

import '../copy.dart';
import '../data/font_size_store.dart';
import '../data/models/prayer.dart';
import '../data/prayer_lists.dart';
import '../data/prayer_repository.dart';
import '../data/prayer_sharer.dart';
import '../data/reader_font.dart';
import '../theme.dart';
import '../widgets/error_message.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/prayer_row.dart';
import '../widgets/search_highlight.dart';
import '../widgets/vavaka_app_bar.dart';

class PrayerDetailScreen extends HookWidget {
  const PrayerDetailScreen({
    super.key,
    required this.repository,
    required this.bookmarks,
    required this.recentPrayers,
    required this.fontSizeStore,
    this.sharedFontSize,
    required this.readerFont,
    this.prayerSharer = const PlatformPrayerSharer(),
    this.searchHighlight,
    required this.prayerId,
    this.embedded = false,
    this.onBack,
  });

  final PrayerRepository repository;
  final Bookmarks bookmarks;
  final RecentPrayers recentPrayers;
  final FontSizeStore fontSizeStore;
  final ValueNotifier<double?>? sharedFontSize;
  final ReaderFontChoice readerFont;
  final PrayerSharer prayerSharer;
  final String prayerId;

  /// The search to highlight, when it opened this prayer. Clearing the
  /// highlight sets it to null.
  final ValueNotifier<SearchHighlight?>? searchHighlight;

  /// Shown in the tablet detail pane: no back navigation, category as title.
  final bool embedded;
  final VoidCallback? onBack;

  static const _fontSizeAnimationDuration = Duration(milliseconds: 140);

  @override
  Widget build(BuildContext context) {
    final localFontSize = useState<double?>(null);
    final fontSize = sharedFontSize ?? localFontSize;
    useValueListenable(fontSize);
    final font = useValueListenable(readerFont);
    useListenable(searchHighlight);
    final touches = useRef(<int, Offset>{}).value;
    final pinch = useState<({double span, double fontSize})?>(null);
    // Whether the current or latest touch became a pinch.
    final pinched = useRef(false);
    final anchor = useMemoized(_HighlightAnchor.new);
    final highlightFocus = useFocusNode();
    final highlightFocused = useState(false);
    useEffect(() {
      void update() {
        // Not hasFocus: selecting the prayer text focuses a descendant.
        final focused = highlightFocus.hasPrimaryFocus;
        if (focused == highlightFocused.value) return;
        highlightFocused.value = focused;
        if (focused) anchor.ensureVisible?.call();
      }

      highlightFocus.addListener(update);
      return () => highlightFocus.removeListener(update);
    }, [highlightFocus]);
    final isSharing = useState(false);
    final future = useMemoized(() => repository.findPrayerById(prayerId), [
      repository,
      prayerId,
    ]);
    final snapshot = useFuture(future);
    final prayer = snapshot.data;
    final categoryName = useFuture(
      useMemoized(
        () => prayer == null
            ? Future<String?>.value()
            : repository
                  .findCategoryBySlug(prayer.category)
                  .then<String?>((category) => category.name)
                  .catchError((Object _) => null),
        [prayer],
      ),
    ).data;
    useEffect(() {
      if (prayer != null) recentPrayers.add(prayer.id).ignore();
      return null;
    }, [prayer]);
    useEffect(() {
      if (sharedFontSize != null) return null;
      var active = true;
      fontSizeStore.loadFontSize().then((value) {
        if (active) fontSize.value = value;
      });
      return () => active = false;
    }, [fontSizeStore, sharedFontSize]);

    Future<void> share(Prayer prayer) async {
      isSharing.value = true;
      try {
        await prayerSharer.share(
          [
            prayer.fullTitle,
            prayer.author,
            ?prayer.notes,
            ...prayer.paragraphs,
          ].join('\n\n'),
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text(Copy.shareFailed)));
        }
      } finally {
        if (context.mounted) isSharing.value = false;
      }
    }

    void setFontSize(double value) {
      fontSize.value = value
          .clamp(FontSizeStore.minimumFontSize, FontSizeStore.maximumFontSize)
          .toDouble();
    }

    void changeFontSize(double delta) {
      setFontSize(fontSize.value! + delta);
      fontSizeStore.saveFontSize(fontSize.value!);
    }

    double touchSpan() => (touches.values.first - touches.values.last).distance;

    void trackTouch(PointerDownEvent event) {
      if (touches.isEmpty) pinched.value = false;
      if (event.kind != PointerDeviceKind.touch || touches.length == 2) return;
      touches[event.pointer] = event.localPosition;
      if (touches.length == 2 && touchSpan() > 0) {
        pinch.value = (span: touchSpan(), fontSize: fontSize.value!);
        pinched.value = true;
      }
    }

    void resizeWithPinch(PointerMoveEvent event) {
      if (!touches.containsKey(event.pointer)) return;
      touches[event.pointer] = event.localPosition;
      final start = pinch.value;
      if (start == null) return;
      setFontSize(start.fontSize * touchSpan() / start.span);
    }

    void endTouch(PointerEvent event) {
      if (touches.remove(event.pointer) == null) return;
      final start = pinch.value;
      pinch.value = null;
      final size = fontSize.value!;
      if (start != null && start.fontSize != size) {
        fontSizeStore.saveFontSize(size);
      }
    }

    final canResize = prayer != null && fontSize.value != null && font != null;
    final inset = embedded ? 40.0 : 16.0;
    final colors = VavakaColors.of(context);
    final highlight = searchHighlight?.value;
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => anchor.catchUp?.call(),
      );
      return null;
    }, [pinch.value == null]);
    Widget card(double size) => _PrayerCard(
      prayer: prayer!,
      fontSize: size,
      fontFamily: font!.family,
      highlight: highlight?.prayerId == prayerId ? highlight : null,
      pinched: pinched,
      anchor: anchor,
      focused: highlightFocused.value,
      onClearHighlight: () => searchHighlight?.value = null,
    );

    return VavakaScaffold(
      appBar: VavakaAppBar(
        leading: embedded
            ? null
            : BackAction(
                label: categoryName,
                onPressed:
                    onBack ??
                    (() => context.canPop()
                        ? context.pop()
                        : context.go(
                            prayer == null
                                ? '/'
                                : '/categories/${prayer.category}',
                          )),
              ),
        title: embedded
            ? Text(
                categoryName == null ? '' : 'Sokajy: $categoryName',
                style: VavakaText.action.copyWith(color: colors.textSecondary),
              )
            : const BrandLockup(),
        actions: [
          if (prayer != null ||
              snapshot.connectionState != ConnectionState.done)
            BookmarkStar(
              bookmarks: bookmarks,
              prayerId: prayerId,
              size: navigationIconSize(context, 24),
            ),
          PopupMenuButton<void>(
            tooltip: Copy.moreOptions,
            enabled: prayer != null,
            icon: Icon(Icons.more_vert, size: navigationIconSize(context, 24)),
            position: PopupMenuPosition.under,
            offset: const Offset(0, 12),
            clipBehavior: Clip.antiAlias,
            constraints: const BoxConstraints(minWidth: 144),
            itemBuilder: (context) => [
              _menuItem(
                colors,
                icon: Icons.share_outlined,
                label: 'Zarao',
                onTap: isSharing.value ? null : () => share(prayer!),
              ),
            ],
          ),
        ],
      ),
      body: (context) => switch (snapshot) {
        AsyncSnapshot(:final error?) => ErrorMessage(error: error),
        AsyncSnapshot(connectionState: ConnectionState.done)
            when prayer == null =>
          const Center(child: Text(Copy.prayerNotFound)),
        _ when !canResize => const SizedBox.shrink(),
        // Observe two touches without competing with the reader's drag gesture.
        _ => FocusableActionDetector(
          // Outside the list, which would otherwise scroll to an end of the
          // prayer when it gets the focus.
          enabled: highlight?.prayerId == prayerId,
          includeFocusSemantics: false,
          focusNode: highlightFocus,
          actions: {
            if (highlightFocused.value) ...{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) => anchor.openMenu?.call(),
              ),
              // What Enter sends on the web.
              ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                onInvoke: (_) => anchor.openMenu?.call(),
              ),
            },
          },
          child: Listener(
            onPointerDown: trackTouch,
            onPointerMove: resizeWithPinch,
            onPointerUp: endTouch,
            onPointerCancel: endTouch,
            child: ListView(
              physics: _AnchoredScrollPhysics(
                anchor,
                parent: pinch.value == null
                    // What a list uses by default: short prayers scroll too.
                    ? const AlwaysScrollableScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                inset + MediaQuery.paddingOf(context).left,
                anchor.contentTop =
                    MediaQuery.paddingOf(context).top + (embedded ? 48 : 16),
                inset + MediaQuery.paddingOf(context).right,
                MediaQuery.paddingOf(context).bottom + 16,
              ),
              children: [
                if (MediaQuery.disableAnimationsOf(context))
                  card(fontSize.value!)
                else
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: fontSize.value!),
                    // A pinch already moves continuously with the user's fingers.
                    duration: pinch.value == null
                        ? _fontSizeAnimationDuration
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    builder: (context, size, _) => card(size),
                  ),
              ],
            ),
          ),
        ),
      },
      bottomNavigationBar: SafeArea(
        top: false,
        left: false,
        right: false,
        // Side insets are added to the margin, matching the prayer text above.
        minimum: EdgeInsets.fromLTRB(
          inset + MediaQuery.paddingOf(context).left,
          0,
          inset + MediaQuery.paddingOf(context).right,
          20,
        ),
        // Only the button takes touches; the prayer scrolls beside it.
        child: Align(
          alignment: AlignmentDirectional.bottomEnd,
          heightFactor: 1,
          child: _TextOptionsButton(
            enabled: canResize,
            panel: _TextOptionsPanel(
              fontSize: fontSize,
              onResize: changeFontSize,
              readerFont: readerFont,
            ),
          ),
        ),
      ),
    );
  }
}

PopupMenuItem<void> _menuItem(
  VavakaColors colors, {
  required IconData icon,
  required String label,
  required VoidCallback? onTap,
}) => PopupMenuItem(
  enabled: onTap != null,
  onTap: onTap,
  padding: const EdgeInsets.symmetric(horizontal: 12),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 20,
        color: onTap == null ? colors.textMuted : colors.textSecondary,
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          label,
          style: VavakaText.callout.copyWith(
            color: onTap == null ? colors.textMuted : colors.text,
          ),
        ),
      ),
    ],
  ),
);

/// The lines of each match in the prayer. A match split between two widgets
/// counts once, so resizing the text never changes how many there are.
List<(RenderParagraph, List<Rect>)> _findHighlights(RenderObject root) {
  final matches = <(RenderParagraph, List<Rect>)>[];
  void visit(RenderObject node) {
    if (node is RenderParagraph) {
      var offset = 0;
      node.text.visitChildren((span) {
        if (span is! TextSpan) return true;
        final end = offset + (span.text?.length ?? 0);
        if (span is HighlightSpan && !span.continued) {
          final boxes = node.getBoxesForSelection(
            TextSelection(baseOffset: offset, extentOffset: end),
          );
          if (boxes.isNotEmpty) {
            matches.add((node, [for (final box in boxes) box.toRect()]));
          }
        }
        offset = end;
        return true;
      });
    }
    node.visitChildren(visit);
  }

  visit(root);
  return matches;
}

/// Links the screen to the matches in its prayer card. It remembers where they
/// are, so the one being read can stay in place when the text is resized.
class _HighlightAnchor {
  /// Scrolls to the first match unless one is already on screen.
  VoidCallback? ensureVisible;

  /// Corrects a resize in the same frame as a pinch starts or ends, which the
  /// list misses because its scroll physics change then.
  VoidCallback? catchUp;

  /// Opens the menu beside a match, for the keyboard.
  VoidCallback? openMenu;

  /// Where the prayer card starts in the list, below the app bar.
  double contentTop = 0;

  /// Measures where every match is within the prayer card.
  List<({double top, double bottom})> Function()? measure;
  List<({double top, double bottom})> _places = const [];

  void remember() => _places = measure?.call() ?? const [];

  /// How far the match nearest the reading position has moved since the last
  /// layout: 0 when none was on screen.
  double takeShift(ScrollMetrics old) {
    final before = _places;
    remember();
    if (before.length != _places.length) return 0;
    final reading = old.viewportDimension * _highlightAlignment;
    double? nearest;
    var shift = 0.0;
    for (final (index, place) in before.indexed) {
      final y = contentTop + place.top - old.pixels;
      final bottom = contentTop + place.bottom - old.pixels;
      if (bottom <= 0 || y >= old.viewportDimension) continue;
      final distance = (y - reading).abs();
      if (nearest != null && distance >= nearest) continue;
      nearest = distance;
      shift = _places[index].top - place.top;
    }
    return shift;
  }
}

/// Corrects the offset during layout, so the match doesn't jump for a frame.
class _AnchoredScrollPhysics extends ScrollPhysics {
  const _AnchoredScrollPhysics(this.anchor, {super.parent});

  final _HighlightAnchor anchor;

  @override
  _AnchoredScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _AnchoredScrollPhysics(anchor, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    final shift = anchor.takeShift(oldPosition);
    if (shift == 0 || oldPosition.outOfRange) {
      return super.adjustPositionForNewDimensions(
        oldPosition: oldPosition,
        newPosition: newPosition,
        isScrolling: isScrolling,
        velocity: velocity,
      );
    }
    return (newPosition.pixels + shift).clamp(
      newPosition.minScrollExtent,
      newPosition.maxScrollExtent,
    );
  }
}

/// A third of the way down, clear of the app bar and the text options button.
const _highlightAlignment = 0.3;

/// Scrolls the first match into view.
void _revealHighlight(BuildContext context) {
  final matches = _findHighlights(context.findRenderObject()!);
  if (matches.isEmpty) return;
  final (paragraph, lines) = matches.first;
  final position = Scrollable.of(context).position;
  final target = RenderAbstractViewport.of(
    paragraph,
  ).getOffsetToReveal(paragraph, _highlightAlignment, rect: lines.first).offset;
  position.jumpTo(
    target.clamp(position.minScrollExtent, position.maxScrollExtent),
  );
}

class _PrayerCard extends HookWidget {
  const _PrayerCard({
    required this.prayer,
    required this.fontSize,
    required this.fontFamily,
    required this.highlight,
    required this.pinched,
    required this.anchor,
    required this.focused,
    required this.onClearHighlight,
  });

  final Prayer prayer;
  final double fontSize;
  final String fontFamily;
  final SearchHighlight? highlight;

  /// Whether the latest touch was a pinch, which is not a tap on a match.
  final ObjectRef<bool> pinched;
  final _HighlightAnchor anchor;

  /// Whether the matches have the keyboard focus, as a single stop.
  final bool focused;
  final VoidCallback onClearHighlight;

  @override
  Widget build(BuildContext context) {
    final selection = useMemoized(_PrayerSelectionDelegate.new);
    useEffect(() => selection.dispose, [selection]);
    final colors = VavakaColors.of(context);

    void showHighlightMenu(Offset position) {
      final overlay =
          Navigator.of(context).overlay!.context.findRenderObject()!
              as RenderBox;
      final origin = overlay.globalToLocal(position) + const Offset(0, 12);
      showMenu<void>(
        context: context,
        position: RelativeRect.fromSize(origin & Size.zero, overlay.size),
        clipBehavior: Clip.antiAlias,
        items: [
          _menuItem(
            colors,
            icon: Icons.close,
            label: Copy.clearHighlight,
            onTap: onClearHighlight,
          ),
        ],
      );
    }

    final tap = useMemoized(TapGestureRecognizer.new);
    useEffect(() => tap.dispose, [tap]);
    tap.onTapUp = (details) {
      if (!pinched.value) showHighlightMenu(details.globalPosition);
    };
    // The bottom of the first match within the visible part of the list.
    Offset? visibleMatch() {
      final viewport =
          Scrollable.of(context).context.findRenderObject()! as RenderBox;
      final visible = MediaQuery.paddingOf(
        context,
      ).deflateRect(viewport.localToGlobal(Offset.zero) & viewport.size);
      for (final (paragraph, lines) in _findHighlights(
        context.findRenderObject()!,
      )) {
        final position = paragraph.localToGlobal(lines.first.bottomLeft);
        if (visible.contains(position)) return position;
      }
      return null;
    }

    anchor
      ..ensureVisible = () {
        if (!context.mounted) return;
        if (visibleMatch() != null) return;
        _revealHighlight(context);
        anchor.remember();
      }
      ..catchUp = () {
        if (!context.mounted) return;
        final position = Scrollable.of(context).position;
        final shift = anchor.takeShift(position);
        if (shift == 0) return;
        position.jumpTo(
          (position.pixels + shift).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
      ..openMenu = () {
        anchor.ensureVisible!();
        // After the scroll is laid out, where the match now is.
        WidgetsBinding.instance
          ..addPostFrameCallback((_) {
            if (!context.mounted) return;
            final position = visibleMatch();
            if (position != null) showHighlightMenu(position);
          })
          ..ensureVisualUpdate();
      };
    anchor.measure = () {
      if (!context.mounted) return const [];
      final card = context.findRenderObject()!;
      return [
        for (final (paragraph, lines) in _findHighlights(card))
          (
            top: paragraph
                .localToGlobal(lines.first.topLeft, ancestor: card)
                .dy,
            bottom: paragraph
                .localToGlobal(lines.last.bottomLeft, ancestor: card)
                .dy,
          ),
      ];
    };
    useEffect(() {
      if (highlight == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        _revealHighlight(context);
        anchor.remember();
      });
      return null;
    }, [highlight]);
    final pattern = searchPattern(highlight?.query ?? '');
    final highlightStyle = searchHighlightStyle(colors, focused: focused);
    TextSpan highlighted(String text) => TextSpan(
      children: highlightSpans(
        text,
        pattern,
        style: highlightStyle,
        recognizer: tap,
      ),
    );
    // Recognizers would split the text into links for screen readers. Read it
    // whole instead, with clearing the highlight as its action.
    Widget accessible(String text, Widget child, {String? label}) =>
        pattern == null || !pattern.hasMatch(text)
        ? child
        : Semantics(
            label: label ?? text,
            hint: Copy.clearHighlight,
            onTap: onClearHighlight,
            excludeSemantics: true,
            child: child,
          );
    final paragraphStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: 1.7,
      color: colors.readerText,
    );
    // Instructions and footnotes read as asides, not as prayer text.
    final instructionStyle = paragraphStyle.copyWith(
      fontStyle: FontStyle.italic,
      color: colors.textSecondary,
    );
    final instructions = prayer.content.instructions;
    final notes = prayer.notes;
    final dropCapIndex = prayer.dropCap
        ? Iterable.generate(
            prayer.paragraphs.length,
          ).where((index) => !instructions.contains(index)).firstOrNull
        : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            offset: Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: SelectionArea(
          child: SelectionContainer(
            delegate: selection,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (prayer.label case final label?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      header: true,
                      child: accessible(
                        label,
                        Text.rich(
                          highlighted(label),
                          textAlign: TextAlign.center,
                          // Follows the reader's text size, a step above it.
                          style: VavakaText.title.copyWith(
                            fontFamily: fontFamily,
                            fontSize: fontSize * 1.2,
                            color: colors.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (notes != null)
                  accessible(
                    notes,
                    Text.rich(
                      highlighted(notes),
                      textAlign: TextAlign.center,
                      style: instructionStyle,
                    ),
                  ),
                for (final (index, paragraph) in prayer.paragraphs.indexed)
                  Padding(
                    padding: EdgeInsets.only(
                      top: index == 0 && notes == null ? 0 : 18,
                    ),
                    child: accessible(
                      paragraph,
                      index == dropCapIndex
                          ? _DropCapParagraph(
                              text: paragraph,
                              style: paragraphStyle,
                              pattern: pattern,
                              highlightStyle: highlightStyle,
                              recognizer: tap,
                            )
                          : Text.rich(
                              highlighted(paragraph),
                              style: instructions.contains(index)
                                  ? instructionStyle
                                  : paragraphStyle,
                            ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: accessible(
                    prayer.author,
                    Text.rich(
                      TextSpan(
                        text: '— ',
                        children: [highlighted(prayer.author)],
                      ),
                      textAlign: TextAlign.right,
                      style: VavakaText.attribution.copyWith(
                        fontFamily: fontFamily,
                        color: colors.text,
                      ),
                    ),
                    label: '— ${prayer.author}',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DropCapParagraph extends HookWidget {
  const _DropCapParagraph({
    required this.text,
    required this.style,
    required this.pattern,
    required this.highlightStyle,
    required this.recognizer,
  });

  final String text;
  final TextStyle style;

  /// Search matches to highlight, which open a menu through [recognizer].
  final RegExp? pattern;
  final TextStyle highlightStyle;
  final GestureRecognizer recognizer;

  @override
  Widget build(BuildContext context) {
    final selection = useMemoized(
      () => _PrayerSelectionDelegate(separator: ''),
    );
    useEffect(() => selection.dispose, [selection]);
    List<TextSpan> spans(int start, [int? end]) => highlightSpans(
      text,
      pattern,
      style: highlightStyle,
      recognizer: recognizer,
      start: start,
      end: end,
    );
    final plain = Text.rich(TextSpan(children: spans(0)), style: style);
    if (text.isEmpty || text.startsWith(RegExp(r'\s'))) return plain;

    final initial = text.characters.first;
    if (initial.length == text.length) return plain;

    final textScaler = MediaQuery.textScalerOf(context);
    final scaledFontSize = textScaler.scale(style.fontSize!);
    final capStyle = style.copyWith(
      fontSize: scaledFontSize * 3.6,
      fontWeight: FontWeight.w600,
      height: 1,
      color: VavakaColors.of(context).accent,
    );
    // Keep the initial in the selectable word while drawing it at drop-cap size.
    final initialSpan = TextSpan(
      text: initial,
      style: const TextStyle(fontSize: 0.01, color: Colors.transparent),
    );
    TextSpan openingSpan([int? end]) =>
        TextSpan(children: [initialSpan, ...spans(initial.length, end)]);

    final direction = Directionality.of(context);
    final defaults = DefaultTextStyle.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final gap = scaledFontSize / 4;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cap = TextPainter(
          text: TextSpan(text: initial, style: defaults.style.merge(capStyle)),
          textDirection: direction,
          locale: locale,
        )..layout();
        final inset = cap.width + gap;
        final capBaseline = cap.computeDistanceToActualBaseline(
          TextBaseline.alphabetic,
        );
        cap.dispose();
        final openingWidth = constraints.maxWidth - inset;
        if (openingWidth < scaledFontSize * 3) return plain;

        final opening = TextPainter(
          text: TextSpan(
            style: defaults.style.merge(style),
            children: [openingSpan()],
          ),
          textDirection: direction,
          textScaler: textScaler,
          locale: locale,
          textHeightBehavior: defaults.textHeightBehavior,
        )..layout(maxWidth: openingWidth);
        final lines = opening.computeLineMetrics();
        // The third line's first character. Not via getLineBoundary: on web
        // it returns the previous line for a position at a line start.
        final split = lines.length > 2
            ? opening
                  .getPositionForOffset(
                    Offset(
                      direction == TextDirection.ltr ? 0 : openingWidth,
                      lines[2].baseline,
                    ),
                  )
                  .offset
            : text.length;
        final baseline = lines.length > 1
            ? lines[1].baseline
            : lines.first.baseline + lines.first.height;
        opening.dispose();
        if (split <= initial.length) return plain;

        return SelectionContainer(
          delegate: selection,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: inset,
                      bottom: lines.length == 1 ? lines.first.height : 0,
                    ),
                    child: Text.rich(
                      openingSpan(split),
                      style: style,
                      maxLines: 2,
                    ),
                  ),
                  PositionedDirectional(
                    start: 0,
                    top: baseline - capBaseline,
                    child: ExcludeSemantics(
                      child: SelectionContainer.disabled(
                        child: Text.rich(
                          TextSpan(
                            children: highlightSpans(
                              text,
                              pattern,
                              // Keeps the initial's own color.
                              style: TextStyle(
                                backgroundColor: highlightStyle.backgroundColor,
                                decoration: highlightStyle.decoration,
                                decorationThickness:
                                    highlightStyle.decorationThickness,
                              ),
                              recognizer: recognizer,
                              end: initial.length,
                            ),
                          ),
                          style: capStyle,
                          textScaler: TextScaler.noScaling,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (split < text.length)
                Text.rich(TextSpan(children: spans(split)), style: style),
            ],
          ),
        );
      },
    );
  }
}

class _PrayerSelectionDelegate extends StaticSelectionContainerDelegate {
  _PrayerSelectionDelegate({this.separator = '\n\n'});

  final String separator;

  @override
  SelectedContent? getSelectedContent() {
    // The visible spacing between text widgets is absent from selection text.
    final passages = [
      for (final selectable in selectables)
        if (selectable.getSelectedContent() case final SelectedContent passage)
          passage.plainText,
    ];
    return passages.isEmpty
        ? null
        : SelectedContent(plainText: passages.join(separator));
  }
}

/// The text options, over the [_TextOptionsButton] that opens them. They stay
/// open while the prayer behind changes; a tap outside closes them.
class _TextOptionsPanel extends PopupMenuEntry<void> {
  const _TextOptionsPanel({
    required this.fontSize,
    required this.onResize,
    required this.readerFont,
  });

  final ValueListenable<double?> fontSize;
  final ValueChanged<double> onResize;
  final ReaderFontChoice readerFont;

  /// Only places the menu around an initial value, which this one lacks.
  @override
  double get height => kMinInteractiveDimension;

  @override
  bool represents(void value) => false;

  @override
  State<_TextOptionsPanel> createState() => _TextOptionsPanelState();
}

class _TextOptionsPanelState extends State<_TextOptionsPanel> {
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
      onPressed: enabled ? () => widget.onResize(delta) : null,
      icon: Text(
        label,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: enabled ? colors.text : colors.textSecondary,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: ListenableBuilder(
        listenable: Listenable.merge([widget.fontSize, widget.readerFont]),
        builder: (context, _) {
          final size = widget.fontSize.value!;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
              ),
              const SizedBox(height: 8),
              SegmentedButton<ReaderFont>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  foregroundColor: colors.text,
                  selectedForegroundColor: colors.background,
                  selectedBackgroundColor: colors.accentText,
                  side: BorderSide(color: colors.dividerStrong),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                segments: [
                  for (final font in ReaderFont.values)
                    ButtonSegment(
                      value: font,
                      label: Text(
                        font.label,
                        style: TextStyle(fontFamily: font.family, fontSize: 16),
                      ),
                    ),
                ],
                selected: {widget.readerFont.value!},
                onSelectionChanged: (fonts) =>
                    widget.readerFont.choose(fonts.single),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Floats over the end of the page and expands into the [_TextOptionsPanel].
class _TextOptionsButton extends StatelessWidget {
  const _TextOptionsButton({required this.enabled, required this.panel});

  final bool enabled;
  final _TextOptionsPanel panel;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    return FrostedSurface(
      tint: colors.surfaceRaised,
      tintOpacity: isLight ? 0.86 : 0.80,
      borderRadius: const BorderRadius.all(Radius.circular(28)),
      child: SizedBox.square(
        dimension: 56,
        child: PopupMenuButton<void>(
          tooltip: Copy.textOptions,
          enabled: enabled,
          clipBehavior: Clip.antiAlias,
          constraints: const BoxConstraints(minWidth: 248, maxWidth: 320),
          icon: Text(
            'Aa',
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.4),
            style: TextStyle(
              fontFamily: readingFont,
              fontSize: 22,
              height: 1,
              fontWeight: FontWeight.w600,
              color: enabled ? colors.text : colors.textSecondary,
            ),
          ),
          itemBuilder: (context) => [panel],
        ),
      ),
    );
  }
}
