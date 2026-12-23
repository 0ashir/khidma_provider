import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Bottom navigation icons: rounded outline glyphs (24x24, 2px stroke) and a
/// filled four-dot "More".
enum NavGlyph { home, bookings, services, chats, more }

class NavIcon extends StatelessWidget {
  const NavIcon(this.glyph, {super.key, required this.color, this.size = 26});

  final NavGlyph glyph;
  final Color color;
  final double size;

  static const _stroke =
      'fill="none" stroke="#000" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"';

  static const Map<NavGlyph, String> _bodies = {
    // House with a rounded roof peak and an arched door.
    NavGlyph.home:
        '<path $_stroke d="M3.5 10.2 10.7 4a2 2 0 0 1 2.6 0l7.2 6.2a1.6 1.6 0 0 1 .5 1.2v7.8a1.8 1.8 0 0 1-1.8 1.8H15v-5.2a3 3 0 0 0-6 0V21H4.8A1.8 1.8 0 0 1 3 19.2v-7.8a1.6 1.6 0 0 1 .5-1.2z"/>',
    // Calendar with two binder rings and a header line.
    NavGlyph.bookings:
        '<rect $_stroke x="3.5" y="5" width="17" height="16" rx="3"/>'
        '<path $_stroke d="M8 3v4M16 3v4M3.5 10h17M7.5 13.5v1.5"/>',
    // Toolbox: handle, lid line and latch.
    NavGlyph.services:
        '<rect $_stroke x="3" y="7.5" width="18" height="12.5" rx="2.5"/>'
        '<path $_stroke d="M9 7.5V5.8A1.8 1.8 0 0 1 10.8 4h2.4A1.8 1.8 0 0 1 15 5.8v1.7M3 12.5h18M10.5 11v3h3v-3"/>',
    // Oval speech bubble with a tail at the bottom left.
    NavGlyph.chats:
        '<path $_stroke d="M12 4.5c4.7 0 8.5 2.9 8.5 6.6s-3.8 6.6-8.5 6.6c-1 0-2-.1-2.9-.4L4.5 19.5l1.2-3.4c-1.4-1.2-2.2-3-2.2-5 0-3.7 3.8-6.6 8.5-6.6z"/>',
    // Four filled dots.
    NavGlyph.more:
        '<circle cx="7" cy="7" r="4"/><circle cx="17" cy="7" r="4"/>'
        '<circle cx="7" cy="17" r="4"/><circle cx="17" cy="17" r="4"/>',
  };

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">${_bodies[glyph]}</svg>',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
