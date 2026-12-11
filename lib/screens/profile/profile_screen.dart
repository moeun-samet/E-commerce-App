import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/storage/storage_service.dart';
import '../../models/discount_card_model.dart';
import '../../services/delivery_alert_service.dart';
import '../../services/discount_card_service.dart';
import '../../state/animation_settings_controller.dart';
import '../../state/app_settings_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/cart_controller.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/server_status_pill.dart';
import '../auth/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final DiscountCardService _discountCardService = DiscountCardService();
  final PageController _cardPageController = PageController(
    viewportFraction: 0.90,
  );
  int _activeCardIndex = 0;
  String? _savedAddress;
  String? _savedPhone;
  List<DiscountCardModel> _discountCards = const [];
  bool _loadingCards = false;

  @override
  void initState() {
    super.initState();
    _loadSavedInfo();
    _loadDiscountCards();
  }

  @override
  void dispose() {
    _cardPageController.dispose();
    super.dispose();
  }

  Future<void> _loadDiscountCards() async {
    if (!AuthController.instance.isAuthenticated) return;
    if (mounted) setState(() => _loadingCards = true);
    try {
      final cards = await _discountCardService.getMyDiscountCards();
      if (!mounted) return;
      setState(() {
        _discountCards = cards;
        _loadingCards = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCards = false);
    }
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
    showWakeServerDialog(context);
  }

  void _showDeliverySoundSheet() {
    final settings = AppSettingsController.instance;
    const soundOptions = [
      ('chime', Icons.music_note_rounded),
      ('bell', Icons.notifications_active_rounded),
      ('ringtone', Icons.phone_android_rounded),
      ('alert', Icons.campaign_rounded),
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: LiquidGlassContainer(
          borderRadius: 28,
          blurSigma: 24,
          padding: const EdgeInsets.all(20),
          child: SafeArea(
            top: false,
            child: ListenableBuilder(
              listenable: settings,
              builder: (context, _) {
                final volumePct = (settings.deliverySoundVolume * 100).round();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppColors.textMuted.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          settings.tr(
                            'សំឡេងជូនដំណឹងដឹកជញ្ជូន',
                            'Delivery Alert Sound',
                          ),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            volumePct == 0
                                ? settings.tr('បិទសំឡេង', 'Muted')
                                : '$volumePct%',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          volumePct == 0
                              ? Icons.volume_off_rounded
                              : volumePct < 50
                                  ? Icons.volume_down_rounded
                                  : Icons.volume_up_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        Expanded(
                          child: Slider(
                            value: settings.deliverySoundVolume,
                            min: 0.0,
                            max: 1.0,
                            divisions: 10,
                            activeColor: AppColors.primary,
                            onChanged: (v) =>
                                settings.setDeliverySoundVolume(v),
                            onChangeEnd: (_) =>
                                DeliveryAlertService.playDeliveredAlert(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...soundOptions.map((opt) {
                      final type = opt.$1;
                      final icon = opt.$2;
                      final selected = settings.deliverySoundType == type;
                      return ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Icon(
                          icon,
                          color: selected
                              ? AppColors.primary
                              : AppColors.textSecondaryOf(context),
                        ),
                        title: Text(
                          settings.deliverySoundLabel(type),
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? AppColors.primary
                                : AppColors.textPrimaryOf(context),
                          ),
                        ),
                        trailing: selected
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.primary,
                              )
                            : null,
                        onTap: () async {
                          await settings.setDeliverySoundType(type);
                          await DeliveryAlertService.playDeliveredAlert(
                            soundTypeOverride: type,
                          );
                        },
                      );
                    }),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () =>
                          DeliveryAlertService.playDeliveredAlert(),
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: Text(
                        settings.tr('សាកស្តាប់សំឡេង', 'Test Sound'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _showLanguageSheet() {
    final settings = AppSettingsController.instance;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: LiquidGlassContainer(
          borderRadius: 28,
          blurSigma: 24,
          padding: const EdgeInsets.all(20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Text(
                  settings.tr('ជ្រើសរើសភាសា', 'Select Language'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  leading: const Text('🇰🇭', style: TextStyle(fontSize: 22)),
                  title: const Text('ភាសាខ្មែរ (Khmer)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: settings.isKhmer
                      ? const Icon(Icons.check_circle, color: AppColors.primary)
                      : null,
                  onTap: () {
                    settings.setLocaleCode('km');
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  leading: const Text('🇺🇸', style: TextStyle(fontSize: 22)),
                  title: const Text('English',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: settings.isEnglish
                      ? const Icon(Icons.check_circle, color: AppColors.primary)
                      : null,
                  onTap: () {
                    settings.setLocaleCode('en');
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAnimationSpeedSheet() {
    bool previewRight = false;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return ListenableBuilder(
            listenable: AnimationSettingsController.instance,
            builder: (context, _) {
              final ctrl = AnimationSettingsController.instance;
              final speed = ctrl.speedMultiplier;
              const presets = [
                ('យឺត', 0.6),
                ('ធម្មតា', 1.0),
                ('លឿន', 1.5),
                ('លឿនបំផុត', 2.0),
              ];

              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: LiquidGlassContainer(
                  borderRadius: 28,
                  blurSigma: 24,
                  padding: const EdgeInsets.all(20),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: AppColors.textMuted.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'ល្បឿនចលនាកម្មវិធី',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                ctrl.speedLabelKhmer,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'កែសម្រួលល្បឿនពេលបើក-បិទទំព័រ និងចលនាទូទាំងកម្មវិធី',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Live interactive speed preview
                        GestureDetector(
                          onTap: () =>
                              setSheetState(() => previewRight = !previewRight),
                          child: Container(
                            height: 52,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                            ),
                            child: AnimatedAlign(
                              alignment: previewRight
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              duration: const Duration(milliseconds: 420),
                              curve: Curves.easeOutBack,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.30),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.play_arrow_rounded,
                                        color: Colors.white, size: 16),
                                    SizedBox(width: 4),
                                    Text(
                                      'ចុចសាកល្បង',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Preset chips
                        Row(
                          children: presets.map((preset) {
                            final selected =
                                (speed - preset.$2).abs() < 0.08;
                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: GestureDetector(
                                  onTap: () {
                                    ctrl.setSpeedMultiplier(preset.$2);
                                    setSheetState(
                                        () => previewRight = !previewRight);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppColors.primary
                                          : Colors.white
                                              .withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: selected
                                            ? AppColors.primary
                                            : Colors.white,
                                      ),
                                    ),
                                    child: Text(
                                      preset.$1,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),

                        // Fine-grained slider
                        Row(
                          children: [
                            const Text('0.5x',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary)),
                            Expanded(
                              child: Slider(
                                value: speed,
                                min: AnimationSettingsController.minSpeed,
                                max: AnimationSettingsController.maxSpeed,
                                divisions: 20,
                                activeColor: AppColors.primary,
                                onChanged: (val) =>
                                    ctrl.setSpeedMultiplier(val),
                                onChangeEnd: (_) => setSheetState(
                                    () => previewRight = !previewRight),
                              ),
                            ),
                            const Text('2.5x',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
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
    return ListenableBuilder(
      listenable: AppSettingsController.instance,
      builder: (context, _) {
        final settings = AppSettingsController.instance;
        final tr = settings.tr;
        final user = AuthController.instance.currentUser;
        final displayPhone =
            (user?.phone != null && user!.phone!.trim().isNotEmpty)
                ? user.phone!
                : (_savedPhone ?? tr('មិនទាន់កំណត់', 'Not set'));

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: LiquidGlassAppBar(
            title: Text(tr('គណនីរបស់ខ្ញុំ', 'My Profile')),
            actions: [
              IconButton(
                tooltip: tr('កំណត់ការតភ្ជាប់', 'Server Settings'),
                icon: Icon(
                  Icons.tune_rounded,
                  color: AppColors.textSecondaryOf(context),
                  size: 22,
                ),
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
                          backgroundImage: (user?.avatarUrl ?? '').isNotEmpty
                              ? NetworkImage(user!.avatarUrl!)
                              : null,
                          onBackgroundImageError:
                              (user?.avatarUrl ?? '').isNotEmpty
                                  ? (_, __) {}
                                  : null,
                          child: (user?.avatarUrl ?? '').isEmpty
                              ? Text(
                                  (user?.displayName.trim().isNotEmpty ?? false)
                                      ? user!.displayName
                                          .trim()
                                          .substring(0, 1)
                                          .toUpperCase()
                                      : 'U',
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
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(context),
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.email ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondaryOf(context),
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
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified_rounded,
                                      size: 13, color: AppColors.primaryOf(context)),
                                  const SizedBox(width: 4),
                                  Text(
                                    tr('សមាជិក Multi Shop', 'Multi Shop Member'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryOf(context),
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
                            label: tr('កន្ត្រកទំនិញ', 'Cart'),
                            value: tr(
                              '${CartController.instance.totalItemCount} មុខ',
                              '${CartController.instance.totalItemCount} items',
                            ),
                          ),
                          _StatDivider(),
                          _ProfileStat(
                            label: tr('ទីតាំងដឹក', 'Address'),
                            value: _savedAddress != null
                                ? tr('បានកំណត់', 'Set')
                                : tr('មិនទាន់មាន', 'Not set'),
                          ),
                          _StatDivider(),
                          _ProfileStat(
                            label: tr('ស្ថានភាព', 'Status'),
                            value: tr('សកម្ម', 'Active'),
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
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 8),
              child: Text(
                tr(
                  'ព័ត៌មានផ្ទាល់ខ្លួន និងការដឹកជញ្ជូន',
                  'Personal & Delivery Info',
                ),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondaryOf(context),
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
                    title: tr('ឈ្មោះគណនី', 'Account Name'),
                    subtitle: user?.displayName ?? tr('អតិថិជន', 'Customer'),
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.phone_outlined,
                    title: tr('លេខទូរស័ព្ទ', 'Phone Number'),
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
                    title: tr('អាសយដ្ឋានដឹកជញ្ជូន', 'Delivery Address'),
                    subtitle: _savedAddress ??
                        tr(
                          'ចុចដើម្បីបន្ថែមអាសយដ្ឋាន',
                          'Tap to add delivery address',
                        ),
                    onTap: _showEditDeliveryDialog,
                    showChevron: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // My Account Discount Cards
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 6, bottom: 8),
                  child: Text(
                    AppSettingsController.instance.tr(
                      'កាតបញ្ចុះតម្លៃរបស់ខ្ញុំ (${_discountCards.length})',
                      'My Discount Cards (${_discountCards.length})',
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _loadingCards ? null : _loadDiscountCards,
                  icon: _loadingCards
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 17),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            _discountCards.isEmpty
                ? LiquidGlassContainer(
                    borderRadius: 22,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      AppSettingsController.instance.tr(
                        'មិនទាន់មានកាតបញ្ចុះតម្លៃទេ។ កុម្ម៉ង់ទំនិញដើម្បីទទួលបានកាតបញ្ចុះតម្លៃក្នុងគណនី!',
                        'No discount cards yet. Place an order to earn reward cards!',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 600;
                      if (isWide) {
                        return SizedBox(
                          height: 184,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _discountCards.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 14),
                            itemBuilder: (context, index) {
                              final card = _discountCards[index];
                              return _WalletDiscountCard(
                                card: card,
                                ownerName: user?.displayName ?? 'អតិថិជន',
                                onCopyCode: () {
                                  Clipboard.setData(
                                    ClipboardData(text: card.code),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'បានចម្លងលេខសម្ងាត់កាត "${card.code}"',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        );
                      }

                      return Column(
                        children: [
                          SizedBox(
                            height: 184,
                            child: PageView.builder(
                              controller: _cardPageController,
                              padEnds: false,
                              itemCount: _discountCards.length,
                              onPageChanged: (index) {
                                setState(() => _activeCardIndex = index);
                              },
                              itemBuilder: (context, index) {
                                final card = _discountCards[index];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: _WalletDiscountCard(
                                    card: card,
                                    ownerName: user?.displayName ?? 'អតិថិជន',
                                    onCopyCode: () {
                                      Clipboard.setData(
                                        ClipboardData(text: card.code),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'បានចម្លងលេខសម្ងាត់កាត "${card.code}"',
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                          if (_discountCards.length > 1) ...[
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children:
                                  List.generate(_discountCards.length, (i) {
                                final active = i ==
                                    (_activeCardIndex >= _discountCards.length
                                        ? 0
                                        : _activeCardIndex);
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  height: 7,
                                  width: active ? 22 : 7,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? const Color(0xFF1E3A5F)
                                        : Colors.grey.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
            const SizedBox(height: 18),

            // Section 2: Preferences & Support
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 8),
              child: Text(
                tr('ការកំណត់ និងជំនួយ', 'Preferences & Support'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ),
            LiquidGlassContainer(
              borderRadius: 22,
              blurSigma: 20,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ListenableBuilder(
                    listenable: AnimationSettingsController.instance,
                    builder: (context, _) {
                      return _ProfileTile(
                        icon: Icons.speed_rounded,
                        title: tr('ល្បឿនចលនាកម្មវិធី', 'Animation Speed'),
                        subtitle:
                            AnimationSettingsController.instance.speedLabelKhmer,
                        onTap: _showAnimationSpeedSheet,
                        showChevron: true,
                      );
                    },
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: settings.isDarkMode
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    title: tr('រូបរាងកម្មវិធី (Theme)', 'Appearance'),
                    subtitle: settings.isDarkMode
                        ? tr('ងងឹត (Dark Mode)', 'Dark Mode')
                        : tr('ភ្លឺ (Light Mode)', 'Light Mode'),
                    trailingWidget: Switch.adaptive(
                      value: settings.isDarkMode,
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppColors.primary,
                      inactiveThumbColor: settings.isDarkMode
                          ? const Color(0xFFCBD5E1)
                          : Colors.white,
                      inactiveTrackColor: settings.isDarkMode
                          ? const Color(0xFF334155)
                          : const Color(0xFFCBD5E1),
                      onChanged: (dark) => settings.setThemeMode(
                        dark ? ThemeMode.dark : ThemeMode.light,
                      ),
                    ),
                    onTap: () => settings.setThemeMode(
                      settings.isDarkMode ? ThemeMode.light : ThemeMode.dark,
                    ),
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.language_rounded,
                    title: tr('ភាសា (Language)', 'Language'),
                    subtitle: settings.isEnglish ? 'English' : 'ភាសាខ្មែរ',
                    onTap: _showLanguageSheet,
                    showChevron: true,
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.notifications_active_outlined,
                    title: tr('សំឡេងជូនដំណឹង', 'Delivery Sound'),
                    subtitle:
                        '${settings.deliverySoundLabel(settings.deliverySoundType)} • ${(settings.deliverySoundVolume * 100).round()}%',
                    onTap: _showDeliverySoundSheet,
                    showChevron: true,
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.help_outline_rounded,
                    title: tr('មជ្ឈមណ្ឌលជំនួយ', 'Help Center'),
                    subtitle: tr(
                      'ទំនាក់ទំនងសេវាបម្រើអតិថិជន',
                      'Contact customer support',
                    ),
                    onTap: _showHelpDialog,
                    showChevron: true,
                  ),
                  Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border.withValues(alpha: 0.5)),
                  _ProfileTile(
                    icon: Icons.info_outline_rounded,
                    title: tr('អំពី Multi Shop', 'About Multi Shop'),
                    subtitle: tr('កំណែ v2.5', 'Version v2.5'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Sign Out Tile (matches Settings card width, compact & clean)
            LiquidGlassContainer(
              borderRadius: 18,
              blurSigma: 20,
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _handleLogout,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          color: Theme.of(context).brightness ==
                                  Brightness.dark
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFDC2626),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          tr('ចាកចេញពីគណនី', 'Sign Out'),
                          style: TextStyle(
                            color: Theme.of(context).brightness ==
                                    Brightness.dark
                                ? const Color(0xFFFCA5A5)
                                : const Color(0xFFDC2626),
                            fontSize: 14,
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
      },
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
              color: valueColor ?? AppColors.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondaryOf(context),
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
  final Widget? trailingWidget;

  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.showChevron = false,
    this.trailingWidget,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final subColor = Theme.of(context).textTheme.bodySmall?.color ??
        AppColors.textSecondary;
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.primaryOf(context).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primaryOf(context), size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          color: subColor,
        ),
      ),
      trailing: trailingWidget ??
          (showChevron
              ? const Icon(Icons.chevron_right_rounded,
                  size: 20, color: AppColors.textMuted)
              : null),
    );
  }
}

class _WalletDiscountCard extends StatelessWidget {
  final DiscountCardModel card;
  final String ownerName;
  final VoidCallback onCopyCode;

  const _WalletDiscountCard({
    required this.card,
    required this.ownerName,
    required this.onCopyCode,
  });

  List<Color> _gradientColors() {
    if (card.isFreeShipping) {
      return const [
        Color(0xFFD97706),
        Color(0xFF92400E),
        Color(0xFF451A03),
      ];
    }
    if (card.discountType == 'FIXED') {
      return const [
        Color(0xFF059669),
        Color(0xFF065F46),
        Color(0xFF022C22),
      ];
    }
    return const [
      Color(0xFF0A84FF),
      Color(0xFF1E3A8A),
      Color(0xFF0F172A),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = _gradientColors();
    return Container(
      width: 296,
      height: 178,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.30),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              top: -36,
              right: -28,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              bottom: -44,
              left: -24,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 22,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFFDE68A),
                              Color(0xFFF59E0B),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'MULTI SHOP CARD',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          card.badgeText,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: onCopyCode,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                card.code,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.copy_rounded,
                                size: 14,
                                color: Colors.white70,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppSettingsController.instance.tr(
                            '$ownerName • ប្រើបានតែគណនីនេះ',
                            '$ownerName • Account only',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        card.minOrderAmount > 0
                            ? AppSettingsController.instance.tr(
                                'ចាប់ពី \$${card.minOrderAmount.toStringAsFixed(0)}',
                                'Min \$${card.minOrderAmount.toStringAsFixed(0)}',
                              )
                            : AppSettingsController.instance.tr(
                                'គ្មានកំណត់',
                                'No minimum',
                              ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
