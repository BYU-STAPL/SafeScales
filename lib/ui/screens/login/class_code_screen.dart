import 'package:flutter/material.dart';
import 'package:safe_scales/themes/app_theme.dart';
import 'package:safe_scales/config/supabase_config.dart';
import 'package:safe_scales/ui/screens/app_initialization_screen.dart';
import 'package:safe_scales/services/user_state_service.dart';
import 'package:safe_scales/utils/supabase_errors.dart';

enum ClassAuthMode { create, signin }

class ClassCodeScreen extends StatefulWidget {
  final ClassAuthMode mode;

  const ClassCodeScreen({
    super.key,
    this.mode = ClassAuthMode.create,
  });

  @override
  State<ClassCodeScreen> createState() => _ClassCodeScreenState();
}

class _ClassCodeScreenState extends State<ClassCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _classCodeController = TextEditingController();
  final _usernameController = TextEditingController();
  final _userState = UserStateService();
  bool isLoading = false;

  bool get _isCreate => widget.mode == ClassAuthMode.create;

  @override
  void dispose() {
    _classCodeController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      isLoading = true;
    });

    try {
      final cleanClassCode =
          _classCodeController.text
              .replaceAll(RegExp(r'\x1B\[[0-9;]*[a-zA-Z]'), '')
              .trim();
      final username = _usernameController.text.trim();

      final response = await SupabaseConfig.client.functions.invoke(
        'class-code-auth',
        body: {
          'classCode': cleanClassCode,
          'username': username,
          'mode': _isCreate ? 'create' : 'signin',
        },
      );

      final data = response.data;
      if (data is! Map) {
        throw Exception('Unexpected response from class-code-auth');
      }

      if (response.status >= 400 || data['error'] != null) {
        throw Exception(
          data['error']?.toString() ??
              'Class code sign-in failed (${response.status})',
        );
      }

      final refreshToken = data['refresh_token']?.toString();
      if (refreshToken == null || refreshToken.isEmpty) {
        throw Exception('Missing session tokens from class-code-auth');
      }

      final sessionResponse = await SupabaseConfig.client.auth.setSession(
        refreshToken,
      );

      final authUser =
          sessionResponse.user ?? SupabaseConfig.client.auth.currentUser;
      if (authUser == null) {
        throw Exception('Failed to establish authenticated session');
      }

      _userState.setUser(authUser);
      final profile = data['profile'];
      if (profile is Map<String, dynamic>) {
        _userState.setUserProfile(profile);
      } else if (profile is Map) {
        _userState.setUserProfile(Map<String, dynamic>.from(profile));
      } else {
        await _userState.loadUserProfile();
      }

      if (!mounted) return;

      final theme = Theme.of(context);
      final welcomeBack = data['welcome_back'] == true;
      final successMessage = _isCreate
          ? 'Account created! Successfully joined class.'
          : (welcomeBack
              ? 'Welcome back! Signed in successfully.'
              : 'Successfully joined class!');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            successMessage,
            style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
          ),
          backgroundColor: theme.colorScheme.secondaryContainer,
        ),
      );

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => const AppInitializationScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (mounted) {
        final theme = Theme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              getErrorMessage(
                e,
                _isCreate ? 'Could not create account' : 'Could not sign in',
              ),
              style: TextStyle(color: theme.colorScheme.onErrorContainer),
            ),
            backgroundColor: theme.colorScheme.errorContainer,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme = Theme.of(context);
    final title = _isCreate ? 'Create Account' : 'Sign In';
    final subtitle = _isCreate
        ? 'Choose a username that is not already in use'
        : 'Use the username you created before';
    final buttonLabel = _isCreate ? 'Create & Join Class' : 'Sign In';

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
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: IconButton(
                    icon: Icon(
                      Icons.arrow_back,
                      color: theme.colorScheme.onPrimary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Card(
                    color: theme.colorScheme.surfaceContainer,
                    elevation: 8,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelMedium,
                            ),
                            const SizedBox(height: 25),
                            TextFormField(
                              controller: _classCodeController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Class Code',
                                prefixIcon: Icon(
                                  Icons.class_,
                                  size: 25 * AppTheme.fontSizeScale,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter the class code';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _usernameController,
                              decoration: InputDecoration(
                                labelText: 'Username',
                                prefixIcon: Icon(
                                  Icons.person,
                                  size: 24 * AppTheme.fontSizeScale,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter a username';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: isLoading ? null : _submitForm,
                                style: ElevatedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child:
                                    isLoading
                                        ? CircularProgressIndicator(
                                          color: theme.colorScheme.onPrimary,
                                        )
                                        : Text(
                                          buttonLabel,
                                          style: TextStyle(
                                            fontSize:
                                                16 * AppTheme.fontSizeScale,
                                            color:
                                                theme.colorScheme.onPrimary,
                                          ),
                                        ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: isLoading
                                  ? null
                                  : () {
                                      Navigator.of(context).pushReplacement(
                                        MaterialPageRoute(
                                          builder: (context) => ClassCodeScreen(
                                            mode: _isCreate
                                                ? ClassAuthMode.signin
                                                : ClassAuthMode.create,
                                          ),
                                        ),
                                      );
                                    },
                              child: Text(
                                _isCreate
                                    ? 'Already have an account? Sign In'
                                    : 'Need an account? Create one',
                                style: TextStyle(
                                  fontSize: 14 * AppTheme.fontSizeScale,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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
