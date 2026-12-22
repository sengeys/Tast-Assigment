import 'package:material_ui/material_ui.dart';

class AppButton extends StatelessWidget {
  const AppButton({
    required this.onPressed,
    required this.child,
    this.style,
    super.key,
  }) : icon = null;

  const AppButton.icon({
    required this.onPressed,
    required this.icon,
    required Widget label,
    this.style,
    super.key,
  }) : child = label;

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) {
    final buttonIcon = icon;
    if (buttonIcon == null) {
      return FilledButton(
        key: key,
        onPressed: onPressed,
        style: style,
        child: child,
      );
    }

    return FilledButton.icon(
      key: key,
      onPressed: onPressed,
      style: style,
      icon: buttonIcon,
      label: child,
    );
  }
}
