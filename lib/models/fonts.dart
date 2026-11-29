import 'package:freezed_annotation/freezed_annotation.dart';

part 'fonts.freezed.dart';

/// A problem the scan hit while reading a folder or a face.
///
/// The scan records a code instead of a sentence so the settings page can show
/// the warning in the user's language.
enum ShxFontWarningKind { tooManyEntries, tooLarge }

@freezed
abstract class ShxFontWarningModel with _$ShxFontWarningModel {
  const factory ShxFontWarningModel({
    required ShxFontWarningKind kind,
    required String path,

    /// Entry cap for [ShxFontWarningKind.tooManyEntries].
    @Default(0) int limit,
  }) = _ShxFontWarningModel;
}

/// A discovered font folder that holds at least one face missing from the
/// active drawing.
@freezed
abstract class ShxFontCandidateMatchModel with _$ShxFontCandidateMatchModel {
  const factory ShxFontCandidateMatchModel({
    required String path,
    @Default([]) List<String> matchedFonts,
  }) = _ShxFontCandidateMatchModel;
}

/// Prompt data when an open drawing is missing SHX fonts that exist in one or
/// more discovered folders.
@freezed
abstract class ShxFontPromptModel with _$ShxFontPromptModel {
  const factory ShxFontPromptModel({
    required String drawingPath,
    @Default([]) List<String> missingFonts,
    @Default([]) List<ShxFontCandidateMatchModel> candidates,
  }) = _ShxFontPromptModel;
}

/// Runtime `.shx` count for each known font folder.
///
/// Disk state rather than a preference, so it lives only on the notifier and
/// is never written to `settings.json`.
@freezed
abstract class ShxFontCountsModel with _$ShxFontCountsModel {
  const factory ShxFontCountsModel({
    @Default({}) Map<String, int> counts,
  }) = _ShxFontCountsModel;
}

/// State of the SHX lookup for the open drawings.
///
/// [revision] changes whenever the font table changes, so a canvas can rebuild
/// without watching the table itself.
@freezed
abstract class ShxFontsModel with _$ShxFontsModel {
  const ShxFontsModel._();

  const factory ShxFontsModel({
    @Default(0) int revision,
    @Default([]) List<String> missingMainFonts,
    @Default([]) List<String> missingBigFonts,
    @Default([]) List<ShxFontWarningModel> warnings,
    @Default(false) bool scanning,
    String? drawingPath,
  }) = _ShxFontsModel;
}
