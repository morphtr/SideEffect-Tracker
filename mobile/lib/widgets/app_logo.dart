import 'package:material_ui/material_ui.dart';

/// The app's logo: a capsule with a small heartbeat badge.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64});

  final double size;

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
              color: Colors.white,
              borderRadius: BorderRadius.circular(size * 0.28),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4)),
              ],
            ),
            child: Icon(Icons.medication_rounded, size: size * 0.6, color: const Color(0xFF00897B)),
          ),
          Positioned(
            right: -size * 0.08,
            bottom: -size * 0.08,
            child: Container(
              padding: EdgeInsets.all(size * 0.06),
              decoration: BoxDecoration(
                color: const Color(0xFFFF7043),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: size * 0.04),
              ),
              child: Icon(Icons.monitor_heart, size: size * 0.24, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
