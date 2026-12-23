import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/input_styles.dart';

class AppTextField extends StatelessWidget {
  const AppTextField({
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.onTapOutside,
    this.inputFormatters,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.enabled,
    this.readOnly = false,
    this.autofocus = false,
    this.showFocusGlow = true,
    this.obscureText = false,
    this.minLines,
    this.maxLines = 1,
    this.style = appInputTextStyle,
    super.key,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration decoration;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final GestureTapCallback? onTap;
  final TapRegionCallback? onTapOutside;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final bool? enabled;
  final bool readOnly;
  final bool autofocus;
  final bool showFocusGlow;
  final bool obscureText;
  final int? minLines;
  final int? maxLines;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return AppInputFocusGlow(
      enabled: showFocusGlow,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        decoration: appInputDecoration(decoration),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onTap: onTap,
        onTapOutside: onTapOutside ?? unfocusOnTapOutside,
        inputFormatters: inputFormatters,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        autofillHints: autofillHints,
        enabled: enabled,
        readOnly: readOnly,
        autofocus: autofocus,
        obscureText: obscureText,
        minLines: minLines,
        maxLines: maxLines,
        style: style,
      ),
    );
  }
}

class AppTextFormField extends StatelessWidget {
  const AppTextFormField({
    this.controller,
    this.initialValue,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.onChanged,
    this.onSaved,
    this.onTap,
    this.onTapOutside,
    this.inputFormatters,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.enabled,
    this.readOnly = false,
    this.autofocus = false,
    this.obscureText = false,
    this.minLines,
    this.maxLines = 1,
    this.style = appInputTextStyle,
    this.validator,
    this.autovalidateMode,
    super.key,
  }) : assert(controller == null || initialValue == null);

  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;
  final InputDecoration decoration;
  final ValueChanged<String>? onChanged;
  final FormFieldSetter<String>? onSaved;
  final GestureTapCallback? onTap;
  final TapRegionCallback? onTapOutside;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool? enabled;
  final bool readOnly;
  final bool autofocus;
  final bool obscureText;
  final int? minLines;
  final int? maxLines;
  final TextStyle? style;
  final FormFieldValidator<String>? validator;
  final AutovalidateMode? autovalidateMode;

  @override
  Widget build(BuildContext context) {
    return AppInputFocusGlow(
      child: TextFormField(
        controller: controller,
        initialValue: initialValue,
        focusNode: focusNode,
        decoration: appInputDecoration(decoration),
        onChanged: onChanged,
        onSaved: onSaved,
        onTap: onTap,
        onTapOutside: onTapOutside ?? unfocusOnTapOutside,
        inputFormatters: inputFormatters,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        enabled: enabled,
        readOnly: readOnly,
        autofocus: autofocus,
        obscureText: obscureText,
        minLines: minLines,
        maxLines: maxLines,
        style: style,
        validator: validator,
        autovalidateMode: autovalidateMode,
      ),
    );
  }
}
