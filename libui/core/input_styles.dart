import 'package:material_ui/material_ui.dart';

void unfocusOnTapOutside(PointerDownEvent _) {
  FocusManager.instance.primaryFocus?.unfocus();
}

const appInputTextStyle = TextStyle(
  color: Color(0xFF19191D),
  fontSize: 16,
  fontWeight: FontWeight.w400,
  letterSpacing: 0.44,
  fontFamily: 'NotoSansKhmer',
);

class AppInputFocusGlow extends StatefulWidget {
  const AppInputFocusGlow({
    required this.child,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final bool enabled;

  @override
  State<AppInputFocusGlow> createState() => _AppInputFocusGlowState();
}

class _AppInputFocusGlowState extends State<AppInputFocusGlow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final focusColor = Theme.of(context).colorScheme.primary;
    return Focus(
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: _focused && widget.enabled
              ? [
                  BoxShadow(
                    color: focusColor.withValues(alpha: 0.24),
                    blurRadius: 16,
                  ),
                  BoxShadow(
                    color: focusColor.withValues(alpha: 0.48),
                    blurRadius: 4,
                  ),
                ]
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}
