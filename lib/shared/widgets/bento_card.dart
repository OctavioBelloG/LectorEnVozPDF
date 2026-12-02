import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Tarjeta base del estilo Bento. Si [color] es un acento pastel, el texto
/// interior se fuerza a oscuro para mantener contraste en ambos modos.
class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.child,
    this.color,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(20),
    this.radius = AppTheme.radiusCard,
  });

  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAccent = color != null && AppColors.accents.contains(color);
    final fg = isAccent ? AppColors.onAccent : theme.colorScheme.onSurface;

    return Material(
      color: color ?? theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: padding,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: fg),
            child: IconTheme.merge(
              data: IconThemeData(color: fg),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
