import 'package:flutter/material.dart';

import '../platform/browser_history.dart';

/// Page transitions that are skipped when the browser itself went back or
/// forward: Safari's edge swipe has already animated the change, and playing
/// the app's own transition after it looks like a second navigation.
class HistoryAwareTransitionsBuilder extends PageTransitionsBuilder {
  const HistoryAwareTransitionsBuilder(
    this.inner, {
    this.browserNavigated = browserJustNavigated,
  });

  final PageTransitionsBuilder inner;
  final bool Function() browserNavigated;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _SkipOnBrowserNavigation(
    animation: animation,
    secondaryAnimation: secondaryAnimation,
    browserNavigated: browserNavigated,
    builder: (animation, secondaryAnimation) => inner.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    ),
  );
}

class _SkipOnBrowserNavigation extends StatefulWidget {
  const _SkipOnBrowserNavigation({
    required this.animation,
    required this.secondaryAnimation,
    required this.browserNavigated,
    required this.builder,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final bool Function() browserNavigated;
  final Widget Function(Animation<double>, Animation<double>) builder;

  @override
  State<_SkipOnBrowserNavigation> createState() =>
      _SkipOnBrowserNavigationState();
}

class _SkipOnBrowserNavigationState extends State<_SkipOnBrowserNavigation> {
  // While set, the animation is shown at its end instead.
  Animation<double>? _primaryEnd;
  Animation<double>? _secondaryEnd;

  static Animation<double>? _end(AnimationStatus status) => switch (status) {
    AnimationStatus.forward => kAlwaysCompleteAnimation,
    AnimationStatus.reverse => kAlwaysDismissedAnimation,
    _ => null,
  };

  Animation<double>? _skipTo(AnimationStatus status) =>
      status.isAnimating && widget.browserNavigated() ? _end(status) : null;

  void _primaryChanged(AnimationStatus status) {
    final end = _skipTo(status);
    if (end != _primaryEnd) setState(() => _primaryEnd = end);
  }

  void _secondaryChanged(AnimationStatus status) {
    final end = _skipTo(status);
    if (end != _secondaryEnd) setState(() => _secondaryEnd = end);
  }

  @override
  void initState() {
    super.initState();
    // A page the browser goes forward to starts out already animating.
    _primaryEnd = _skipTo(widget.animation.status);
    _secondaryEnd = _skipTo(widget.secondaryAnimation.status);
    widget.animation.addStatusListener(_primaryChanged);
    widget.secondaryAnimation.addStatusListener(_secondaryChanged);
  }

  @override
  void didUpdateWidget(_SkipOnBrowserNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_primaryChanged);
      widget.animation.addStatusListener(_primaryChanged);
    }
    if (oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      oldWidget.secondaryAnimation.removeStatusListener(_secondaryChanged);
      widget.secondaryAnimation.addStatusListener(_secondaryChanged);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_primaryChanged);
    widget.secondaryAnimation.removeStatusListener(_secondaryChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    _primaryEnd ?? widget.animation,
    _secondaryEnd ?? widget.secondaryAnimation,
  );
}
