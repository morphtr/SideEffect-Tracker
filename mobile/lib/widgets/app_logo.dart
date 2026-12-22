import 'package:material_ui/material_ui.dart';

/// The app's logo: a capsule with a small heartbeat badge.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64, this.dark = false});

  final double size;

  /// Dark tile on light backgrounds (sign-in); white tile on the dark side menu.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF0D4A43) : Colors.white,
              borderRadius: BorderRadius.circular(size * 0.3),
            ),
            child: Icon(Icons.medication_rounded,
                size: size * 0.58, color: dark ? Colors.white : const Color(0xFF0B7F73)),
          ),
          Positioned(
            right: -size * 0.08,
            bottom: -size * 0.08,
            child: Container(
              padding: EdgeInsets.all(size * 0.06),
              decoration: BoxDecoration(
                color: const Color(0xFF0B7F73),
                shape: BoxShape.circle,
                border: Border.all(
                    color: dark ? const Color(0xFFF2F5F4) : const Color(0xFF0D4A43),
                    width: size * 0.05),
              ),
              child: Icon(Icons.monitor_heart, size: size * 0.24, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
