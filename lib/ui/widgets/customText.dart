import 'package:google_fonts/google_fonts.dart';

import '../../app/generalImports.dart';
import '../../utils/responsive_size.dart';

class CustomText extends StatelessWidget {
  const CustomText(
    this.text, {
    super.key,
    this.color,
    this.showLineThrough,
    this.fontWeight,
    this.fontStyle,
    this.fontSize,
    this.textAlign,
    this.maxLines,
    this.height,
    this.showUnderline,
    this.underlineOrLineColor,
    this.letterSpacing,
  });

  final String text;
  final Color? color;
  final FontWeight? fontWeight;
  final FontStyle? fontStyle;
  final double? fontSize;
  final double? height;
  final TextAlign? textAlign;
  final int? maxLines;
  final bool? showLineThrough;
  final bool? showUnderline;
  final Color? underlineOrLineColor;
  final double? letterSpacing;

  TextStyle textStyle(BuildContext context) {
    // Same text style as the customer app: Outfit loaded per weight, sizes scaled to the phone.
    return GoogleFonts.outfit(
      color: color ?? context.colorScheme.blackColor,
      fontWeight: fontWeight ?? FontWeight.w400,
      fontStyle: fontStyle,
      fontSize: fontSize?.rf(context),
      decoration: showLineThrough ?? false
          ? TextDecoration.lineThrough
          : showUnderline ?? false
          ? TextDecoration.underline
          : null,
      decorationColor: underlineOrLineColor,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  @override
  Widget build(BuildContext context) {
    return maxLines != null
        ? Text(
            text,
            maxLines: maxLines,
            softWrap: true,
            overflow: TextOverflow.ellipsis,
            style: textStyle(context),
            textAlign: textAlign,
            textScaler: TextScaler.noScaling,
          )
        : Text(
            text,
            style: textStyle(context),
            textAlign: textAlign,
            textScaler: TextScaler.noScaling,
          );
  }
}
