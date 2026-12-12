import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../widgets/app_segmented_style.dart';
import 'flat_text_toggle.dart';
import 'flat_underline_tabs.dart';
import 'panel_style.dart';

/// Equal-width tabs for switching the contents of a briefing card.
class BriefingTabs extends StatelessWidget {
  const BriefingTabs({
    super.key,
    required this.options,
    this.cardFontSize,
    this.adaptiveCardLabels = false,
    this.cardLabelFor,
  });

  final List<FlatTextToggleOption> options;
  final double? cardFontSize;
  final bool adaptiveCardLabels;
  final String Function(FlatTextToggleOption)? cardLabelFor;

  static const _labelPadding = EdgeInsets.symmetric(horizontal: 2, vertical: 2);

  @override
  Widget build(BuildContext context) {
    if (PanelStyleScope.isFlat(context)) {
      return FlatUnderlineTabs(options: options);
    }
    final choices = [for (final option in options) _choice(context, option)];
    return Container(
      height: adaptiveCardLabels ? null : AppSegmentedStyle.compactHeight,
      padding: AppSegmentedStyle.padding(compact: true),
      decoration: AppSegmentedStyle.decoration(context, compact: true),
      child: adaptiveCardLabels
          ? LayoutBuilder(
              builder: (context, constraints) {
                if (!_fitsSideBySide(context, constraints.maxWidth)) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: choices,
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final choice in choices) Expanded(child: choice),
                    ],
                  ),
                );
              },
            )
          : Row(
              children: [for (final choice in choices) Expanded(child: choice)],
            ),
    );
  }

  bool _fitsSideBySide(BuildContext context, double width) {
    if (options.isEmpty) return true;
    final labelWidth = (width / options.length - _labelPadding.horizontal)
        .clamp(0.0, double.infinity)
        .toDouble();
    for (final option in options) {
      final painter = TextPainter(
        text: TextSpan(
          text: cardLabelFor?.call(option) ?? option.label,
          style: DefaultTextStyle.of(
            context,
          ).style.merge(_style(context, option)),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 2,
      )..layout(maxWidth: labelWidth);
      final fits =
          !painter.didExceedMaxLines && painter.minIntrinsicWidth <= labelWidth;
      painter.dispose();
      if (!fits) return false;
    }
    return true;
  }

  TextStyle _style(BuildContext context, FlatTextToggleOption option) =>
      AppSegmentedStyle.textStyle(
        context,
        selected: option.selected,
        compact: true,
        fontSize: cardFontSize,
      ).copyWith(
        color: !option.selected && option.backgroundColor != null
            ? AppPalette.of(context).foreground
            : null,
      );

  Widget _choice(BuildContext context, FlatTextToggleOption option) {
    final radius = AppSegmentedStyle.itemRadius(compact: true);
    final label = Text(
      cardLabelFor?.call(option) ?? option.label,
      textAlign: adaptiveCardLabels ? TextAlign.center : null,
      style: _style(context, option),
    );
    return Semantics(
      button: true,
      selected: option.selected,
      label: option.label,
      onTap: option.onTap,
      excludeSemantics: true,
      child: Material(
        key: option.key,
        color:
            option.backgroundColor ??
            AppSegmentedStyle.selection(context, option.selected),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: option.selected && option.backgroundColor != null
              ? BorderSide(color: AppSegmentedStyle.selectedBorder(context))
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: option.onTap,
          borderRadius: radius,
          child: adaptiveCardLabels
              ? ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 20),
                  child: Padding(
                    padding: _labelPadding,
                    child: Center(child: label),
                  ),
                )
              : Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: label),
                ),
        ),
      ),
    );
  }
}
