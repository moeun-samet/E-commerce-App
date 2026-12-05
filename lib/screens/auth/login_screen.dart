import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/constants/api_constants.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/storage_service.dart';
import '../../state/auth_controller.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/server_status_pill.dart';
import '../role_home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  int _selectedTab = 0; // 0 = Sign In, 1 = Register

  // Sign In Form Controllers
  final _loginEmailController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  final _loginFormKey = GlobalKey<FormState>();

  // Register Form Controllers
  final _regNameController = TextEditingController();
  final _regEmailController = TextEditingController();
  final _regPhoneController = TextEditingController();
  final _regPasswordController = TextEditingController();
  final _registerFormKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _isGoogleLoading = false;

  @override
  void dispose() {
    _loginEmailController.dispose();
    _loginPasswordController.dispose();
    _regNameController.dispose();
    _regEmailController.dispose();
    _regPhoneController.dispose();
    _regPasswordController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (_isLoading || _isGoogleLoading) return;
    if (!_loginFormKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final success = await AuthController.instance.login(
      _loginEmailController.text.trim(),
      _loginPasswordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const RoleHomeScreen()),
      );
    } else {
      _showError(AuthController.instance.errorMessage ??
          'ចូលគណនីមិនបានជោគជ័យ សូមពិនិត្យមើល Email និង Password');
    }
  }

  Future<void> _handleRegister() async {
    if (_isLoading || _isGoogleLoading) return;
    if (!_registerFormKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final success = await AuthController.instance.register(
      email: _regEmailController.text.trim(),
      password: _regPasswordController.text,
      fullName: _regNameController.text.trim(),
      phone: _regPhoneController.text.trim().isNotEmpty
          ? _regPhoneController.text.trim()
          : null,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const RoleHomeScreen()),
      );
    } else {
      _showError(AuthController.instance.errorMessage ??
          'ការចុះឈ្មោះមានបញ្ហា សូមសាកល្បងម្តងទៀត');
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isLoading || _isGoogleLoading) return;
    setState(() => _isGoogleLoading = true);
    try {
      final googleSignIn = GoogleSignIn(
        clientId: kIsWeb ? ApiConstants.googleClientId : null,
        serverClientId: kIsWeb ? null : ApiConstants.googleClientId,
        scopes: const ['email', 'profile'],
      );
      if (!kIsWeb) {
        try {
          await googleSignIn.signOut();
        } catch (_) {}
      }

      final account = await googleSignIn.signIn();
      if (account == null) {
        if (mounted) setState(() => _isGoogleLoading = false);
        return;
      }

      final auth = await account.authentication;
      final token = (auth.idToken != null && auth.idToken!.isNotEmpty)
          ? auth.idToken
          : auth.accessToken;
      if (token == null || token.isEmpty) {
        throw Exception('មិនអាចទទួលបាន Google Token បានទេ។');
      }

      final success = await AuthController.instance.loginWithGoogle(token);
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);

      if (success) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RoleHomeScreen()),
        );
      } else {
        _showError(AuthController.instance.errorMessage ??
            'ការចូលដោយ Google មានបញ្ហា សូមសាកល្បងម្ដងទៀត');
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);
      final code = error.code.toLowerCase();
      if (code.contains('network')) {
        _showError('សូមពិនិត្យការតភ្ជាប់អ៊ីនធឺណិត រួចសាកល្បងម្ដងទៀត។');
      } else if (code.contains('canceled') || code.contains('cancelled')) {
        return;
      } else {
        _showError('មិនអាចភ្ជាប់គណនី Google បានទេ (${error.code})');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);
      _showError(
        'Google Sign-In មិនបានជោគជ័យ៖ ${error.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  void _showServerConfigModal() {
    final controller = TextEditingController(text: ApiConstants.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) {
        var isCheckingConnection = false;
        String? connectionMessage;
        var connectionSucceeded = false;

        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.dns_outlined, color: AppColors.primary, size: 22),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Server Connection (API URL)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ServerStatusPill(fullWidth: true),
                  const SizedBox(height: 12),
                  const Text(
                    'បញ្ចូលអាសយដ្ឋាន API Server:',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      hintText: 'http://192.168.1.10:8000/api/v1',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ActionChip(
                        label: const Text(
                          'Render Cloud (Production)',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          controller.text = ApiConstants.productionBaseUrl;
                          setDialogState(() {
                            connectionMessage = null;
                            connectionSucceeded = false;
                          });
                        },
                      ),
                      ActionChip(
                        label: const Text(
                          'Android Emulator (10.0.2.2)',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          controller.text = 'http://10.0.2.2:8000/api/v1';
                          setDialogState(() {
                            connectionMessage = null;
                            connectionSucceeded = false;
                          });
                        },
                      ),
                    ],
                  ),
                  if (connectionMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      connectionMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        color: connectionSucceeded
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    isCheckingConnection ? null : () => Navigator.pop(ctx),
                child: const Text('បោះបង់'),
              ),
              TextButton(
                onPressed: isCheckingConnection
                    ? null
                    : () async {
                        setDialogState(() {
                          isCheckingConnection = true;
                          connectionMessage = null;
                          connectionSucceeded = false;
                        });
                        try {
                          await ApiClient()
                              .checkServerConnection(controller.text);
                          setDialogState(() {
                            connectionSucceeded = true;
                            connectionMessage = 'ភ្ជាប់ទៅ Server បានជោគជ័យ';
                          });
                        } catch (error) {
                          setDialogState(() {
                            connectionMessage = error.toString();
                          });
                        } finally {
                          setDialogState(() => isCheckingConnection = false);
                        }
                      },
                child: Text(
                  isCheckingConnection ? 'កំពុងសាក...' : 'សាកល្បង',
                ),
              ),
              ElevatedButton(
                onPressed: isCheckingConnection
                    ? null
                    : () async {
                        final rawUrl = controller.text.trim();
                        if (rawUrl.isEmpty) return;

                        setDialogState(() {
                          isCheckingConnection = true;
                          connectionMessage = null;
                          connectionSucceeded = false;
                        });

                        try {
                          await ApiClient().checkServerConnection(rawUrl);
                          final newUrl = ApiConstants.normalizeBaseUrl(rawUrl);
                          ApiConstants.setFullBaseUrl(newUrl);
                          final storage = await StorageService.getInstance();
                          await storage.saveServerUrl(newUrl);
                          if (!mounted || !ctx.mounted) return;
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Server URL connected: $newUrl'),
                              backgroundColor: AppColors.success,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } catch (error) {
                          setDialogState(() {
                            connectionSucceeded = false;
                            connectionMessage = error.toString();
                          });
                        } finally {
                          if (ctx.mounted) {
                            setDialogState(
                              () => isCheckingConnection = false,
                            );
                          }
                        }
                      },
                child: const Text('សាក និងរក្សាទុក'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isLoading || _isGoogleLoading;

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: 'កំណត់ Server',
                icon: const Icon(Icons.tune_rounded,
                    color: AppColors.textSecondary, size: 22),
                onPressed: _showServerConfigModal,
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                // Brand Header
                LiquidGlassEntrance(
                  index: 0,
                  child: Column(
                    children: [
                      LiquidGlassContainer(
                        borderRadius: 26,
                        blurSigma: 20,
                        padding: const EdgeInsets.all(6),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.asset(
                            'assets/images/omni-logo.png',
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Multi Shop',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _selectedTab == 0
                            ? 'សូមស្វាគមន៍ត្រឡប់មកវិញ! ចូលគណនីដើម្បីបន្ត'
                            : 'បង្កើតគណនីថ្មីដើម្បីកុម្ម៉ង់ទំនិញរហ័សទាន់ចិត្ត',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // Segmented Liquid Glass Pill Switcher
                LiquidGlassEntrance(
                  index: 1,
                  child: LiquidGlassContainer(
                    borderRadius: 20,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        _AuthTabButton(
                          label: 'ចូលគណនី',
                          selected: _selectedTab == 0,
                          onTap: busy
                              ? null
                              : () => setState(() => _selectedTab = 0),
                        ),
                        _AuthTabButton(
                          label: 'បង្កើតគណនី',
                          selected: _selectedTab == 1,
                          onTap: busy
                              ? null
                              : () => setState(() => _selectedTab = 1),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Frosted Liquid Glass Form Card
                LiquidGlassEntrance(
                  index: 2,
                  child: LiquidGlassContainer(
                    borderRadius: 26,
                    blurSigma: 24,
                    padding: const EdgeInsets.all(20),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _selectedTab == 0
                            ? _buildSignInForm()
                            : _buildRegisterForm(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Divider
                LiquidGlassEntrance(
                  index: 3,
                  child: Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: AppColors.border.withValues(alpha: 0.7),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'ឬ',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: AppColors.border.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Google Sign-In Liquid Glass Button
                LiquidGlassEntrance(
                  index: 4,
                  child: LiquidGlassContainer(
                    borderRadius: 20,
                    blurSigma: 20,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: busy ? null : _handleGoogleSignIn,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_isGoogleLoading) ...[
                                const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'កំពុងភ្ជាប់គណនី Google...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ] else ...[
                                const _GoogleLogoBadge(),
                                const SizedBox(width: 12),
                                const Text(
                                  'បន្តជាមួយ Google',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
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
          ),
        ),
      ),
    );
  }

  Widget _buildSignInForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        key: const ValueKey('sign_in_form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextField(
            controller: _loginEmailController,
            label: 'អ៊ីមែល (Email)',
            hint: 'you@example.com',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'សូមបញ្ចូលអ៊ីមែល';
              }
              if (!val.contains('@')) {
                return 'ទម្រង់អ៊ីមែលមិនត្រឹមត្រូវ';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: _loginPasswordController,
            label: 'ពាក្យសម្ងាត់ (Password)',
            hint: '••••••••',
            isPassword: true,
            prefixIcon: Icons.lock_outline,
            validator: (val) {
              if (val == null || val.isEmpty) {
                return 'សូមបញ្ចូលពាក្យសម្ងាត់';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          CustomButton(
            text: 'ចូលគណនី',
            icon: Icons.login_rounded,
            onPressed: _handleLogin,
            isLoading: _isLoading,
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm() {
    return Form(
      key: _registerFormKey,
      child: Column(
        key: const ValueKey('register_form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextField(
            controller: _regNameController,
            label: 'ឈ្មោះពេញ (Full Name)',
            hint: 'ឧ. ហេង សុវណ្ណារ៉ា',
            prefixIcon: Icons.person_outline,
            validator: (val) => val == null || val.trim().isEmpty
                ? 'សូមបញ្ចូលឈ្មោះរបស់អ្នក'
                : null,
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _regEmailController,
            label: 'អ៊ីមែល (Email)',
            hint: 'customer@gmail.com',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'សូមបញ្ចូលអ៊ីមែល';
              }
              if (!val.contains('@')) {
                return 'ទម្រង់អ៊ីមែលមិនត្រឹមត្រូវ';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _regPhoneController,
            label: 'លេខទូរស័ព្ទ (មិនចាំបាច់)',
            hint: '012 345 678',
            prefixIcon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _regPasswordController,
            label: 'ពាក្យសម្ងាត់ (យ៉ាងតិច ៦ ខ្ទង់)',
            hint: '••••••••',
            isPassword: true,
            prefixIcon: Icons.lock_outline,
            validator: (val) {
              if (val == null || val.length < 6) {
                return 'ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច ៦ ខ្ទង់';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          CustomButton(
            text: 'បង្កើតគណនីថ្មី',
            icon: Icons.person_add_alt_1_rounded,
            onPressed: _handleRegister,
            isLoading: _isLoading,
            backgroundColor: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class _AuthTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _AuthTabButton({
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleLogoBadge extends StatelessWidget {
  const _GoogleLogoBadge();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 22,
      height: 22,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius * 0.78);
    final strokeWidth = size.width * 0.22;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red top-left
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);

    // Yellow left
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.38, false, paint);

    // Green bottom
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.65, false, paint);

    // Blue right + horizontal bar
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.80, false, paint);
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(size.width * 0.92, center.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
