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
              color: const Color(0xFF1B3528),
              borderRadius: BorderRadius.circular(size * 0.3),
            ),
            child:
                Icon(Icons.medication_rounded, size: size * 0.58, color: const Color(0xFF4FC38A)),
          ),
          Positioned(
            right: -size * 0.08,
            bottom: -size * 0.08,
            child: Container(
              padding: EdgeInsets.all(size * 0.06),
              decoration: BoxDecoration(
                color: const Color(0xFF4FC38A),
                shape: BoxShape.circle,
                border: Border.all(
                    color: dark ? const Color(0xFF0E1211) : const Color(0xFF151A19),
                    width: size * 0.05),
              ),
              child: Icon(Icons.monitor_heart, size: size * 0.24, color: const Color(0xFF0B1F15)),
            ),
          ),
        ],
      ),
    );
  }
}
