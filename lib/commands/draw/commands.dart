import 'package:fancad_command/fancad_command.dart';

import 'arc.dart';
import 'attdef.dart';
import 'center_line.dart';
import 'center_mark.dart';
import 'circle.dart';
import 'circle_3p.dart';
import 'circle_diameter.dart';
import 'circle_ttr.dart';
import 'dim_angular.dart';
import 'dim_continue.dart';
import 'dim_linear.dart';
import 'dim_radius.dart';
import 'dimstyle.dart';
import 'divide.dart';
import 'donut.dart';
import 'ellipse.dart';
import 'hatch.dart';
import 'leader.dart';
import 'line.dart';
import 'measure.dart';
import 'mtext.dart';
import 'point.dart';
import 'polygon.dart';
import 'polyline.dart';
import 'ray.dart';
import 'rectangle.dart';
import 'region.dart';
import 'spline.dart';
import 'text.dart';
import 'textstyle.dart';
import 'xline.dart';

/// The drawing commands.
///
/// Every one of these is written as a straight-line script against
/// [CommandInput]. That is the whole trick: the same twenty lines are the
/// interactive LINE command, the scriptable `draw.line` plugin API, and the
/// `fancad` run path `draw.line`, with no branch anywhere for which
/// caller it is serving.
class DrawCommands {
  const DrawCommands._();

  static List<CommandDefinition> all() => [
    DrawLineCommand(),
    DrawPolylineCommand(),
    DrawSplineCommand(),
    DrawRectangleCommand(),
    DrawCircleCommand(),
    DrawCircle2pCommand(),
    DrawCircle3pCommand(),
    DrawCircleTtrCommand(),
    DrawDonutCommand(),
    DrawArcCommand(),
    DrawPolygonCommand(),
    DrawEllipseCommand(),
    DrawXlineCommand(),
    DrawRayCommand(),
    DrawPointCommand(),
    DrawDivideCommand(),
    DrawMeasureCommand(),
    DrawTextCommand(),
    DrawAttdefCommand(),
    DrawMtextCommand(),
    DrawLeaderCommand(),
    DrawHatchCommand(),
    DrawRegionCommand(),
    DrawDimLinearCommand(),
    DrawDimAlignedCommand(),
    DrawDimContinueCommand(),
    DrawDimBaselineCommand(),
    DrawDimRadiusCommand(),
    DrawDimDiameterCommand(),
    DrawCenterMarkCommand(),
    DrawCenterLineCommand(),
    DrawDimAngularCommand(),
    AnnotDimstyleCommand(),
    AnnotTextstyleCommand(),
  ];
}
