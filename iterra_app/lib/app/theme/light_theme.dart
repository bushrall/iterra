import 'package:material_ui/material_ui.dart';

import '../../editorial/design/ed_palette.dart';
import 'app_colors.dart';
import 'app_theme.dart';

/// Light theme: plain white ground, plum primary.
/// Colour roles live in [AppColorTokens.light].
///
/// With [editorial], the editorial redesign's roles ([EdTokens.light]) and type.
ThemeData buildLightTheme({bool arabic = false, bool editorial = false}) =>
    AppTheme.build(editorial ? EdTokens.light : AppColorTokens.light, arabic: arabic, editorial: editorial);
