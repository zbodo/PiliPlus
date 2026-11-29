import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Paints glass behind an existing control without sizing or handling input.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.color,
    required this.child,
    this.radius = 0,
  });

  final Color color;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.biggest.isEmpty) return const SizedBox.shrink();
                return GlassContainer(
                  quality: GlassQuality.standard,
                  useOwnLayer: true,
                  clipBehavior: Clip.hardEdge,
                  shape: LiquidRoundedRectangle(borderRadius: radius),
                  settings: LiquidGlassSettings(
                    glassColor: color.withValues(alpha: color.a * 0.72),
                  ),
                );
              },
            ),
          ),
        ),
        child,
      ],
    );
  }
}
