import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../copy.dart';
import '../theme.dart';
import 'frosted_surface.dart';
import 'text_overflows.dart';

/// Lets content scroll behind the app bar and any floating bottom bar.
/// The body builder receives padding for the bars and system UI.
class VavakaScaffold extends StatelessWidget {
  const VavakaScaffold({
    super.key,
    required this.appBar,
    required this.body,
    this.bottomNavigationBar,
  });

  final VavakaAppBar appBar;
  final WidgetBuilder body;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: bottomNavigationBar != null,
    extendBodyBehindAppBar: true,
    appBar: appBar,
    body: Builder(builder: body),
    bottomNavigationBar: bottomNavigationBar,
  );
}

/// App bar from the Figma "AppBar" component: an optional leading control,
/// the brand lockup (or a custom [title]), and optional trailing actions.
class VavakaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const VavakaAppBar({
    super.key,
    this.leading,
    this.title = const BrandLockup(),
    this.actions = const [],
    this.titleSpacing = 16,
  });

  final Widget? leading;
  final Widget title;
  final List<Widget> actions;
  final double titleSpacing;

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Only a centered brand needs room balanced around it; the wide list
    // pane starts its title at the edge instead.
    final branded =
        title is BrandLockup && (theme.appBarTheme.centerTitle ?? true);
    final padding = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width - padding.horizontal;
    // Reserve matching space for the reader's two actions and back label.
    final sideWidth = switch (leading) {
      BackAction(label: != null) => (width / 3).clamp(104.0, 140.0),
      _ when actions.length > 1 => 104.0,
      _ => 60.0,
    };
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
      leadingWidth: sideWidth,
      leading: leading == null
          ? null
          : Align(alignment: AlignmentDirectional.centerStart, child: leading),
      titleSpacing: branded ? 0 : titleSpacing,
      title: branded && actions.length > 1
          ? SizedBox(
              width: (width - 2 * sideWidth).clamp(0.0, width),
              child: FittedBox(fit: BoxFit.scaleDown, child: title),
            )
          : title,
      actions: [...actions, const SizedBox(width: 8)],
    );
  }
}

class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key});

  @override
  Widget build(BuildContext context) {
    final size = navigationIconSize(context, 22);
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
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            'Vavaka',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VavakaText.brand.copyWith(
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
                  size: navigationIconSize(context, 24),
                  color: color,
                ),
                if (label != null) ...[
                  const SizedBox(width: 4),
                  Flexible(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final style = VavakaText.action.copyWith(color: color);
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
