import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:stray_pets_mu/theme/app_theme.dart';
import 'package:stray_pets_mu/theme/adaptive_colors.dart';
import 'package:stray_pets_mu/providers/auth_provider.dart';
import 'package:stray_pets_mu/providers/language_provider.dart';
import 'package:stray_pets_mu/lang/app_strings.dart';
import 'package:stray_pets_mu/screens/home_screen.dart';
import 'package:stray_pets_mu/screens/admin/admin_dashboard.dart';
import 'package:stray_pets_mu/screens/auth/register_screen.dart';
import 'package:stray_pets_mu/screens/auth/verify_email_screen.dart';
import 'package:stray_pets_mu/utils/email_verification.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  // Admin access: Tap icon 8 times
  int _tapCount = 0;
  DateTime? _firstTapTime;
  static const int _requiredTaps = 8;
  static const Duration _tapWindow = Duration(seconds: 3);

  void _handleIconTap() {
    final now = DateTime.now();

    // Reset if outside time window
    if (_firstTapTime != null && now.difference(_firstTapTime!) > _tapWindow) {
      _tapCount = 0;
      _firstTapTime = null;
    }

    // Start new sequence
    if (_tapCount == 0) {
      _firstTapTime = now;
    }

    setState(() => _tapCount++);

    // Check if reached required taps
    if (_tapCount >= _requiredTaps) {
      _tapCount = 0;
      _firstTapTime = null;
      _verifyAdminAccess();
    }
  }

  Future<void> _verifyAdminAccess() async {
    final lang = context.read<LanguageProvider>().lang;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.get('access_denied_sign_in', lang))),
      );
      return;
    }

    final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final role = doc.data()?['role'] as String?;
    if (!mounted) return;

    if (role == 'admin' || role == 'superAdmin') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AdminDashboard()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.get('access_denied_admin', lang))),
      );
    }
  }

  Future<void> _forgotPassword(BuildContext context, String lang) async {
    if (_emailController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.get('enter_email_for_reset', lang))));
      return;
    }
    try {
      await setAuthEmailLanguage(lang);
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _emailController.text.trim());
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.get('reset_email_sent', lang))));
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? '')));
    }
  }

  Future<void> _login(String lang) async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
      if (!mounted) return;
      if (userNeedsEmailVerification(FirebaseAuth.instance.currentUser)) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const VerifyEmailScreen(replaceWithHome: true)),
        );
        return;
      }
      final asAdmin = await _chooseRoleIfAdmin(lang);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
      if (asAdmin) {
        navigator.push(MaterialPageRoute(builder: (_) => const AdminDashboard()));
      }
    } on FirebaseAuthException catch (e) {
      setState(() { _errorMessage = e.message; });
    } finally {
      setState(() { _isLoading = false; });
    }
  }

  /// Admins and super admins pick how to use the app for this login: as an
  /// admin (lands on the dashboard, admin tools visible) or as a regular user.
  /// Returns true only when an admin chose "Admin"; other accounts are not asked.
  Future<bool> _chooseRoleIfAdmin(String lang) async {
    final auth = context.read<AuthProvider>();
    String? role;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      role = doc.data()?['role'] as String?;
    } catch (_) {
      // Role unknown (e.g. offline): continue as a regular user.
    }
    if (role != 'admin' && role != 'superAdmin') return false;
    if (!mounted) return false;

    final asAdmin = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (c) => AlertDialog(
            title: Text(AppStrings.get('role_prompt_title', lang)),
            content: Text(AppStrings.get('role_prompt_body', lang)),
            actions: [
              OutlinedButton.icon(
                key: const ValueKey('role-user'),
                onPressed: () => Navigator.pop(c, false),
                icon: const Icon(Icons.person_outline),
                label: Text(AppStrings.get('role_prompt_user', lang)),
              ),
              FilledButton.icon(
                key: const ValueKey('role-admin'),
                onPressed: () => Navigator.pop(c, true),
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: Text(AppStrings.get('role_prompt_admin', lang)),
              ),
            ],
          ),
        ) ??
        false;
    await auth.setAdminMode(asAdmin);
    return asAdmin;
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageProvider>(context).lang;
    final textColor = context.textStrong;
    return Scaffold(
      backgroundColor: context.pageBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 60),
              GestureDetector(
                onTap: _handleIconTap,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(40),
                    color: _tapCount > 0
                        ? AppTheme.primary.withValues(alpha: 0.1 * (_tapCount / _requiredTaps).clamp(0.1, 1.0))
                        : Colors.transparent,
                  ),
                  child: Center(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.pets, size: 80, color: AppTheme.primary),
                        if (_tapCount > 0)
                          Positioned(
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$_tapCount/$_requiredTaps',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(child: Text(AppStrings.get('app_name', lang),
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: textColor))),
              const SizedBox(height: 8),
              Center(child: Text(AppStrings.get('sign_in_to_continue', lang),
                style: TextStyle(fontSize: 14, color: textColor.withValues(alpha: 0.6)))),
              const SizedBox(height: 48),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: AppStrings.get('email', lang),
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: AppStrings.get('password', lang),
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _forgotPassword(context, lang),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(AppStrings.get('forgot_password', lang),
                    style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w500, fontSize: 13)),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : () => _login(lang),
                  child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(AppStrings.get('sign_in', lang)),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                  child: RichText(
                    text: TextSpan(
                      text: '${AppStrings.get('no_account', lang)} ',
                      style: TextStyle(color: textColor.withValues(alpha: 0.6)),
                      children: [
                        TextSpan(
                          text: AppStrings.get('sign_up', lang),
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
