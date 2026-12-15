import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../copy.dart';
import '../theme.dart';
import 'frosted_surface.dart';
import 'text_overflows.dart';

/// Lets content scroll behind the app bar.
/// The body builder receives padding for the bar and system UI.
class VavakaScaffold extends StatelessWidget {
  const VavakaScaffold({super.key, required this.appBar, required this.body});

  final VavakaAppBar appBar;
  final WidgetBuilder body;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: appBar,
    body: Builder(builder: body),
  );
}

/// App bar from the Figma "AppBar" component: an optional leading control, a
/// [title] and optional trailing actions. The title is a [PageTitle], the
/// [BrandLockup] on the home page, or a labelled [BackAction], which starts at
/// the edge in place of a leading control.
class VavakaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const VavakaAppBar({
    super.key,
    this.leading,
    required this.title,
    this.actions = const [],
  });

  final Widget? leading;
  final Widget title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(appBarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The wide list pane starts its titles at the edge instead.
    final centered =
        title is! BackAction && (theme.appBarTheme.centerTitle ?? true);
    return AppBar(
      backgroundColor: Colors.transparent,
      systemOverlayStyle:
          theme.appBarTheme.systemOverlayStyle ??
          (theme.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark),
      flexibleSpace: FrostedSurface(
        tint:
            theme.appBarTheme.backgroundColor ??
            VavakaColors.of(context).surface,
        child: const SizedBox.expand(),
      ),
      automaticallyImplyLeading: false,
      leadingWidth: 60,
      leading: leading == null
          ? null
          : Align(alignment: AlignmentDirectional.centerStart, child: leading),
      centerTitle: centered,
      titleSpacing: switch (title) {
        // Lines the chevron's stroke up with the prayer titles below:
        // 4 + 12 button padding + 8 glyph inset = 16 + 8 row padding.
        BackAction() => 4,
        _ => leading == null ? 16 : 0,
      },
      title: title,
      // Otherwise the back button is announced as a heading.
      excludeHeaderSemantics: title is BackAction,
      actions: [
        ...actions,
        // As wide as the leading control, so long titles stay centered.
        SizedBox(
          width: !centered || leading == null
              ? 8
              : actions.isEmpty
              ? 60
              : 12,
        ),
      ],
    );
  }
}

/// The name of the page, on two lines when it is long, and smaller when that
/// is not enough. What is still cut off shows in full in a tooltip.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.style = const TextStyle()});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final full = DefaultTextStyle.of(context).style.merge(style);
      bool overflows(TextStyle style) => textOverflows(
        context,
        text,
        style,
        maxWidth: constraints.maxWidth,
        maxLines: 2,
      );
      final fitted = [
        full,
        for (final size in [17.0, 15.0])
          if (size < full.fontSize!) full.copyWith(fontSize: size),
      ];
      final fitting = fitted.where((style) => !overflows(style)).firstOrNull;
      final title = Text(
        text,
        maxLines: 2,
        softWrap: true,
        textAlign: (Theme.of(context).appBarTheme.centerTitle ?? true)
            ? TextAlign.center
            : TextAlign.start,
        style: fitting ?? fitted.last,
      );
      return fitting == null
          ? Tooltip(message: text, excludeFromSemantics: true, child: title)
          : title;
    },
  );
}

/// The logo and app name, for the home page only.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key});

  @override
  Widget build(BuildContext context) {
    final size = navigationIconSize(context, 28);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Image.asset(
            'assets/images/logo.png',
            width: size,
            height: size,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'Vavaka',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VavakaText.barTitle.copyWith(
              color: VavakaColors.of(context).text,
            ),
          ),
        ),
      ],
    );
  }
}

/// Back chevron with an optional context label, e.g. the category name.
/// A label cut off with an ellipsis shows in full in a tooltip, on hover or
/// long-press.
class BackAction extends StatelessWidget {
  const BackAction({
    super.key,
    required this.onPressed,
    this.label,
    this.maxLines = 1,
  });

  final VoidCallback onPressed;
  final String? label;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final color = VavakaColors.of(context).text;
    return Semantics(
      button: true,
      label: Copy.back,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: kMinInteractiveDimension,
            minHeight: kMinInteractiveDimension,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.chevron_left,
                  size: navigationIconSize(context, appBarIconSize),
                  color: color,
                ),
                if (label != null) ...[
                  const SizedBox(width: 4),
                  Flexible(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final style = VavakaText.barLabel.copyWith(
                          color: color,
                        );
                        final text = Text(
                          label!,
                          maxLines: maxLines,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        );
                        final overflows = textOverflows(
                          context,
                          label!,
                          style,
                          maxWidth: constraints.maxWidth,
                          maxLines: maxLines,
                        );
                        return overflows
                            ? Tooltip(
                                message: label,
                                excludeFromSemantics: true,
                                child: text,
                              )
                            : text;
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
