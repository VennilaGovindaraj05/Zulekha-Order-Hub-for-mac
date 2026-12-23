import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:zulekha_food_app_v2/client/client_dashboard.dart';
import 'package:zulekha_food_app_v2/area_manager/areamanager_dashboard.dart';
import 'package:zulekha_food_app_v2/services/auth_service.dart';
import 'package:zulekha_food_app_v2/services/token_storage.dart';
import 'package:zulekha_food_app_v2/services/client_dashboard_service.dart';
import 'package:zulekha_food_app_v2/services/notification_api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color navy = Color(0xFF071638);
  static const Color navyLight = Color(0xFF10234B);
  static const Color accent = Color(0xFFB10B43);
  static const Color muted = Color(0xFF858B99);
  static const Color fieldBorder = Color(0xFFE0E2E8);

    final _formKey = GlobalKey<FormState>();
    final TextEditingController _emailController = TextEditingController();
    final TextEditingController _passwordController = TextEditingController();

  bool _hidePassword = true;
  bool _rememberMe = true;
  bool _isLoading = false;

  TextStyle get _font => const TextStyle(fontFamily: 'Roboto');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: _font),
          backgroundColor: accent,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<bool> _requireManagerLocation() async {
    if (kIsWeb || (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS)) {
      if (mounted) _showError('Manager login requires a supported mobile device.');
      return false;
    }
    var foreground = await Permission.locationWhenInUse.status;
    if (!foreground.isGranted && !foreground.isPermanentlyDenied &&
        !foreground.isRestricted) {
      foreground = await Permission.locationWhenInUse.request();
    }
    if (!mounted) return false;
    if (!foreground.isGranted) {
      final settings = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Enable Location'),
          content: const Text('Location is required for nearby stores, distances and store visits. Allow location while using the app, then sign in again.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open Settings')),
          ],
        ),
      );
      if (settings == true) await openAppSettings();
      return false;
    }
    final service = await Permission.location.serviceStatus;
    if (!service.isEnabled) {
      if (!mounted) return false;
      final enable = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Enable Location'),
          content: const Text('Location (GPS) is turned off. Turn it on to sign in as a manager. Return to this page and tap Sign in again.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Enable Location')),
          ],
        ),
      );
      if (enable == true) await Geolocator.openLocationSettings();
      return false;
    }
    return true;
  }

  Future<void> _requestPermission(Permission permission, String name) async {
    try {
      var status = await permission.status;
      if (!mounted || status.isGranted || status.isLimited ||
          status.isProvisional) {
        return;
      }
      if (!status.isPermanentlyDenied && !status.isRestricted) {
        status = await permission.request();
      }
      if (!mounted || status.isGranted || status.isLimited ||
          status.isProvisional) {
        return;
      }
      if (status.isPermanentlyDenied) {
        final openSettings = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text('Enable $name'),
            content: Text(name == 'Location'
                ? 'Allow location in App Settings for location-based manager features.'
                : 'Allow notifications in App Settings to receive updates.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Later')),
              TextButton(onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Open Settings')),
            ],
          ),
        );
        if (openSettings == true) await openAppSettings();
      }
    } catch (e) {
      debugPrint('Permission request failed: $name: $e');
    }
  }

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      // Real API login. Token is saved in TokenStorage by AuthService.
      final result = await AuthService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      final role = result['role']?.toString().toLowerCase().trim();
      final dynamic userData = result['user'];
      debugPrint('Login success. Role: $role');

      // Read the authenticated user's actual name from the login API response.
      String loggedInName = '';
      if (userData is Map) {
        final candidates = [
          userData['name'],
          userData['full_name'],
          userData['fullName'],
          userData['display_name'],
          userData['displayName'],
          userData['username'],
          userData['first_name'],
        ];
        for (final candidate in candidates) {
          final value = candidate?.toString().trim() ?? '';
          if (value.isNotEmpty && value.toLowerCase() != 'null') {
            loggedInName = value;
            break;
          }
        }
      }
      if (loggedInName.isEmpty) {
        loggedInName = _emailController.text.trim().split('@').first;
      }

      Widget? nextScreen;
      if (role == 'area_manager' || role == 'manager') {
        nextScreen = AreaManagerDashboard(userName: loggedInName);
      } else if (role == 'client') {
        // Only use a customer ID explicitly supplied by the authenticated API.
        // The login user ID is not necessarily the customer ID.
        final parsedCustomerId = int.tryParse('${result['customer_id'] ?? ''}');
        var customerId = parsedCustomerId != null && parsedCustomerId > 0
            ? parsedCustomerId
            : null;
        if (customerId == null && userData is Map) {
          final email = (userData['email'] ?? '').toString().trim();
          try {
            customerId = await ClientDashboardService.resolveCustomerId(email);
          } catch (e) {
            await TokenStorage.deleteToken();
            throw Exception('Unable to resolve customer account: $e');
          }
        }
        if (!mounted) return;
        if (customerId == null || customerId <= 0) {
          await TokenStorage.deleteToken();
          throw Exception('Customer account is not linked. Please contact your administrator.');
        }
        debugPrint('Login customer ID available: ${customerId != null}');

        nextScreen = ClientDashboard(
          userName: loggedInName,
          customerId: customerId,
        );
      }

      if (nextScreen == null) {
        throw Exception('Unknown role: $role');
      }

      if (role == 'manager' || role == 'area_manager') {
        if (!await _requireManagerLocation()) {
          await TokenStorage.deleteToken();
          return;
        }
      }
      if (!mounted) return;
      if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
        await _requestPermission(Permission.notification, 'Notification');
      }
      if (!mounted) return;

      if (role == 'manager' || role == 'area_manager') {
        if (!await _requireManagerLocation()) {
          await TokenStorage.deleteToken();
          return;
        }
      }
      if (!mounted) return;

      // Register push notifications only for client users.
      if (role == 'client') {
        unawaited(
          NotificationApiService.startClientNotifications(),
        );
      }

      final screen = nextScreen;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => screen),
      );
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _forgotPassword() {
    _showError('Contact Support to reset your password.');
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.width < 420;
    final shortMobile = compact && screen.height < 760;
    final horizontalCardMargin = compact ? 17.0 : 34.0;
    final cardHorizontalPadding = compact ? 26.0 : 46.0;
    final cardRadius = compact ? 32.0 : 42.0;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: navy,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [navyLight, Color(0xFF07132F)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Center(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    0,
                    compact ? 12 : 18,
                    0,
                    (compact ? 18 : 28) +
                        MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 0,
                      maxWidth: 650,
                    ),
                    child: Container(
                      width: double.infinity,
                      margin: EdgeInsets.symmetric(
                        horizontal: horizontalCardMargin,
                      ),
                      padding: EdgeInsets.fromLTRB(
                        cardHorizontalPadding,
                        shortMobile ? 22 : (compact ? 28 : 44),
                        cardHorizontalPadding,
                        shortMobile ? 20 : (compact ? 24 : 36),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFEFF),
                        borderRadius: BorderRadius.circular(cardRadius),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .16),
                            blurRadius: 32,
                            offset: const Offset(0, 16),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(begin: 0.88, end: 1.0),
                                duration: const Duration(milliseconds: 900),
                                curve: Curves.easeOutBack,
                                builder: (context, scale, child) {
                                  return Opacity(
                                    opacity: scale.clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: scale,
                                      child: child,
                                    ),
                                  );
                                },
                                child: SizedBox(
                                  width: compact ? 112 : 136,
                                  height: compact ? 76 : 96,
                                  child: Image.asset(
                                    'assets/images/zulekha_app_logo.png',
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                                height: shortMobile ? 24 : (compact ? 30 : 48)),
                            Row(
                              children: [
                                Container(
                                  width: 43,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Text(
                                  'WELCOME BACK',
                                  style: _font.copyWith(
                                    color: const Color(0xFF8E1744),
                                    fontSize: compact ? 13 : 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: .7,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 16 : 22),
                            Text(
                              'Sign in to continue',
                              maxLines: 1,
                              softWrap: false,
                              style: _font.copyWith(
                                color: const Color(0xFF071638),
                                fontSize: compact ? 27 : 40,
                                height: 1.12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.5,
                              ),
                            ),
                            SizedBox(height: compact ? 10 : 16),
                            Text(
                              'Enter your username and password to continue.',
                              style: _font.copyWith(
                                color: muted,
                                fontSize: compact ? 15 : 17,
                                height: 1.45,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: compact ? 17 : 28),
                            _loginField(
                              controller: _emailController,
                              hint: 'Enter your email',
                              icon: Icons.person_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter your email';
                                }
                                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                    .hasMatch(value.trim())) {
                                  return 'Please enter a valid email';
                                }
                                return null;
                              },
                            ),
                            SizedBox(height: compact ? 11 : 16),
                            _loginField(
                              controller: _passwordController,
                              hint: 'Enter your password',
                              icon: Icons.lock_outline_rounded,
                              obscureText: _hidePassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _signIn(),
                              suffix: IconButton(
                                onPressed: () => setState(
                                  () => _hidePassword = !_hidePassword,
                                ),
                                icon: Icon(
                                  _hidePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: const Color(0xFF7E8798),
                                  size: 27,
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your password';
                                }
                                if (value.length < 4) {
                                  return 'Password must contain at least 4 characters';
                                }
                                return null;
                              },
                            ),
                            SizedBox(height: compact ? 12 : 18),
                            Row(
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => setState(
                                    () => _rememberMe = !_rememberMe,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: compact ? 30 : 36,
                                        height: compact ? 30 : 36,
                                        decoration: BoxDecoration(
                                          color: _rememberMe
                                              ? accent
                                              : Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(5),
                                          border: Border.all(
                                            color: _rememberMe
                                                ? accent
                                                : const Color(0xFFB9BEC9),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: _rememberMe
                                            ? Icon(
                                                Icons.check,
                                                color: Colors.white,
                                                size: compact ? 24 : 29,
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 13),
                                      Text(
                                        'Remember',
                                        style: _font.copyWith(
                                          color: muted,
                                          fontSize: compact ? 13 : 17,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: _forgotPassword,
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Forgot password?',
                                    style: _font.copyWith(
                                      color: const Color(0xFF97103F),
                                      fontSize: compact ? 12 : 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 17 : 30),
                            SizedBox(
                              width: double.infinity,
                              height: compact ? 58 : 82,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFC10B4C),
                                      Color(0xFF970033),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(50),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: .19),
                                      blurRadius: 20,
                                      offset: const Offset(0, 9),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _signIn,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    shadowColor: Colors.transparent,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 26,
                                          height: 26,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              'Sign in',
                                              style: _font.copyWith(
                                                fontSize: compact ? 18 : 23,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(width: 24),
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: compact ? 29 : 38,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                            SizedBox(height: compact ? 18 : 32),
                            Row(
                              children: [
                                const Expanded(
                                  child: Divider(
                                    color: Color(0xFFD9DCE3),
                                    thickness: 1.4,
                                  ),
                                ),
                                const SizedBox(width: 17),
                                Icon(
                                  Icons.verified_user_outlined,
                                  color: const Color(0xFF19345D),
                                  size: compact ? 25 : 30,
                                ),
                                const SizedBox(width: 11),
                                Text(
                                  'Secure login',
                                  style: _font.copyWith(
                                    color: const Color(0xFF19345D),
                                    fontSize: compact ? 13 : 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 17),
                                const Expanded(
                                  child: Divider(
                                    color: Color(0xFFD9DCE3),
                                    thickness: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _loginField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    bool obscureText = false,
    Widget? suffix,
    String? Function(String?)? validator,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      scrollPadding: const EdgeInsets.only(top: 24, bottom: 160),
      onFieldSubmitted: onSubmitted,
      validator: validator,
      style: _font.copyWith(
        color: const Color(0xFF1B2A4A),
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      cursorColor: accent,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: _font.copyWith(
          color: muted,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 17, right: 13),
          child: Icon(icon, color: const Color(0xFF778398), size: 25),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 58),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(23),
          borderSide: const BorderSide(color: fieldBorder, width: 1.8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(23),
          borderSide: const BorderSide(color: fieldBorder, width: 1.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(23),
          borderSide: const BorderSide(color: accent, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.4),
        ),
      ),
    );
  }
}

