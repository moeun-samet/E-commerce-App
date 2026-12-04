import 'package:flutter/material.dart';
import '../../core/constants/api_constants.dart';
import '../../core/constants/app_colors.dart';
import '../../core/storage/storage_service.dart';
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

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _animController.forward();
    _bootstrapApp();
  }

  @override
  void dispose() {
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

    await AuthController.instance.initialize();
    await Future.delayed(const Duration(milliseconds: 500));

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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Modern App Icon
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x3302569B),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Image.asset(
                      'assets/images/omni-logo.png',
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // App Title
                const Text(
                  'Multi Shop',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),

                // App Subtitle in Khmer
                const Text(
                  'កុម្ម៉ង់ទំនិញ និងម្ហូបអាហារដឹកជូនរហ័សទាន់ចិត្ត',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 48),

                // Spinner
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
