import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'icon_button.dart';
import 'tokens.dart';

/// A text field styled for the window rather than for Material.
class FanCadTextField extends StatelessWidget {
  const FanCadTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText,
    this.onSubmitted,
    this.onChanged,
    this.style,
    this.obscureText = false,
    this.readOnly = false,
    this.autofocus = false,
    this.prefix,
    this.suffix,
    this.inputFormatters,
    this.keyboardType,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hintText;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextStyle? style;
  final bool obscureText;
  final bool readOnly;
  final bool autofocus;
  final Widget? prefix;
  final Widget? suffix;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final effective = style ?? tokens.monoStyle;
    return Row(
      children: [
        ?prefix,
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: autofocus,
            readOnly: readOnly,
            obscureText: obscureText,
            style: effective,
            cursorColor: tokens.accent,
            cursorWidth: 1.5,
            inputFormatters: inputFormatters,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              isDense: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: hintText,
              hintStyle: effective.copyWith(color: tokens.textFaint),
            ),
            onSubmitted: onSubmitted,
            onChanged: onChanged,
          ),
        ),
        ?suffix,
      ],
    );
  }
}

/// A dense outlined field with an accent focus ring.
class SettingsTextField extends StatefulWidget {
  const SettingsTextField({
    super.key,
    required this.controller,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onFocusLost,
    this.obscureText = false,
    this.readOnly = false,
    this.style,
    this.keyboardType,
    this.focusNode,
  });

  final TextEditingController controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onFocusLost;
  final bool obscureText;
  final bool readOnly;
  final TextStyle? style;
  final TextInputType? keyboardType;
  final FocusNode? focusNode;

  @override
  State<SettingsTextField> createState() => _SettingsTextFieldState();
}

class _SettingsTextFieldState extends State<SettingsTextField> {
  FocusNode? _owned;
  late bool _obscured;

  FocusNode get _focus => widget.focusNode ?? _owned!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) _owned = FocusNode();
    _focus.addListener(_onFocus);
    _obscured = widget.obscureText;
  }

  @override
  void didUpdateWidget(SettingsTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode?.removeListener(_onFocus);
    _owned?.removeListener(_onFocus);
    if (widget.focusNode == null && _owned == null) _owned = FocusNode();
    if (widget.focusNode != null) {
      _owned?.dispose();
      _owned = null;
    }
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _owned?.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (!mounted) return;
    // The ring is drawn from hasFocus, so a focus change has to rebuild even
    // when the field itself did not change.
    setState(() {});
    if (_focus.hasFocus) return;
    widget.onFocusLost?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      height: 32,
      padding: EdgeInsets.only(
        left: FanCadTokens.space2,
        right: widget.obscureText ? 0 : FanCadTokens.space2,
      ),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: tokens.surfaceRaised,
        borderRadius: BorderRadius.circular(FanCadTokens.radius),
        border: Border.all(
          color: focused ? tokens.accent : tokens.borderStrong,
          width: focused ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: FanCadTextField(
              controller: widget.controller,
              focusNode: _focus,
              hintText: widget.hintText,
              obscureText: _obscured,
              readOnly: widget.readOnly,
              style: widget.style ?? tokens.bodyStyle,
              keyboardType: widget.keyboardType,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
            ),
          ),
          if (widget.obscureText)
            FanCadIconButton(
              icon: _obscured
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 24,
              iconSize: FanCadTokens.iconSmall,
              onPressed: () => setState(() => _obscured = !_obscured),
            ),
        ],
      ),
    );
  }
}
