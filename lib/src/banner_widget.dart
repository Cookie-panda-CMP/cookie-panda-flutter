import 'package:flutter/material.dart';

import 'types.dart';

/// The visual banner. Renders at the bottom (or modal / corner / top) per
/// the layout in `BannerConfig`. Pure Material widgets — no native channels.
class CookiePandaBanner extends StatelessWidget {
  final BannerConfig config;
  final VoidCallback onAcceptAll;
  final VoidCallback onRejectAll;
  final VoidCallback? onCustomize;

  const CookiePandaBanner({
    super.key,
    required this.config,
    required this.onAcceptAll,
    required this.onRejectAll,
    this.onCustomize,
  });

  @override
  Widget build(BuildContext context) {
    switch (config.layout) {
      case BannerLayout.modal:
        return _ModalBanner(
          config: config,
          onAcceptAll: onAcceptAll,
          onRejectAll: onRejectAll,
          onCustomize: onCustomize,
        );
      case BannerLayout.corner:
        return Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: _Card(
                config: config,
                onAcceptAll: onAcceptAll,
                onRejectAll: onRejectAll,
                onCustomize: onCustomize,
              ),
            ),
          ),
        );
      case BannerLayout.topBar:
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _Card(
              config: config,
              onAcceptAll: onAcceptAll,
              onRejectAll: onRejectAll,
              onCustomize: onCustomize,
            ),
          ),
        );
      case BannerLayout.bottomBar:
        return SafeArea(
          minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: _Card(
            config: config,
            onAcceptAll: onAcceptAll,
            onRejectAll: onRejectAll,
            onCustomize: onCustomize,
          ),
        );
    }
  }
}

class _ModalBanner extends StatelessWidget {
  final BannerConfig config;
  final VoidCallback onAcceptAll;
  final VoidCallback onRejectAll;
  final VoidCallback? onCustomize;

  const _ModalBanner({
    required this.config,
    required this.onAcceptAll,
    required this.onRejectAll,
    this.onCustomize,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: const Color(0x88000000)),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: _Card(
                config: config,
                onAcceptAll: onAcceptAll,
                onRejectAll: onRejectAll,
                onCustomize: onCustomize,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final BannerConfig config;
  final VoidCallback onAcceptAll;
  final VoidCallback onRejectAll;
  final VoidCallback? onCustomize;

  const _Card({
    required this.config,
    required this.onAcceptAll,
    required this.onRejectAll,
    this.onCustomize,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final bg = Color(isDark ? config.backgroundDarkColor : config.backgroundColor);
    final fg = Color(isDark ? config.textDarkColor : config.textColor);
    final primary = Color(config.primaryColor);
    final primaryText = Color(config.primaryTextColor);
    final mutedFg = fg.withValues(alpha: 0.7);

    return Material(
      color: bg,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.cookie_outlined, color: primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        config.title,
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        config.message,
                        style: TextStyle(
                          color: mutedFg,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (config.showSettings && onCustomize != null)
                  TextButton(
                    onPressed: onCustomize,
                    style: TextButton.styleFrom(
                      foregroundColor: mutedFg,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    child: Text(config.settingsText),
                  ),
                if (config.showReject)
                  OutlinedButton(
                    onPressed: onRejectAll,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: fg,
                      side: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.15)
                            : Colors.black.withValues(alpha: 0.10),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    child: Text(config.rejectText),
                  ),
                FilledButton(
                  onPressed: onAcceptAll,
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: primaryText,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  child: Text(config.acceptText),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
