import 'package:flutter/material.dart';

import '../widgets/tokens.dart';

/// A filled action that commits the page's main intent.
///
/// Settings pages keep one primary action per surface so the eye lands on the
/// thing a user came for; everything else is a [SettingsSecondaryButton].
class SettingsPrimaryButton extends StatelessWidget {
  const SettingsPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space3),
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: tokens.bodyStyle.copyWith(color: tokens.accentText),
      ),
    );
  }
}

/// An outlined action next to a [SettingsPrimaryButton].
class SettingsSecondaryButton extends StatelessWidget {
  const SettingsSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: tokens.text,
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space3),
        side: BorderSide(color: tokens.borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
        ),
      ),
      onPressed: onPressed,
      child: Text(label, style: tokens.bodyStyle),
    );
  }
}
