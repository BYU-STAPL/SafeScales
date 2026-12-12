import 'package:flutter/material.dart';
import 'package:safe_scales/themes/app_theme.dart';
import 'package:safe_scales/ui/screens/login/class_code_screen.dart';
import 'package:safe_scales/ui/screens/app_initialization_screen.dart';
import 'package:safe_scales/ui/screens/set_password_screen.dart';
import 'package:safe_scales/services/user_state_service.dart';

class SelectionScreen extends StatefulWidget {
  const SelectionScreen({super.key});

  @override
  State<SelectionScreen> createState() => _SelectionScreenState();
}

class _SelectionScreenState extends State<SelectionScreen> {
  bool _isCheckingSession = true;

  @override
  void initState() {
    super.initState();
    _checkAndRestoreSession();
  }

  Future<void> _checkAndRestoreSession() async {
    try {
      final userState = UserStateService();
      final restored = await userState.restoreUserSession();

      if (restored && userState.isLoggedIn) {
        if (!mounted) return;

        // Password recovery / first-time Auth setup must complete first.
        if (userState.passwordRecovery || userState.needsPasswordSetup()) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              settings: const RouteSettings(name: SetPasswordScreen.routeName),
              builder: (context) => const SetPasswordScreen(),
            ),
          );
          return;
        }

        // Session restored successfully, navigate to app initialization
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const AppInitializationScreen(),
          ),
        );
        return;
      }
    } catch (e) {
      print('❌ Error checking session: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingSession = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme = Theme.of(context);

    // Show loading indicator while checking for saved session
    if (_isCheckingSession) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Theme.of(context).colorScheme.primary,
                theme.colorScheme.lightBlue,
              ],
            ),
          ),
          child: Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.onPrimary),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.primary,
              theme.colorScheme.lightBlue,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Welcome to SafeScales',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Join your class to get started',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 48),
                  _buildOptionCard(
                    context,
                    title: 'Sign In',
                    description:
                        'Already have an account? Sign in with your username',
                    icon: Icons.login,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ClassCodeScreen(
                            mode: ClassAuthMode.signin,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  _buildOptionCard(
                    context,
                    title: 'Create Account',
                    description:
                        'New here? Pick a username and join your class',
                    icon: Icons.person_add_alt_1,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ClassCodeScreen(
                            mode: ClassAuthMode.create,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOptionCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    ThemeData theme = Theme.of(context);

    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                icon,
                size: 48 * AppTheme.fontSizeScale,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 40,
                child: Text(
                  description,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium,
                  maxLines: 2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
