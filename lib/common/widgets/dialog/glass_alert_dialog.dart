import 'package:PiliPlus/common/widgets/glass_surface.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:material_ui/material_ui.dart';

class GlassAlertDialog extends AlertDialog {
  const GlassAlertDialog({
    super.key,
    super.title,
    super.content,
    super.actions,
    super.constraints,
    super.clipBehavior,
    super.contentPadding,
    super.actionsPadding,
  });

  @override
  Widget build(BuildContext context) {
    final dialog = super.build(context);
    if (!PlatformUtils.supportsLiquidGlass ||
        dialog is! Dialog ||
        dialog.child == null) {
      return dialog;
    }

    // Keep AlertDialog's intrinsic layout, action overflow and route semantics.
    final theme = DialogTheme.of(context);
    final colors = ColorScheme.of(context);
    final shape = dialog.shape ?? theme.shape;
    final radius = shape is RoundedRectangleBorder
        ? shape.borderRadius.resolve(Directionality.of(context)).topLeft.x
        : 28.0;
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: dialog.elevation,
      shadowColor: dialog.shadowColor,
      insetPadding: dialog.insetPadding,
      clipBehavior: dialog.clipBehavior,
      shape: shape,
      alignment: dialog.alignment,
      constraints: dialog.constraints,
      semanticsRole: dialog.semanticsRole,
      child: GlassSurface(
        color: theme.backgroundColor ?? colors.surfaceContainerHigh,
        radius: radius,
        child: dialog.child!,
      ),
    );
  }
}
