import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';

import '../copy.dart';
import '../data/font_size_store.dart';
import '../data/models/prayer.dart';
import '../data/prayer_lists.dart';
import '../data/prayer_repository.dart';
import '../data/prayer_sharer.dart';
import '../theme.dart';
import '../widgets/error_message.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/prayer_row.dart';
import '../widgets/vavaka_app_bar.dart';

class PrayerDetailScreen extends HookWidget {
  const PrayerDetailScreen({
    super.key,
    required this.repository,
    required this.bookmarks,
    required this.recentPrayers,
    required this.fontSizeStore,
    this.sharedFontSize,
    this.prayerSharer = const PlatformPrayerSharer(),
    required this.prayerId,
    this.embedded = false,
    this.onBack,
  });

  final PrayerRepository repository;
  final Bookmarks bookmarks;
  final RecentPrayers recentPrayers;
  final FontSizeStore fontSizeStore;
  final ValueNotifier<double?>? sharedFontSize;
  final PrayerSharer prayerSharer;
  final String prayerId;

  /// Shown in the tablet detail pane: no back navigation, category as title.
  final bool embedded;
  final VoidCallback? onBack;

  static const _fontSizeStep = 2.0;
  static const _fontSizeAnimationDuration = Duration(milliseconds: 140);

  @override
  Widget build(BuildContext context) {
    final localFontSize = useState<double?>(null);
    final fontSize = sharedFontSize ?? localFontSize;
    useValueListenable(fontSize);
    final touches = useRef(<int, Offset>{}).value;
    final pinch = useState<({double span, double fontSize})?>(null);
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
      if (event.kind != PointerDeviceKind.touch || touches.length == 2) return;
      touches[event.pointer] = event.localPosition;
      if (touches.length == 2 && touchSpan() > 0) {
        pinch.value = (span: touchSpan(), fontSize: fontSize.value!);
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

    final canResize = prayer != null && fontSize.value != null;
    final inset = embedded ? 40.0 : 16.0;
    final colors = VavakaColors.of(context);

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
            color: colors.surface,
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.black.withValues(alpha: 0.12),
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: colors.divider),
            ),
            clipBehavior: Clip.antiAlias,
            constraints: const BoxConstraints(minWidth: 144),
            menuPadding: EdgeInsets.zero,
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: !isSharing.value,
                onTap: () => share(prayer!),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.share_outlined,
                      size: 20,
                      color: isSharing.value
                          ? colors.textMuted
                          : colors.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Zarao',
                      style: VavakaText.callout.copyWith(
                        color: isSharing.value ? colors.textMuted : colors.text,
                      ),
                    ),
                  ],
                ),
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
        _ when prayer == null || fontSize.value == null =>
          const SizedBox.shrink(),
        // Observe two touches without competing with the reader's drag gesture.
        _ => Listener(
          onPointerDown: trackTouch,
          onPointerMove: resizeWithPinch,
          onPointerUp: endTouch,
          onPointerCancel: endTouch,
          child: ListView(
            physics: pinch.value == null
                ? null
                : const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              inset + MediaQuery.paddingOf(context).left,
              MediaQuery.paddingOf(context).top + (embedded ? 48 : 16),
              inset + MediaQuery.paddingOf(context).right,
              MediaQuery.paddingOf(context).bottom + 16,
            ),
            children: [
              if (MediaQuery.disableAnimationsOf(context))
                _PrayerCard(prayer: prayer, fontSize: fontSize.value!)
              else
                TweenAnimationBuilder<double>(
                  tween: Tween(end: fontSize.value!),
                  // A pinch already moves continuously with the user's fingers.
                  duration: pinch.value == null
                      ? _fontSizeAnimationDuration
                      : Duration.zero,
                  curve: Curves.easeOutCubic,
                  builder: (context, size, _) =>
                      _PrayerCard(prayer: prayer, fontSize: size),
                ),
            ],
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
        child: _FontSizeBar(
          fontSize: fontSize.value,
          onDecrease:
              canResize && fontSize.value! > FontSizeStore.minimumFontSize
              ? () => changeFontSize(-_fontSizeStep)
              : null,
          onIncrease:
              canResize && fontSize.value! < FontSizeStore.maximumFontSize
              ? () => changeFontSize(_fontSizeStep)
              : null,
        ),
      ),
    );
  }
}

class _PrayerCard extends HookWidget {
  const _PrayerCard({required this.prayer, required this.fontSize});

  final Prayer prayer;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final selection = useMemoized(_PrayerSelectionDelegate.new);
    useEffect(() => selection.dispose, [selection]);
    final colors = VavakaColors.of(context);
    final paragraphStyle = TextStyle(
      fontFamily: readingFont,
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
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        // Follows the reader's text size, a step above it.
                        style: VavakaText.title.copyWith(
                          fontSize: fontSize * 1.2,
                          color: colors.text,
                        ),
                      ),
                    ),
                  ),
                if (notes != null)
                  Text(
                    notes,
                    textAlign: TextAlign.center,
                    style: instructionStyle,
                  ),
                for (final (index, paragraph) in prayer.paragraphs.indexed)
                  Padding(
                    padding: EdgeInsets.only(
                      top: index == 0 && notes == null ? 0 : 18,
                    ),
                    child: index == dropCapIndex
                        ? _DropCapParagraph(
                            text: paragraph,
                            style: paragraphStyle,
                          )
                        : Text(
                            paragraph,
                            style: instructions.contains(index)
                                ? instructionStyle
                                : paragraphStyle,
                          ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    '— ${prayer.author}',
                    textAlign: TextAlign.right,
                    style: VavakaText.attribution.copyWith(color: colors.text),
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
  const _DropCapParagraph({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final selection = useMemoized(
      () => _PrayerSelectionDelegate(separator: ''),
    );
    useEffect(() => selection.dispose, [selection]);
    if (text.isEmpty || text.startsWith(RegExp(r'\s'))) {
      return Text(text, style: style);
    }

    final initial = text.characters.first;
    if (initial.length == text.length) return Text(text, style: style);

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
    TextSpan openingSpan(String rest) => TextSpan(
      children: [
        initialSpan,
        TextSpan(text: rest),
      ],
    );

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
        if (openingWidth < scaledFontSize * 3) {
          return Text(text, style: style);
        }

        final opening = TextPainter(
          text: TextSpan(
            style: defaults.style.merge(style),
            children: [openingSpan(text.substring(initial.length))],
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
        if (split <= initial.length) return Text(text, style: style);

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
                      openingSpan(text.substring(initial.length, split)),
                      style: style,
                      maxLines: 2,
                    ),
                  ),
                  PositionedDirectional(
                    start: 0,
                    top: baseline - capBaseline,
                    child: ExcludeSemantics(
                      child: SelectionContainer.disabled(
                        child: Text(
                          initial,
                          style: capStyle,
                          textScaler: TextScaler.noScaling,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (split < text.length)
                Text(text.substring(split), style: style),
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

class _FontSizeBar extends StatelessWidget {
  const _FontSizeBar({
    required this.fontSize,
    required this.onDecrease,
    required this.onIncrease,
  });

  final double? fontSize;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    TextStyle labelStyle(VoidCallback? onPressed) => TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: onPressed == null ? colors.textSecondary : colors.text,
    );

    return FrostedSurface(
      tint: colors.surfaceRaised,
      tintOpacity: isLight ? 0.86 : 0.80,
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: Copy.decreaseTextSize,
              onPressed: onDecrease,
              icon: Text('A−', style: labelStyle(onDecrease)),
            ),
            Text(
              fontSize?.round().toString() ?? '',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: colors.text,
              ),
            ),
            IconButton(
              tooltip: Copy.increaseTextSize,
              onPressed: onIncrease,
              icon: Text('A+', style: labelStyle(onIncrease)),
            ),
          ],
        ),
      ),
    );
  }
}
