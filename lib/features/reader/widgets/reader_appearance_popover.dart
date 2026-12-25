import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class ReaderAppearancePanel extends StatelessWidget {
  const ReaderAppearancePanel({
    required this.isPdf,
    required this.currentThemeKey,
    required this.font,
    required this.fontSize,
    required this.lineSpacing,
    required this.columnWidth,
    required this.onThemeChanged,
    required this.onFontChanged,
    required this.onSizeChanged,
    required this.onSpacingChanged,
    required this.onWidthChanged,
    super.key,
  });

  final bool isPdf;
  final String currentThemeKey;
  final String font;
  final double fontSize;
  final double lineSpacing;
  final double columnWidth;
  final ValueChanged<String> onThemeChanged;
  final ValueChanged<String> onFontChanged;
  final ValueChanged<double> onSizeChanged;
  final ValueChanged<double> onSpacingChanged;
  final ValueChanged<double> onWidthChanged;

  static const _fonts = [
    'Georgia',
    'Segoe UI',
    'Times New Roman',
    'Palatino',
    'Consolas',
  ];

  @override
  Widget build(BuildContext context) {
    final spec = resolveReaderTheme(currentThemeKey);
    final availableThemes = isPdf
        ? ['Paper', 'Midnight']
        : readerThemes.keys.toList();

    return Material(
      color: spec.chromeBg,
      elevation: 12,
      shadowColor: Colors.black.withAlpha(90),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: spec.border),
      ),
      child: Container(
        width: 330,
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'APPEARANCE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: spec.fg.withAlpha(150),
              ),
            ),
            const SizedBox(height: 12),
            // Theme Swatches
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final key in availableThemes)
                  _ThemeSwatch(
                    spec: readerThemes[key]!,
                    selected: spec.name == key,
                    onTap: () => onThemeChanged(key),
                  ),
              ],
            ),
            if (!isPdf) ...[
              const SizedBox(height: 18),
              Divider(height: 1, color: spec.border),
              const SizedBox(height: 16),
              Text(
                'TYPEFACE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: spec.fg.withAlpha(150),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in _fonts)
                    ChoiceChip(
                      label: Text(
                        f,
                        style: TextStyle(
                          fontFamily: f,
                          fontSize: 12.5,
                          color: font == f ? spec.bg : spec.fg,
                        ),
                      ),
                      selected: font == f,
                      selectedColor: spec.accent,
                      backgroundColor: spec.bg.withAlpha(150),
                      side: BorderSide(
                        color: font == f ? spec.accent : spec.border,
                      ),
                      showCheckmark: false,
                      onSelected: (_) => onFontChanged(f),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _SliderRow(
                label: 'Font size',
                valueText: '${fontSize.round()} px',
                value: fontSize.clamp(12, 36),
                min: 12,
                max: 36,
                divisions: 24,
                spec: spec,
                onChanged: onSizeChanged,
              ),
              const SizedBox(height: 8),
              _SliderRow(
                label: 'Line height',
                valueText: lineSpacing.toStringAsFixed(1),
                value: lineSpacing.clamp(1.2, 2.2),
                min: 1.2,
                max: 2.2,
                divisions: 10,
                spec: spec,
                onChanged: onSpacingChanged,
              ),
              const SizedBox(height: 8),
              _SliderRow(
                label: 'Page width',
                valueText: '${columnWidth.round()} px',
                value: columnWidth.clamp(560, 960),
                min: 560,
                max: 960,
                divisions: 8,
                spec: spec,
                onChanged: onWidthChanged,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final ReaderThemeSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: spec.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? spec.accent : spec.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Aa',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: spec.fg,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              spec.name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: spec.fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.spec,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ReaderThemeSpec spec;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: spec.fg.withAlpha(200),
              ),
            ),
            const Spacer(),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: spec.accent,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: spec.accent,
            inactiveTrackColor: spec.border,
            thumbColor: spec.accent,
            overlayColor: spec.accent.withAlpha(40),
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
