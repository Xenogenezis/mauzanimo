import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stray_pets_mu/theme/app_theme.dart';
import 'package:stray_pets_mu/providers/language_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stray_pets_mu/screens/home_screen.dart';

class LanguageSelectScreen extends StatelessWidget {
  const LanguageSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, langProvider, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFFDF6EC),
          // Centred when it fits; scrolls on small or short screens.
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: constraints.maxHeight - 64),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.pets, size: 64, color: AppTheme.primary),
                      const SizedBox(height: 16),
                      const Text('MauZanimo',
                          style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textDark)),
                      const SizedBox(height: 8),
                      Text(
                          'Choose your language / Choisissez votre langue / Swazir ou lang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14,
                              color: AppTheme.textDark.withValues(alpha: 0.6))),
                      const SizedBox(height: 48),
                      _LangButton(
                        flag: 'EN',
                        label: 'English',
                        sublabel: 'Continue in English',
                        isSelected: langProvider.lang == 'en',
                        onTap: () async {
                          langProvider.setLanguage('en');
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('onboarding_done', true);
                          if (!context.mounted) return;
                          Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const HomeScreen()));
                        },
                      ),
                      const SizedBox(height: 16),
                      _LangButton(
                        flag: 'FR',
                        label: 'Français',
                        sublabel: 'Continuer en français',
                        isSelected: langProvider.lang == 'fr',
                        onTap: () async {
                          langProvider.setLanguage('fr');
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('onboarding_done', true);
                          if (!context.mounted) return;
                          Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const HomeScreen()));
                        },
                      ),
                      const SizedBox(height: 16),
                      _LangButton(
                        flag: 'MF',
                        label: 'Kreol Morisien',
                        sublabel: 'Kontinie an Kreol Morisien',
                        isSelected: langProvider.lang == 'mfe',
                        onTap: () async {
                          langProvider.setLanguage('mfe');
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('onboarding_done', true);
                          if (!context.mounted) return;
                          Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const HomeScreen()));
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LangButton extends StatelessWidget {
  final String flag, label, sublabel;
  final bool isSelected;
  final VoidCallback onTap;

  const _LangButton({
    required this.flag,
    required this.label,
    required this.sublabel,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isSelected ? AppTheme.primary : Colors.grey.shade200,
              width: 2),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.2)
                    : AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12)),
            child: Center(
                child: Text(flag,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : AppTheme.primary))),
          ),
          const SizedBox(width: 16),
          // Takes the room left beside the arrow, so long labels (Kreol
          // Morisien) wrap on narrow phones instead of overflowing.
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : AppTheme.textDark)),
              Text(sublabel,
                  style: TextStyle(
                      fontSize: 13,
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.8)
                          : Colors.grey)),
            ]),
          ),
          const SizedBox(width: 8),
          Icon(isSelected ? Icons.check_circle : Icons.arrow_forward_ios,
              color: isSelected ? Colors.white : Colors.grey,
              size: isSelected ? 24 : 16),
        ]),
      ),
    );
  }
}
