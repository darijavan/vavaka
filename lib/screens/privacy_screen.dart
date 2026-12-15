import 'package:flutter/material.dart';

import '../copy.dart';
import '../theme.dart';
import '../widgets/section_label.dart';
import '../widgets/vavaka_app_bar.dart';

/// The privacy policy, which Google Play wants inside the app too. Keep it in
/// step with PRIVACY.md, the full version linked at the end.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    final body = VavakaText.callout.copyWith(color: colors.text);
    return VavakaScaffold(
      appBar: VavakaAppBar(
        leading: BackAction(onPressed: () => Navigator.maybePop(context)),
      ),
      // Selectable, so the addresses can be copied.
      body: (context) => SelectionArea(
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(16, 16, 16, 24) +
              MediaQuery.paddingOf(context),
          children: [
            Semantics(
              header: true,
              child: Text(
                Copy.privacyPolicy,
                style: VavakaText.title.copyWith(color: colors.text),
              ),
            ),
            const SizedBox(height: 12),
            Text(Copy.privacyIntro, style: body),
            for (final (heading, text) in Copy.privacySections) ...[
              const SizedBox(height: 24),
              SectionLabel(heading),
              const SizedBox(height: 8),
              Text(text, style: body),
            ],
          ],
        ),
      ),
    );
  }
}
