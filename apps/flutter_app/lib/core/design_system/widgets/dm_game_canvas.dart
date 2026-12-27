import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';

/// Shared dark framed canvas surface where individual mini-game engines render.
class DmGameCanvas extends StatelessWidget {
  const DmGameCanvas({
    required this.child,
    this.aspectRatio = 1.0,
    super.key,
  });

  final Widget child;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: DmColors.canvas,
        borderRadius: BorderRadius.circular(DmRadius.xl),
        border: Border.all(color: DmColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: child,
      ),
    );
  }
}

/// Centers content cleanly on desktop web while keeping full width on mobile.
class DmPageContainer extends StatelessWidget {
  const DmPageContainer({
    required this.child,
    this.maxWidth = 880,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
