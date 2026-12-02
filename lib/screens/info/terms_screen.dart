import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:stray_pets_mu/lang/app_strings.dart';
import 'package:stray_pets_mu/providers/language_provider.dart';
import 'package:stray_pets_mu/screens/info/privacy_screen.dart';
import 'package:stray_pets_mu/theme/adaptive_colors.dart';
import 'package:stray_pets_mu/theme/app_theme.dart';
import 'package:stray_pets_mu/utils/app_contact.dart';

/// Terms of Use. Linked from sign-up and Profile > Account & privacy.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static const List<(String, String, IconData)> sections = [
    ('terms_account_title', 'terms_account_body', Icons.person_outline),
    ('terms_posting_title', 'terms_posting_body', Icons.pets),
    ('terms_adoption_title', 'terms_adoption_body', Icons.handshake_outlined),
    ('terms_conduct_title', 'terms_conduct_body', Icons.block),
    ('terms_moderation_title', 'terms_moderation_body', Icons.flag_outlined),
    ('terms_rescue_title', 'terms_rescue_body', Icons.health_and_safety_outlined),
    ('terms_donations_title', 'terms_donations_body', Icons.volunteer_activism_outlined),
    ('terms_liability_title', 'terms_liability_body', Icons.shield_outlined),
    ('terms_changes_title', 'terms_changes_body', Icons.gavel_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>().lang;
    String t(String k) => AppStrings.get(k, lang);
    final textColor = context.textStrong;
    return Scaffold(
      backgroundColor: context.pageBackground,
      appBar: AppBar(title: Text(t('terms_title'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Center(child: Icon(Icons.description_outlined, size: 64, color: AppTheme.primary)),
            const SizedBox(height: 12),
            Center(
              child: Text(t('terms_updated'),
                  style: TextStyle(fontSize: 12, color: textColor.withValues(alpha: 0.6))),
            ),
            const SizedBox(height: 16),
            Text(t('terms_intro'), style: TextStyle(fontSize: 15, height: 1.4, color: textColor)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('terms_open_privacy'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const PrivacyScreen())),
                icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                label: Text(t('acct_privacy_policy')),
              ),
            ),
            for (final (title, body, icon) in sections)
              _Section(icon: icon, title: t(title), body: t(body)),
            _Section(
              icon: Icons.mail_outline,
              title: t('terms_contact_title'),
              body: t('terms_contact_body'),
              trailing: SelectableText(kContactEmail,
                  onTap: () => Clipboard.setData(const ClipboardData(text: kContactEmail)),
                  style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final Widget? trailing;

  const _Section({required this.icon, required this.title, required this.body, this.trailing});

  @override
  Widget build(BuildContext context) {
    final textColor = context.textStrong;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 20, color: AppTheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: textColor)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(body,
              style: TextStyle(fontSize: 14, height: 1.45, color: textColor.withValues(alpha: 0.8))),
          if (trailing != null) ...[const SizedBox(height: 6), trailing!],
        ],
      ),
    );
  }
}
