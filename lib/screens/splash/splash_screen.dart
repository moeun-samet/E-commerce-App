import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/constants/api_constants.dart';
import '../../core/constants/app_colors.dart';
import '../../core/storage/storage_service.dart';
import '../../state/animation_settings_controller.dart';
import '../../state/app_settings_controller.dart';
import '../../state/auth_controller.dart';
import '../../widgets/liquid_glass.dart';
import '../auth/login_screen.dart';
import '../role_home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeAnimation = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );

    _scaleAnimation = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _animController.forward();
    _bootstrapApp();
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _bootstrapApp() async {
    final storage = await StorageService.getInstance();
    final customUrl = storage.getServerUrl();
    if (customUrl != null && customUrl.isNotEmpty) {
      const configuredUrl = String.fromEnvironment('API_BASE_URL');
      final savedBaseUrl = ApiConstants.normalizeBaseUrl(customUrl);
      final targetBaseUrl = configuredUrl.isEmpty
          ? ApiConstants.normalizeBaseUrl(ApiConstants.defaultBaseUrl)
          : ApiConstants.normalizeBaseUrl(configuredUrl);

      if (savedBaseUrl.startsWith('http://') &&
          targetBaseUrl.startsWith('https://')) {
        ApiConstants.setFullBaseUrl(targetBaseUrl);
        await storage.saveServerUrl(targetBaseUrl);
      } else {
        ApiConstants.setFullBaseUrl(savedBaseUrl);
      }
    }

    await Future.wait([
      AuthController.instance.initialize(),
      AnimationSettingsController.instance.initialize(),
      AppSettingsController.instance.initialize(),
    ]);
    if (!mounted) return;

    final completer = Completer<void>();
    _splashTimer = Timer(const Duration(milliseconds: 900), () {
      if (!completer.isCompleted) completer.complete();
    });
    await completer.future;

    if (!mounted) return;

    if (AuthController.instance.isAuthenticated) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const RoleHomeScreen()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Liquid Glass Framed App Logo
                    LiquidGlassContainer(
                      borderRadius: 34,
                      blurSigma: 24,
                      padding: const EdgeInsets.all(10),
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x3302569B),
                              blurRadius: 24,
                              offset: Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.asset(
                            'assets/images/omni-logo.png',
                            width: 96,
                            height: 96,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // App Title
                    const Text(
                      'Multi Shop',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // App Subtitle in Khmer
                    const Text(
                      'កុម្ម៉ង់ទំនិញ និងម្ហូបអាហារដឹកជូនរហ័សទាន់ចិត្ត',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 40),

                    // Frosted Liquid Glass Loading Pill
                    LiquidGlassContainer(
                      borderRadius: 20,
                      blurSigma: 18,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.primary),
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'កំពុងបើកកម្មវិធី...',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
