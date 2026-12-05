import 'package:flutter/material.dart';

import 'tokens.dart';

/// Outlined action in a dialog or floating-window footer.
///
/// The stroke is painted inside the box, so this is two pixels taller than the
/// paired filled button; both then read as the same visual height.
ButtonStyle fanCadSecondaryActionStyle(FanCadTokens tokens) =>
    OutlinedButton.styleFrom(
      foregroundColor: tokens.text,
      minimumSize: const Size(0, 30),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space2),
      side: BorderSide(color: tokens.borderStrong),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
      ),
    );

/// Filled action paired with [fanCadSecondaryActionStyle].
ButtonStyle fanCadPrimaryActionStyle() => FilledButton.styleFrom(
  minimumSize: const Size(0, 28),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space2),
);
