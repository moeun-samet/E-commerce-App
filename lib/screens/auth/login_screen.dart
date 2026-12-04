import 'package:flutter/material.dart';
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

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginEmailController.dispose();
    _loginPasswordController.dispose();
    _regNameController.dispose();
    _regEmailController.dispose();
    _regPhoneController.dispose();
    _regPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AuthController.instance.errorMessage ??
              'ចូលគណនីមិនបានជោគជ័យ សូមពិនិត្យមើល Email និង Password'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleRegister() async {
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AuthController.instance.errorMessage ??
              'ការចុះឈ្មោះមានបញ្ហា សូមសាកល្បងម្តងទៀត'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: ApiConstants.googleClientId,
        scopes: const ['email', 'profile'],
      );
      try {
        await googleSignIn.signOut();
      } catch (_) {}
      final account = await googleSignIn.signIn();
      if (account == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw Exception('មិនអាចទទួលបាន Google ID Token បានទេ។');
      }

      final success = await AuthController.instance.loginWithGoogle(idToken);
      if (!mounted) return;
      setState(() => _isLoading = false);

      if (success) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RoleHomeScreen()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AuthController.instance.errorMessage ??
                'ការចូលដោយ Google មានបញ្ហា សូមសាកល្បងម្ដងទៀត'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Google Sign-In មិនបានជោគជ័យ៖ ${error.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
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
                  const Text(
                    'បញ្ចូលអាសយដ្ឋាន API Server:',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 10),
                  const Text(
                    'Android emulator ប្រើ 10.0.2.2។ បើប្រើទូរសព្ទពិត សូមដាក់ Wi-Fi IP របស់កុំព្យូទ័រ (ឧ. 192.168.1.10) ហើយឱ្យឧបករណ៍ទាំងពីរភ្ជាប់ Wi-Fi ដូចគ្នា។',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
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
                onPressed: isCheckingConnection
                    ? null
                    : () => Navigator.pop(ctx),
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
                  isCheckingConnection ? 'កំពុងត្រួតពិនិត្យ…' : 'សាកភ្ជាប់',
                ),
              ),
              ElevatedButton(
                onPressed: isCheckingConnection
                    ? null
                    : () async {
                        String newUrl;
                        try {
                          newUrl = ApiConstants.normalizeBaseUrl(
                            controller.text,
                          );
                        } on FormatException catch (error) {
                          setDialogState(() {
                            connectionSucceeded = false;
                            connectionMessage = error.message;
                          });
                          return;
                        }

                        setDialogState(() {
                          isCheckingConnection = true;
                          connectionMessage = null;
                        });
                        try {
                          await ApiClient().checkServerConnection(newUrl);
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
    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.white.withValues(alpha: 0.55),
          elevation: 0,
        titleSpacing: 16,
        title: const ServerStatusPill(),
        actions: [
          IconButton(
            tooltip: 'Server Settings (កំណត់ Server)',
            icon: const Icon(Icons.settings_ethernet,
                color: AppColors.textSecondary),
            onPressed: _showServerConfigModal,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Logo Header
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x3302569B),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/images/omni-logo.png',
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Multi Shop',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'សូមជ្រើសរើសដើម្បីចូលគណនី ឬចុះឈ្មោះប្រើប្រាស់',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),

              // Tab Bar (Sign In / Register)
              LiquidGlassContainer(
                borderRadius: 18,
                blurSigma: 18,
                padding: const EdgeInsets.all(4),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelColor: Colors.white,
                  unselectedLabelColor: AppColors.textSecondary,
                  labelStyle: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                  dividerColor: Colors.transparent,
                  tabs: const [
                    Tab(text: 'ចូលគណនី (Sign In)'),
                    Tab(text: 'ចុះឈ្មោះ (Register)'),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Tab Views
              SizedBox(
                height: 340,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // =========================
                    // TAB 1: SIGN IN FORM
                    // =========================
                    Form(
                      key: _loginFormKey,
                      child: Column(
                        children: [
                          CustomTextField(
                            controller: _loginEmailController,
                            label: 'Email (អ៊ីមែល)',
                            hint: 'you@example.com',
                            prefixIcon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty)
                                return 'សូមបញ្ចូលអ៊ីមែល';
                              if (!val.contains('@'))
                                return 'ទម្រង់អ៊ីមែលមិនត្រឹមត្រូវ';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            controller: _loginPasswordController,
                            label: 'Password (ពាក្យសម្ងាត់)',
                            hint: '••••••••',
                            isPassword: true,
                            prefixIcon: Icons.lock_outline,
                            validator: (val) {
                              if (val == null || val.isEmpty)
                                return 'សូមបញ្ចូលពាក្យសម្ងាត់';
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          CustomButton(
                            text: 'ចូលគណនី (Sign In)',
                            onPressed: _handleLogin,
                            isLoading: _isLoading,
                          ),
                        ],
                      ),
                    ),

                    // =========================
                    // TAB 2: REGISTER FORM
                    // =========================
                    Form(
                      key: _registerFormKey,
                      child: Column(
                        children: [
                          CustomTextField(
                            controller: _regNameController,
                            label: 'Full Name (ឈ្មោះពេញ)',
                            hint: 'ឧ. ហេង សុវណ្ណារ៉ា',
                            prefixIcon: Icons.person_outline,
                            validator: (val) =>
                                val == null || val.trim().isEmpty
                                    ? 'សូមបញ្ចូលឈ្មោះរបស់អ្នក'
                                    : null,
                          ),
                          const SizedBox(height: 10),
                          CustomTextField(
                            controller: _regEmailController,
                            label: 'Email (អ៊ីមែល)',
                            hint: 'customer@gmail.com',
                            prefixIcon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty)
                                return 'សូមបញ្ចូលអ៊ីមែល';
                              if (!val.contains('@'))
                                return 'ទម្រង់អ៊ីមែលមិនត្រឹមត្រូវ';
                              return null;
                            },
                          ),
                          const SizedBox(height: 10),
                          CustomTextField(
                            controller: _regPasswordController,
                            label: 'Password (ពាក្យសម្ងាត់យ៉ាងតិច ៦ ខ្ទង់)',
                            hint: '••••••••',
                            isPassword: true,
                            prefixIcon: Icons.lock_outline,
                            validator: (val) {
                              if (val == null || val.length < 6)
                                return 'ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច ៦ ខ្ទង់';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          CustomButton(
                            text: 'បង្កើតគណនីថ្មី (Create Account)',
                            onPressed: _handleRegister,
                            isLoading: _isLoading,
                            backgroundColor: AppColors.success,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'ឬ (OR)',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isLoading ? null : _handleGoogleSignIn,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  side: const BorderSide(color: AppColors.border),
                ),
                icon: const Icon(Icons.g_mobiledata, size: 24),
                label: const Text(
                  'ចូលដោយ Google (Continue with Google)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shield_outlined,
                      size: 14, color: AppColors.textMuted),
                  SizedBox(width: 4),
                  Text(
                    'PostgreSQL • Multi-Branch Ready',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
