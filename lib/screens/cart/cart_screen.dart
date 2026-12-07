import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/storage/storage_service.dart';
import '../../models/discount_card_model.dart';
import '../../services/delivery_alert_service.dart';
import '../../services/discount_card_service.dart';
import '../../services/order_service.dart';
import '../../state/app_settings_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/cart_controller.dart';
import '../../utils/khqr_generator.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/liquid_glass.dart';
import 'delivery_location_picker.dart';
import '../orders/delivery_tracking_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  static const _legacyDemoAddress =
      'ផ្ទះលេខ ១២A ផ្លូវ ២០០ សង្កាត់ទួលគោក, ភ្នំពេញ';
  static const _legacyDemoPhone = '+855 12 888 999';

  final OrderService _orderService = OrderService();
  final DiscountCardService _discountCardService = DiscountCardService();

  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  final _secretCardController = TextEditingController();

  Timer? _deliveryInfoSaveTimer;
  LatLng? _deliveryLocation;
  String _paymentMethod = 'QR Code (KHQR)';
  bool _isPlacingOrder = false;
  bool _deliveryInfoSaveFailureReported = false;
  List<DiscountCardModel> _myDiscountCards = const [];
  bool _isLoadingDiscountCards = false;

  @override
  void initState() {
    super.initState();
    _loadSavedDeliveryInfo();
    _loadMyDiscountCards();
  }

  @override
  void dispose() {
    final hasPendingDeliveryInfoSave = _deliveryInfoSaveTimer != null;
    _deliveryInfoSaveTimer?.cancel();
    _deliveryInfoSaveTimer = null;
    if (hasPendingDeliveryInfoSave) {
      unawaited(_saveDeliveryInfo());
    }
    _addressController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    _secretCardController.dispose();
    super.dispose();
  }

  Future<void> _loadMyDiscountCards() async {
    if (!AuthController.instance.isAuthenticated) {
      if (mounted) {
        setState(() {
          _myDiscountCards = const [];
          _isLoadingDiscountCards = false;
        });
      }
      return;
    }
    if (mounted) {
      setState(() => _isLoadingDiscountCards = true);
    }
    try {
      final cards = await _discountCardService.getMyDiscountCards();
      if (!mounted) return;
      setState(() {
        _myDiscountCards = cards;
        _isLoadingDiscountCards = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingDiscountCards = false);
    }
  }

  Future<void> _loadSavedDeliveryInfo() async {
    final storage = await StorageService.getInstance();
    final savedAddr = storage.getDeliveryAddress();
    final savedPhone = storage.getContactPhone();
    final savedNote = storage.getDeliveryNote();
    final latitude = storage.getDeliveryLatitude();
    final longitude = storage.getDeliveryLongitude();

    if (savedAddr == _legacyDemoAddress) {
      await storage.saveDeliveryAddress('');
    } else if (_addressController.text.isEmpty &&
        savedAddr != null &&
        savedAddr.isNotEmpty) {
      _addressController.text = savedAddr;
    }

    if (savedPhone == _legacyDemoPhone) {
      await storage.saveContactPhone('');
    } else if (_phoneController.text.isEmpty &&
        savedPhone != null &&
        savedPhone.isNotEmpty) {
      _phoneController.text = savedPhone;
    }

    if (_noteController.text.isEmpty &&
        savedNote != null &&
        savedNote.isNotEmpty) {
      _noteController.text = savedNote;
    }

    if (latitude != null &&
        longitude != null &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180) {
      _deliveryLocation = LatLng(latitude, longitude);
    }
    if (mounted) setState(() {});
  }

  Future<void> _openDeliveryLocationPicker() async {
    final location = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DeliveryLocationPicker(initialLocation: _deliveryLocation),
      ),
    );
    if (!mounted || location == null) return;

    setState(() => _deliveryLocation = location);
    unawaited(_saveDeliveryInfo());
  }

  Future<void> _clearDeliveryLocation() async {
    setState(() => _deliveryLocation = null);
    unawaited(_saveDeliveryInfo());
  }

  void _scheduleDeliveryInfoSave() {
    _deliveryInfoSaveTimer?.cancel();
    _deliveryInfoSaveTimer = Timer(const Duration(milliseconds: 300), () {
      _deliveryInfoSaveTimer = null;
      unawaited(_saveDeliveryInfo());
    });
  }

  Future<void> _saveDeliveryInfo() async {
    final address = _addressController.text.trim();
    final phone = _phoneController.text.trim();
    final note = _noteController.text.trim();
    final storage = await StorageService.getInstance();
    final results = await Future.wait([
      storage.saveDeliveryAddress(address),
      storage.saveContactPhone(phone),
      storage.saveDeliveryNote(note),
      storage.saveDeliveryLocation(
        latitude: _deliveryLocation?.latitude,
        longitude: _deliveryLocation?.longitude,
      ),
    ]);

    if (results.every((saved) => saved)) {
      _deliveryInfoSaveFailureReported = false;
      return;
    }
    if (_deliveryInfoSaveFailureReported) return;

    _deliveryInfoSaveFailureReported = true;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('មិនអាចរក្សាទុកព័ត៌មានដឹកជញ្ជូនបានទេ'),
          backgroundColor: AppColors.danger,
        ),
      );
    } else {
      debugPrint('Failed to save delivery information.');
    }
  }

  Future<void> _handlePlaceOrder() async {
    final cart = CartController.instance;
    if (cart.isEmpty) return;

    final address = _addressController.text.trim();
    final phone = _phoneController.text.trim();

    if (address.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('សូមបញ្ចូលអាសយដ្ឋានដឹកជញ្ជូន និងលេខទូរស័ព្ទ'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    unawaited(_saveDeliveryInfo());

    if (_paymentMethod == 'QR Code (KHQR)') {
      final paid = await _showQrPaymentModal(cart.grandTotal);
      if (!paid || !mounted) return;
    }

    setState(() => _isPlacingOrder = true);

    try {
      final orderId = await _orderService.placeOrder(
        address: address,
        phone: phone,
        note: _noteController.text.trim(),
        deliveryLatitude: _deliveryLocation?.latitude,
        deliveryLongitude: _deliveryLocation?.longitude,
        paymentMethod: _paymentMethod,
        promoCode: cart.promoCode,
        items: cart.toOrderPayload(),
      );

      if (!mounted) return;
      setState(() => _isPlacingOrder = false);

      if (orderId != null) {
        cart.clearCart();
        unawaited(
          DeliveryAlertService.syncBackgroundMonitor(hasActiveOrders: true),
        );
        unawaited(_loadMyDiscountCards());
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DeliveryTrackingScreen(orderId: orderId),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ការកុម្ម៉ង់មានបញ្ហា សូមសាកល្បងម្តងទៀត'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPlacingOrder = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('Error: ${e.toString().replaceAll("ApiException: ", "")}'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<bool> _showQrPaymentModal(double amount) async {
    final millis = DateTime.now().millisecondsSinceEpoch.toString();
    final refId = 'OMNI${millis.substring(millis.length - 6)}';
    final qrPayload = KhqrGenerator.buildPayload(
      amount: amount,
      referenceId: refId,
    );

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: LiquidGlassContainer(
          borderRadius: 28,
          blurSigma: 24,
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // KHQR Header Banner
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'KHQR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                      Text(
                        'Multi Shop',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'ស្កេន QR Code ដើម្បីទូទាត់ប្រាក់',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '\$${amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 14),

                // Scannable QR Code Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.borderLight, width: 1.2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x140F172A),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: QrImageView(
                    data: qrPayload,
                    version: QrVersions.auto,
                    size: 205,
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                  ),
                ),
                const SizedBox(height: 12),

                // Reference Pill
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: refId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('បានចម្លងលេខយោង $refId'),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ref: $refId',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.copy_rounded,
                            size: 13, color: AppColors.primary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(Icons.check_circle_outline, size: 20),
                    label: const Text(
                      'ខ្ញុំបានស្កេនបង់ប្រាក់រួចរាល់',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(
                    'បោះបង់',
                    style: TextStyle(
                      color: AppColors.textPrimaryOf(ctx),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return result ?? false;
  }

  void _applySecretCardCode() {
    final entered = _secretCardController.text.trim().toUpperCase();
    if (entered.isEmpty) return;

    DiscountCardModel? matched;
    for (final card in _myDiscountCards) {
      if (card.code.trim().toUpperCase() == entered) {
        matched = card;
        break;
      }
    }

    if (matched == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'លេខសម្ងាត់កាតមិនត្រឹមត្រូវ ឬមិនមែនជារបស់គណនីនេះទេ',
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final applied = CartController.instance.applyDiscountCard(matched);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          applied
              ? 'បានប្រើកាត "${matched.title}" ដោយជោគជ័យ!'
              : 'ការកុម្ម៉ង់ត្រូវមានយ៉ាងតិច \$${matched.minOrderAmount.toStringAsFixed(2)} ដើម្បីប្រើកាតនេះ',
        ),
        backgroundColor: applied ? AppColors.success : AppColors.danger,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettingsController.instance,
      builder: (context, _) {
        final tr = AppSettingsController.instance.tr;
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: LiquidGlassAppBar(
            title: Text(tr('កន្ត្រកទំនិញ', 'Shopping Cart')),
            actions: [
              ListenableBuilder(
                listenable: CartController.instance,
                builder: (context, _) {
                  if (CartController.instance.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return TextButton(
                    onPressed: () {
                      CartController.instance.clearCart();
                    },
                    child: Text(
                      tr('សម្អាត', 'Clear'),
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 13,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          body: ListenableBuilder(
            listenable: CartController.instance,
            builder: (context, _) {
              final cart = CartController.instance;

              if (cart.isEmpty) {
                return EmptyState(
                  icon: Icons.shopping_cart_outlined,
                  title: tr('កន្ត្រកទំនិញរបស់អ្នកនៅទទេ', 'Your cart is empty'),
                  message: tr(
                    'មិនទាន់មានទំនិញក្នុងកន្ត្រកនៅឡើយទេ។ សូមជ្រើសរើសមុខម្ហូប និងទំនិញដែលអ្នកពេញចិត្ត!',
                    'No items in your cart yet. Browse and add your favorite items!',
                  ),
                );
              }

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cart Items Card
                LiquidGlassEntrance(
                  index: 0,
                  child: LiquidGlassContainer(
                    borderRadius: 24,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'មុខទំនិញដែលបានជ្រើសរើស',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.white
                                      : AppColors.textPrimary),
                            ),
                            Text(
                              '${cart.totalItemCount} មុខ',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xFFCBD5E1)
                                      : AppColors.textSecondary,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: cart.items.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 16),
                          itemBuilder: (context, idx) {
                            final entry = cart.items.entries.elementAt(idx);
                            final product = entry.key;
                            final qty = entry.value;

                            return Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    product.imageUrl,
                                    width: 54,
                                    height: 54,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 54,
                                      height: 54,
                                      color: const Color(0xFFF1F5F9),
                                      child: const Icon(Icons.fastfood,
                                          color: AppColors.textMuted, size: 24),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        product.name,
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color:
                                                Theme.of(context).brightness ==
                                                        Brightness.dark
                                                    ? Colors.white
                                                    : AppColors.textPrimary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        product.formattedPrice,
                                        style: const TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.12))
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          Icons.remove,
                                          size: 16,
                                          color: Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                        ),
                                        onPressed: () =>
                                            cart.removeItem(product),
                                        constraints: const BoxConstraints(
                                            minWidth: 32, minHeight: 32),
                                        padding: EdgeInsets.zero,
                                      ),
                                      Text(
                                        '$qty',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color:
                                                Theme.of(context).brightness ==
                                                        Brightness.dark
                                                    ? Colors.white
                                                    : AppColors.textPrimary),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          Icons.add,
                                          size: 16,
                                          color: Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                        ),
                                        onPressed: () => cart.addItem(product),
                                        constraints: const BoxConstraints(
                                            minWidth: 32, minHeight: 32),
                                        padding: EdgeInsets.zero,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Delivery Info Card
                LiquidGlassEntrance(
                  index: 1,
                  child: LiquidGlassContainer(
                    borderRadius: 24,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined,
                                color: AppColors.primary, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'ព័ត៌មានដឹកជញ្ជូន (Delivery Details)',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.white
                                      : AppColors.textPrimary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        CustomTextField(
                          controller: _addressController,
                          label: 'អាសយដ្ឋានដឹកជូន (Delivery Address)',
                          hint: 'បញ្ចូលអាសយដ្ឋានដឹកជញ្ជូន',
                          prefixIcon: Icons.home_outlined,
                          onChanged: (_) => _scheduleDeliveryInfoSave(),
                        ),
                        const SizedBox(height: 10),
                        CustomTextField(
                          controller: _phoneController,
                          label: 'លេខទូរស័ព្ទទំនាក់ទំនង (Contact Phone)',
                          hint: 'បញ្ចូលលេខទូរស័ព្ទ',
                          prefixIcon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          onChanged: (_) => _scheduleDeliveryInfoSave(),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness ==
                                    Brightness.dark
                                ? const Color(0xFF141820)
                                : const Color(0xFFFFFBF2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? AppColors.primary.withValues(alpha: 0.35)
                                  : AppColors.accent,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.location_on_outlined,
                                      color: AppColors.primary, size: 19),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'ទីតាំងទទួលទំនិញលើផែនទី',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _deliveryLocation == null
                                    ? 'ដាក់ម្ជុលលើផែនទី ឬប្រើទីតាំងបច្ចុប្បន្ន ដើម្បីឱ្យអ្នកដឹករកទីតាំងបានងាយ។'
                                    : 'បានកំណត់ ${_deliveryLocation!.latitude.toStringAsFixed(5)}, ${_deliveryLocation!.longitude.toStringAsFixed(5)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xFFCBD5E1)
                                      : AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _openDeliveryLocationPicker,
                                    icon: const Icon(Icons.map_outlined,
                                        size: 18),
                                    label: Text(
                                      _deliveryLocation == null
                                          ? 'ជ្រើសទីតាំងលើផែនទី'
                                          : 'កែទីតាំង',
                                    ),
                                  ),
                                  if (_deliveryLocation != null)
                                    TextButton.icon(
                                      onPressed: _clearDeliveryLocation,
                                      icon: const Icon(Icons.close, size: 18),
                                      label: const Text('លុបទីតាំង'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        CustomTextField(
                          controller: _noteController,
                          label: 'ចំណាំសម្រាប់អ្នកដឹក (Delivery Note)',
                          hint: 'ចំណាំបន្ថែម (មិនចាំបាច់)',
                          prefixIcon: Icons.note_alt_outlined,
                          onChanged: (_) => _scheduleDeliveryInfoSave(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Account Discount Cards Selector
                LiquidGlassEntrance(
                  index: 2,
                  child: LiquidGlassContainer(
                    borderRadius: 24,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.card_giftcard_rounded,
                              size: 18,
                              color: Color(0xFF0A84FF),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppSettingsController.instance.tr(
                                  'កាតបញ្ចុះតម្លៃក្នុងគណនី (${_myDiscountCards.length})',
                                  'My Account Discount Cards (${_myDiscountCards.length})',
                                ),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimaryOf(context),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: _isLoadingDiscountCards
                                  ? null
                                  : _loadMyDiscountCards,
                              icon: _isLoadingDiscountCards
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 18),
                              tooltip: AppSettingsController.instance.tr(
                                'ផ្ទុកឡើងវិញ',
                                'Refresh cards',
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (!AuthController.instance.isAuthenticated)
                          Text(
                            AppSettingsController.instance.tr(
                              'សូមចូលគណនីដើម្បីមើល និងប្រើកាតបញ្ចុះតម្លៃផ្ទាល់ខ្លួនរបស់អ្នក។',
                              'Sign in to view and use your personal discount cards.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          )
                        else if (_isLoadingDiscountCards &&
                            _myDiscountCards.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _secretCardController,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: InputDecoration(
                                    hintText: AppSettingsController.instance.tr(
                                      'បញ្ចូលលេខសម្ងាត់កាតគណនីអ្នក',
                                      'Enter your account card code',
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: _applySecretCardCode,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                ),
                                child: Text(
                                  AppSettingsController.instance.tr(
                                    'អនុវត្ត',
                                    'Apply',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_myDiscountCards.isEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              AppSettingsController.instance.tr(
                                'អ្នកមិនទាន់មានកាតបញ្ចុះតម្លៃទេ (ដឹកជញ្ជូនគិតថ្លៃពេញ \$1.50)។ ធ្វើការកុម្ម៉ង់ដើម្បីទទួលបានកាតក្នុងគណនី!',
                                'No discount cards yet (standard \$1.50 delivery). Place an order to earn your personal card!',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ],
                        if (cart.promoCode != null) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(Icons.check_circle,
                                  color: AppColors.success, size: 14),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'បានជ្រើសរើសកាត "${cart.selectedDiscountCard?.title ?? cart.promoCode}"',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.success,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              GestureDetector(
                                onTap: cart.removePromo,
                                child: const Text('ដកចេញ',
                                    style: TextStyle(
                                        fontSize: 11, color: AppColors.danger)),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Payment Method Card
                LiquidGlassEntrance(
                  index: 3,
                  child: LiquidGlassContainer(
                    borderRadius: 24,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(
                            'វិធីសាស្ត្រទូទាត់ប្រាក់ (Payment)',
                            'Payment Method',
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _PaymentOptionTile(
                          icon: Icons.qr_code_2_rounded,
                          title: tr(
                            'ទូទាត់តាម QR Code (KHQR)',
                            'Pay with QR Code (KHQR)',
                          ),
                          subtitle: tr(
                            'ស្កេនបង់ប្រាក់ភ្លាមៗមុនពេលដឹកជញ្ជូន',
                            'Scan to pay instantly before delivery',
                          ),
                          selected: _paymentMethod == 'QR Code (KHQR)',
                          onTap: () => setState(
                              () => _paymentMethod = 'QR Code (KHQR)'),
                        ),
                        const SizedBox(height: 8),
                        _PaymentOptionTile(
                          icon: Icons.payments_outlined,
                          title: tr(
                            'បង់ប្រាក់ពេលទទួលទំនិញ (Cash)',
                            'Cash on Delivery',
                          ),
                          subtitle: tr(
                            'ទូទាត់ជាសាច់ប្រាក់ផ្ទាល់ជាមួយអ្នកដឹក',
                            'Pay with cash directly to the driver',
                          ),
                          selected: _paymentMethod == 'Cash on Delivery',
                          onTap: () => setState(
                              () => _paymentMethod = 'Cash on Delivery'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Order Price Breakdown Card
                LiquidGlassEntrance(
                  index: 4,
                  child: LiquidGlassContainer(
                    borderRadius: 24,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              tr('តម្លៃសរុបទំនិញ (Subtotal):', 'Subtotal:'),
                              style: TextStyle(
                                color: AppColors.textSecondaryOf(context),
                                fontSize: 13,
                              ),
                            ),
                            Text('\$${cart.subtotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              tr('ថ្លៃសេវាដឹកជញ្ជូន (Delivery Fee):', 'Delivery Fee:'),
                              style: TextStyle(
                                color: AppColors.textSecondaryOf(context),
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              cart.deliveryFee == 0
                                  ? tr('ឥតគិតថ្លៃ (FREE)', 'FREE')
                                  : '\$${cart.deliveryFee.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: cart.deliveryFee == 0
                                    ? AppColors.success
                                    : AppColors.textPrimaryOf(context),
                              ),
                            ),
                          ],
                        ),
                        if (cart.discount > 0) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                tr('បញ្ចុះតម្លៃ Promo:', 'Discount:'),
                                style: const TextStyle(
                                  color: AppColors.success,
                                  fontSize: 13,
                                ),
                              ),
                              Text('-\$${cart.discount.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppColors.success)),
                            ],
                          ),
                        ],
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              tr('ទឹកប្រាក់សរុប (Total Amount):', 'Total Amount:'),
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimaryOf(context)),
                            ),
                            Text(
                              '\$${cart.grandTotal.toStringAsFixed(2)}',
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primaryOf(context)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Checkout Button
                CustomButton(
                  text: _paymentMethod == 'QR Code (KHQR)'
                      ? '${tr('បង់ប្រាក់តាម QR', 'Pay with QR')} • \$${cart.grandTotal.toStringAsFixed(2)}'
                      : '${tr('បញ្ជាក់ការកុម្ម៉ង់', 'Place Order')} • \$${cart.grandTotal.toStringAsFixed(2)}',
                  icon: _paymentMethod == 'QR Code (KHQR)'
                      ? Icons.qr_code_scanner_rounded
                      : Icons.delivery_dining,
                  onPressed: _handlePlaceOrder,
                  isLoading: _isPlacingOrder,
                  height: 52,
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
      },
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final primary = AppColors.primaryOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: isDark ? 0.16 : 0.08)
              : (isDark ? const Color(0xFF141418) : Colors.white)
                  .withValues(alpha: isDark ? 0.72 : 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? primary
                : Colors.white.withValues(alpha: isDark ? 0.14 : 0.9),
            width: selected ? 1.4 : 1.1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected
                    ? primary
                    : primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: selected ? Colors.white : primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? primary : AppColors.textMutedOf(context),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
