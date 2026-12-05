import 'package:flutter/material.dart';
import '../../core/constants/api_constants.dart';
import '../../core/constants/app_colors.dart';
import '../../core/storage/storage_service.dart';
import '../../state/auth_controller.dart';
import '../../state/cart_controller.dart';
import '../../widgets/liquid_glass.dart';
import '../auth/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _savedAddress;
  String? _savedPhone;

  @override
  void initState() {
    super.initState();
    _loadSavedInfo();
  }

  Future<void> _loadSavedInfo() async {
    final storage = await StorageService.getInstance();
    if (!mounted) return;
    setState(() {
      final addr = storage.getDeliveryAddress()?.trim();
      final phone = storage.getContactPhone()?.trim();
      _savedAddress = (addr != null && addr.isNotEmpty) ? addr : null;
      _savedPhone = (phone != null && phone.isNotEmpty) ? phone : null;
    });
  }

  void _showEditDeliveryDialog() {
    final addrCtrl = TextEditingController(text: _savedAddress ?? '');
    final phoneCtrl = TextEditingController(
      text: _savedPhone ?? AuthController.instance.currentUser?.phone ?? '',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'ព័ត៌មានទំនាក់ទំនង និងទីតាំងដឹក',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'លេខទូរស័ព្ទ',
                prefixIcon: Icon(Icons.phone_outlined, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: addrCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'អាសយដ្ឋានដឹកជញ្ជូន',
                prefixIcon: Icon(Icons.location_on_outlined, size: 18),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('បោះបង់'),
          ),
          ElevatedButton(
            onPressed: () async {
              final storage = await StorageService.getInstance();
              final newAddr = addrCtrl.text.trim();
              final newPhone = phoneCtrl.text.trim();
              await storage.saveDeliveryAddress(newAddr);
              await storage.saveContactPhone(newPhone);
              if (!mounted) return;
              setState(() {
                _savedAddress = newAddr.isNotEmpty ? newAddr : null;
                _savedPhone = newPhone.isNotEmpty ? newPhone : null;
              });
              if (ctx.mounted) Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('បានរក្សាទុកព័ត៌មានរួចរាល់'),
                  backgroundColor: AppColors.success,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('រក្សាទុក'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.support_agent_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Text('មជ្ឈមណ្ឌលជំនួយ',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ត្រូវការជំនួយជាមួយការកុម្ម៉ង់ ឬការដឹកជញ្ជូន?',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            SizedBox(height: 12),
            Text('ម៉ោងធ្វើការ: 07:00 ព្រឹក - 10:00 យប់',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            SizedBox(height: 4),
            Text('លេខទំនាក់ទំនង: +855 12 000 000',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('យល់ព្រម'),
          ),
        ],
      ),
    );
  }

  void _showServerModal() {
    final controller = TextEditingController(text: ApiConstants.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('កំណត់ Server URL',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ផ្លាស់ប្តូរអាសយដ្ឋាន API Server សម្រាប់ការតភ្ជាប់:',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'https://...',
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(
                  label:
                      const Text('Production', style: TextStyle(fontSize: 11)),
                  onPressed: () =>
                      controller.text = ApiConstants.productionBaseUrl,
                ),
                ActionChip(
                  label: const Text('Android (10.0.2.2)',
                      style: TextStyle(fontSize: 11)),
                  onPressed: () =>
                      controller.text = 'http://10.0.2.2:8000/api/v1',
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('បោះបង់'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newUrl = controller.text.trim();
              if (newUrl.isNotEmpty) {
                ApiConstants.setFullBaseUrl(newUrl);
                final storage = await StorageService.getInstance();
                await storage.saveServerUrl(newUrl);
                if (!mounted) return;
                if (ctx.mounted) Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Server URL updated: $newUrl'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            child: const Text('រក្សាទុក'),
          ),
        ],
      ),
    );
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ចាកចេញពីគណនី',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: const Text('តើអ្នកពិតជាចង់ចាកចេញពីគណនីនេះមែនទេ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('បោះបង់'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () async {
              Navigator.pop(ctx);
              await AuthController.instance.logout();
              CartController.instance.clearCart();
              if (mounted) {
                Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text('ចាកចេញ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthController.instance.currentUser;
    final displayPhone = (user?.phone != null && user!.phone!.trim().isNotEmpty)
        ? user.phone!
        : (_savedPhone ?? 'មិនទាន់កំណត់');

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: LiquidGlassAppBar(
        title: const Text('គណនីរបស់ខ្ញុំ'),
        actions: [
          IconButton(
            tooltip: 'កំណត់ការតភ្ជាប់',
            icon: const Icon(Icons.tune_rounded,
                color: AppColors.textSecondary, size: 22),
            onPressed: _showServerModal,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Profile Card
            LiquidGlassContainer(
              borderRadius: 26,
              blurSigma: 22,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: const Color(0xFFE0F2FE),
                          backgroundImage: user?.avatarUrl != null
                              ? NetworkImage(user!.avatarUrl!)
                              : null,
                          child: user?.avatarUrl == null
                              ? Text(
                                  user?.displayName
                                          .substring(0, 1)
                                          .toUpperCase() ??
                                      'U',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.displayName ?? 'អតិថិជន',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.email ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified_rounded,
                                      size: 13, color: AppColors.primary),
                                  SizedBox(width: 4),
                                  Text(
                                    'សមាជិក Multi Shop',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    height: 1,
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: CartController.instance,
                    builder: (context, _) {
                      return Row(
                        children: [
                          _ProfileStat(
                            label: 'កន្ត្រកទំនិញ',
                            value: '${CartController.instance.totalItemCount} មុខ',
                          ),
                          _StatDivider(),
                          _ProfileStat(
                            label: 'ទីតាំងដឹក',
                            value: _savedAddress != null
                                ? 'បានកំណត់'
                                : 'មិនទាន់មាន',
                          ),
                          _StatDivider(),
                          const _ProfileStat(
                            label: 'ស្ថានភាព',
                            value: 'សកម្ម',
                            valueColor: AppColors.success,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Section 1: Personal & Delivery Info
            const Padding(
              padding: EdgeInsets.only(left: 6, bottom: 8),
              child: Text(
                'ព័ត៌មានផ្ទាល់ខ្លួន និងការដឹកជញ្ជូន',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            LiquidGlassContainer(
              borderRadius: 22,
              blurSigma: 20,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _ProfileTile(
                    icon: Icons.person_outline_rounded,
                    title: 'ឈ្មោះគណនី',
                    subtitle: user?.displayName ?? 'អតិថិជន',
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.phone_outlined,
                    title: 'លេខទូរស័ព្ទ',
                    subtitle: displayPhone,
                    onTap: _showEditDeliveryDialog,
                    showChevron: true,
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.location_on_outlined,
                    title: 'អាសយដ្ឋានដឹកជញ្ជូន',
                    subtitle: _savedAddress ?? 'ចុចដើម្បីបន្ថែមអាសយដ្ឋាន',
                    onTap: _showEditDeliveryDialog,
                    showChevron: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Section 2: Preferences & Support
            const Padding(
              padding: EdgeInsets.only(left: 6, bottom: 8),
              child: Text(
                'ការកំណត់ និងជំនួយ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            LiquidGlassContainer(
              borderRadius: 22,
              blurSigma: 20,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  const _ProfileTile(
                    icon: Icons.language_rounded,
                    title: 'ភាសា (Language)',
                    subtitle: 'ភាសាខ្មែរ',
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.help_outline_rounded,
                    title: 'មជ្ឈមណ្ឌលជំនួយ',
                    subtitle: 'ទំនាក់ទំនងសេវាបម្រើអតិថិជន',
                    onTap: _showHelpDialog,
                    showChevron: true,
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  const _ProfileTile(
                    icon: Icons.info_outline_rounded,
                    title: 'អំពី Multi Shop',
                    subtitle: 'កំណែ v2.5',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Sign Out Glass Button
            LiquidGlassContainer(
              borderRadius: 20,
              blurSigma: 18,
              tintColor: const Color(0xFFFEF2F2),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _handleLogout,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 15),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.logout_rounded,
                            color: AppColors.danger, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'ចាកចេញពីគណនី',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _ProfileStat({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      color: AppColors.border.withValues(alpha: 0.6),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool showChevron;

  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.showChevron = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
      trailing: showChevron
          ? const Icon(Icons.chevron_right_rounded,
              size: 20, color: AppColors.textMuted)
          : null,
    );
  }
}
