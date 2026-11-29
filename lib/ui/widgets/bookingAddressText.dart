import 'package:flutter/material.dart';

/// Booking address with the first part (villa / building number, e.g.
/// "villa 29") in bold so it stands out. Only bolded when that part holds a
/// number; otherwise the address is shown as is.
class BookingAddressText extends StatelessWidget {
  const BookingAddressText(
    this.address, {
    this.fontSize = 14,
    this.fontWeight = FontWeight.w400,
    this.color,
    this.maxLines,
    super.key,
  });

  final String address;
  final double fontSize;
  final FontWeight fontWeight;
  final Color? color;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final String text = address.trim();
    final int comma = text.indexOf(',');
    final String first = comma > 0 ? text.substring(0, comma) : text;
    final bool bold = RegExp(r'\d').hasMatch(first);
    final TextStyle base = DefaultTextStyle.of(context).style.copyWith(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    );
    return Text.rich(
      TextSpan(
        children: bold
            ? [
                TextSpan(
                  text: first,
                  style: base.copyWith(fontWeight: FontWeight.w800),
                ),
                TextSpan(text: text.substring(first.length), style: base),
              ]
            : [TextSpan(text: text, style: base)],
      ),
      maxLines: maxLines,
      overflow: maxLines != null ? TextOverflow.ellipsis : null,
    );
  }
}
