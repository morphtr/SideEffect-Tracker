import 'package:material_ui/material_ui.dart';

/// Week 6: a simple tappable body outline to say WHERE a symptom is.
/// Tapping the selected area again clears it.
class BodyMap extends StatelessWidget {
  const BodyMap({super.key, required this.selected, required this.onChanged});

  final String? selected;
  final ValueChanged<String?> onChanged;

  /// All areas, in the order they are offered.
  static const areas = [
    'Head',
    'Chest',
    'Abdomen',
    'Left arm',
    'Right arm',
    'Left leg',
    'Right leg',
    'Skin / whole body',
  ];

  @override
  Widget build(BuildContext context) {
    // Positions in a 160 x 250 box: (area, left, top, width, height, radius, label)
    const parts = [
      ('Head', 55.0, 0.0, 50.0, 50.0, 25.0, 'Head'),
      ('Chest', 45.0, 56.0, 70.0, 62.0, 14.0, 'Chest'),
      ('Abdomen', 48.0, 122.0, 64.0, 50.0, 14.0, 'Abd.'),
      ('Right arm', 14.0, 58.0, 26.0, 104.0, 13.0, 'R'), // the user's right = our left
      ('Left arm', 120.0, 58.0, 26.0, 104.0, 13.0, 'L'),
      ('Right leg', 48.0, 176.0, 30.0, 74.0, 14.0, 'R'),
      ('Left leg', 82.0, 176.0, 30.0, 74.0, 14.0, 'L'),
    ];
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        SizedBox(
          width: 160,
          height: 250,
          child: Stack(
            children: [
              for (final (area, left, top, w, h, r, label) in parts)
                Positioned(
                  left: left,
                  top: top,
                  width: w,
                  height: h,
                  child: Tooltip(
                    message: area,
                    child: Material(
                      color: selected == area ? scheme.primary : scheme.primaryContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(r),
                        side: BorderSide(color: scheme.primary.withValues(alpha: 0.35)),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(r),
                        onTap: () => onChanged(selected == area ? null : area),
                        child: Center(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected == area ? scheme.onPrimary : scheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FilterChip(
          label: const Text('Skin / whole body'),
          selected: selected == 'Skin / whole body',
          onSelected: (on) => onChanged(on ? 'Skin / whole body' : null),
        ),
        const SizedBox(height: 4),
        Text(
          selected == null ? 'No area selected' : 'Area: $selected',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary),
        ),
      ],
    );
  }
}

/// Colour for an intensity 1-10: green (mild) -> amber -> red (strong).
Color intensityColor(int value) {
  if (value <= 3) return const Color(0xFF2E7D32);
  if (value <= 6) return const Color(0xFFEF6C00);
  return const Color(0xFFC62828);
}

/// Small "5/10" badge.
class IntensityBadge extends StatelessWidget {
  const IntensityBadge({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final color = intensityColor(value);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text('$value/10',
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}
