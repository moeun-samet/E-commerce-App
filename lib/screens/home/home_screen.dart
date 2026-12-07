import 'dart:async';
import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../core/constants/app_colors.dart';
import '../../models/branch_model.dart';
import '../../models/category_model.dart';
import '../../models/product_model.dart';
import '../../services/delivery_alert_service.dart';
import '../../services/order_service.dart';
import '../../services/product_service.dart';
import '../../state/app_settings_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/cart_controller.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../cart/cart_screen.dart';
import '../orders/orders_screen.dart';
import '../profile/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final OrderService _orderService = OrderService();
  final Map<int, String> _knownOrderStatuses = {};
  Timer? _deliveredMonitorTimer;
  Timer? _wsReconnectTimer;
  WebSocketChannel? _userEventsChannel;
  StreamSubscription? _userEventsSub;
  bool _hasSeededOrderStatuses = false;

  int _currentNavIndex = 0;
  double? _dragPillIndex;
  bool _isDraggingNav = false;
  bool _isPressingNav = false;
  double _dragStretch = 0.0;

  @override
  void initState() {
    super.initState();
    _checkDeliveredOrders();
    _connectUserOrderEvents();
    _deliveredMonitorTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _checkDeliveredOrders(),
    );
  }

  Future<void> _connectUserOrderEvents() async {
    if (!AuthController.instance.isAuthenticated || !mounted) return;
    _wsReconnectTimer?.cancel();
    await _userEventsSub?.cancel();
    await _userEventsChannel?.sink.close();
    try {
      final channel = await _orderService.connectToUserOrderEvents();
      if (!mounted) {
        await channel.sink.close();
        return;
      }
      _userEventsChannel = channel;
      _userEventsSub = channel.stream.listen(
        (message) {
          if (message is! String) return;
          try {
            final decoded = jsonDecode(message);
            if (decoded is Map &&
                decoded['type']?.toString().startsWith('order.') == true) {
              unawaited(_checkDeliveredOrders());
            }
          } catch (_) {}
        },
        onError: (_) => _scheduleWsReconnect(),
        onDone: _scheduleWsReconnect,
      );
    } catch (_) {
      _scheduleWsReconnect();
    }
  }

  void _scheduleWsReconnect() {
    if (!mounted) return;
    _wsReconnectTimer?.cancel();
    _wsReconnectTimer = Timer(const Duration(seconds: 4), _connectUserOrderEvents);
  }

  @override
  void dispose() {
    _deliveredMonitorTimer?.cancel();
    _wsReconnectTimer?.cancel();
    _userEventsSub?.cancel();
    _userEventsChannel?.sink.close();
    super.dispose();
  }

  Future<void> _checkDeliveredOrders() async {
    if (!AuthController.instance.isAuthenticated) return;
    try {
      final orders = await _orderService.fetchMyOrdersOrThrow();
      if (!mounted) return;
      final hasActiveOrder = orders.any((o) {
        final s = o.status.toUpperCase();
        return s == 'PENDING' ||
            s == 'CONFIRMED' ||
            s == 'PREPARING' ||
            s == 'OUT_FOR_DELIVERY';
      });
      unawaited(
        DeliveryAlertService.syncBackgroundMonitor(
          hasActiveOrders: hasActiveOrder,
        ),
      );
      if (!_hasSeededOrderStatuses) {
        for (final order in orders) {
          final status = order.status.toUpperCase();
          _knownOrderStatuses[order.id] = status;
          if (status == 'DELIVERED') {
            DeliveryAlertService.markNotifiedIfNew(order.id);
          }
        }
        _hasSeededOrderStatuses = true;
        return;
      }

      for (final order in orders) {
        final nextStatus = order.status.toUpperCase();
        final prevStatus = _knownOrderStatuses[order.id];
        _knownOrderStatuses[order.id] = nextStatus;

        if (nextStatus == 'DELIVERED' &&
            prevStatus != 'DELIVERED' &&
            DeliveryAlertService.markNotifiedIfNew(order.id)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppSettingsController.instance.tr(
                  'ការដឹកជញ្ជូន ${order.orderNumber} បានដល់គោលដៅហើយ!',
                  'Order ${order.orderNumber} has been delivered!',
                ),
              ),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (_) {}
  }

  static const List<Widget> _tabs = [
    _HomeFeedView(),
    OrdersScreen(),
    CartScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: LiquidGlassBackdrop(
        child: Stack(
          fit: StackFit.expand,
          children: List.generate(_tabs.length, (index) {
            final active = _currentNavIndex == index;
            final offset = active
                ? Offset.zero
                : Offset(index < _currentNavIndex ? -0.04 : 0.04, 0);
            return IgnorePointer(
              ignoring: !active,
              child: AnimatedSlide(
                offset: offset,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: active ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _tabs[index],
                ),
              ),
            );
          }),
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: Listenable.merge([
          CartController.instance,
          AppSettingsController.instance,
        ]),
        builder: (context, _) {
          final cartCount = CartController.instance.totalItemCount;
          final tr = AppSettingsController.instance.tr;
          final items = [
            (Icons.home_outlined, Icons.home_rounded, tr('ទំព័រដើម', 'Home')),
            (
              Icons.receipt_long_outlined,
              Icons.receipt_long_rounded,
              tr('ការកុម្ម៉ង់', 'Orders')
            ),
            (
              Icons.shopping_bag_outlined,
              Icons.shopping_bag_rounded,
              tr('កន្ត្រក', 'Cart')
            ),
            (
              Icons.person_outline_rounded,
              Icons.person_rounded,
              tr('គណនី', 'Profile')
            ),
          ];

          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Center(
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: LayoutBuilder(
                    builder: (context, outerConstraints) {
                  const barHeight = 74.0;
                  final innerWidth = outerConstraints.maxWidth - 12;
                  final slotWidth = innerWidth / items.length;
                  const activeBlue = Color(0xFF0A84FF);
                  final activePos =
                      _dragPillIndex ?? _currentNavIndex.toDouble();
                  final pillRect = Rect.fromLTWH(
                    6 + (activePos * slotWidth) + 2,
                    5,
                    slotWidth - 4,
                    barHeight - 10,
                  );

                  void updateDrag(double dx, [double deltaX = 0.0]) {
                    final nextPos = ((dx / slotWidth) - 0.5)
                        .clamp(0.0, items.length - 1.0);
                    final nearestTab = nextPos.round();
                    setState(() {
                      _isDraggingNav = true;
                      _dragPillIndex = nextPos;
                      _currentNavIndex = nearestTab;
                      _dragStretch = (deltaX / 14.0).clamp(-1.0, 1.0);
                    });
                  }

                  void endDrag() {
                    final snapped = (_dragPillIndex ?? _currentNavIndex.toDouble())
                        .round()
                        .clamp(0, items.length - 1);
                    setState(() {
                      _isDraggingNav = false;
                      _dragPillIndex = null;
                      _dragStretch = 0.0;
                      _currentNavIndex = snapped;
                    });
                  }

                  return SizedBox(
                    height: barHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        LiquidGlassShaderBar(
                          height: barHeight,
                          borderRadius: 36,
                          pillRect: pillRect,
                          isDragging: _isDraggingNav || _isPressingNav,
                          child: const SizedBox.expand(),
                        ),
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 5,
                            ),
                            child: Listener(
                              onPointerDown: (_) =>
                                  setState(() => _isPressingNav = true),
                              onPointerUp: (_) =>
                                  setState(() => _isPressingNav = false),
                              onPointerCancel: (_) =>
                                  setState(() => _isPressingNav = false),
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onHorizontalDragStart: (d) =>
                                    updateDrag(d.localPosition.dx),
                                onHorizontalDragUpdate: (d) =>
                                    updateDrag(d.localPosition.dx, d.delta.dx),
                                onHorizontalDragEnd: (_) => endDrag(),
                                onHorizontalDragCancel: endDrag,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    AnimatedPositioned(
                                      duration: _isDraggingNav
                                          ? Duration.zero
                                          : const Duration(milliseconds: 280),
                                      curve: Curves.easeOutCubic,
                                      left: (activePos * slotWidth) + 2,
                                      top: 0,
                                      bottom: 0,
                                      width: slotWidth - 4,
                                      child: AnimatedScale(
                                        scale: (_isDraggingNav || _isPressingNav)
                                            ? 1.24
                                            : 1.0,
                                        duration:
                                            const Duration(milliseconds: 190),
                                        curve: Curves.easeOutBack,
                                child: Transform.scale(
                                  scaleX: 1.0 + (_dragStretch.abs() * 0.14),
                                  scaleY: 1.0 - (_dragStretch.abs() * 0.06),
                                  child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(28),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? Colors.black.withValues(
                                                alpha: (_isDraggingNav ||
                                                        _isPressingNav)
                                                    ? 0.65
                                                    : 0.42)
                                            : const Color(0xFF0F172A).withValues(
                                                alpha: (_isDraggingNav ||
                                                        _isPressingNav)
                                                    ? 0.28
                                                    : 0.16),
                                        blurRadius:
                                            (_isDraggingNav || _isPressingNav)
                                                ? 24
                                                : 14,
                                        spreadRadius:
                                            (_isDraggingNav || _isPressingNav)
                                                ? 2.0
                                                : 0.5,
                                        offset: Offset(
                                            0,
                                            (_isDraggingNav || _isPressingNav)
                                                ? 9
                                                : 5),
                                      ),
                                      BoxShadow(
                                        color: const Color(0xFF0A84FF)
                                            .withValues(
                                          alpha: (_isDraggingNav ||
                                                  _isPressingNav)
                                              ? 0.18
                                              : 0.08,
                                        ),
                                        blurRadius: 12,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: CustomPaint(
                                    painter: _WaterDropletPainter(
                                      isDark: Theme.of(context).brightness ==
                                          Brightness.dark,
                                      isActive:
                                          _isDraggingNav || _isPressingNav,
                                    ),
                                  ),
                                ),
                                ),
                              ),
                            ),
                            Row(
                              children: List.generate(items.length, (index) {
                                final selected = _currentNavIndex == index;
                                final item = items[index];
                                final isDark = Theme.of(context).brightness ==
                                    Brightness.dark;
                                final inactiveColor = isDark
                                    ? const Color(0xFFE4E4E7)
                                    : const Color(0xFF1E293B);

                                return Expanded(
                                  child: Material(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(28),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(28),
                                      splashColor: Colors.transparent,
                                      highlightColor: Colors.transparent,
                                      hoverColor: Colors.transparent,
                                      onTap: () => setState(() {
                                        _isDraggingNav = false;
                                        _isPressingNav = false;
                                        _dragPillIndex = null;
                                        _currentNavIndex = index;
                                      }),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Badge(
                                            isLabelVisible:
                                                index == 2 && cartCount > 0,
                                            label: Text('$cartCount'),
                                            child: Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: selected
                                                    ? activeBlue
                                                    : Colors.transparent,
                                                boxShadow: selected
                                                    ? [
                                                        BoxShadow(
                                                          color: activeBlue
                                                              .withValues(
                                                                  alpha: 0.32),
                                                          blurRadius: 10,
                                                          offset: const Offset(
                                                              0, 3),
                                                        ),
                                                      ]
                                                    : null,
                                              ),
                                              child: Icon(
                                                selected ? item.$2 : item.$1,
                                                size: 20,
                                                color: selected
                                                    ? Colors.white
                                                    : inactiveColor,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.$3,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              height: 1.1,
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w600,
                                              color: selected
                                                  ? activeBlue
                                                  : inactiveColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                        ),
                      ],
                    ),
                  );
                },
              ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HomeFeedView extends StatefulWidget {
  const _HomeFeedView();

  @override
  State<_HomeFeedView> createState() => _HomeFeedViewState();
}

class _HomeFeedViewState extends State<_HomeFeedView> {
  final ProductService _productService = ProductService();

  List<Category> _categories = [];
  List<Branch> _branches = [];
  List<Product> _allProducts = [];
  List<Product> _products = [];
  Branch? _selectedBranch;
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isFiltering = false;
  String? _loadError;
  int _requestVersion = 0;
  Timer? _searchDebounce;

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<Product> _applyLocalFilters(List<Product> source) {
    final query = _searchQuery.trim().toLowerCase();
    return source.where((p) {
      final matchesCategory =
          _selectedCategory == 'All' || p.category == _selectedCategory;
      if (!matchesCategory) return false;
      if (query.isEmpty) return true;
      final nameMatch = p.name.toLowerCase().contains(query);
      final descMatch = p.description.toLowerCase().contains(query);
      return nameMatch || descMatch;
    }).toList();
  }

  void _applyBootstrapData(CatalogBootstrapData data) {
    _categories = [
      Category(name: 'All', nameKhmer: 'ទាំងអស់', iconName: 'Layers'),
      ...data.categories.where((category) => category.name != 'All'),
    ];
    _branches = data.branches;
    if (_branches.isNotEmpty && _selectedBranch == null) {
      _selectedBranch = _branches.first;
    }
    _allProducts = data.products;
    _products = _applyLocalFilters(_allProducts);
  }

  Future<void> _loadData() async {
    _searchDebounce?.cancel();
    final requestVersion = ++_requestVersion;

    // 1. Instant stale-while-revalidate render from local cache (0ms)
    try {
      final cached = await _productService.getCachedBootstrap();
      if (cached != null && mounted && requestVersion == _requestVersion) {
        setState(() {
          _applyBootstrapData(cached);
          _isLoading = false;
          _isFiltering = false;
          _loadError = null;
        });
      }
    } catch (_) {}

    if (_allProducts.isEmpty && mounted) {
      setState(() {
        _isLoading = true;
        _isFiltering = false;
        _loadError = null;
      });
    }

    try {
      final fresh = await _productService.fetchCatalogBootstrap();
      if (!mounted || requestVersion != _requestVersion) return;

      setState(() {
        _applyBootstrapData(fresh);
        _isLoading = false;
        _isFiltering = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        if (_allProducts.isEmpty) {
          _loadError = error.toString();
        }
        _isLoading = false;
        _isFiltering = false;
      });
    }
  }

  Future<void> _filterProducts() async {
    if (_allProducts.isNotEmpty) {
      setState(() {
        _products = _applyLocalFilters(_allProducts);
        _isLoading = false;
        _isFiltering = false;
        _loadError = null;
      });
      return;
    }
    final requestVersion = ++_requestVersion;
    setState(() {
      _isFiltering = true;
      if (_products.isEmpty) _isLoading = true;
      _loadError = null;
    });
    try {
      final products = await _productService.getProducts(
        category: _selectedCategory,
        search: _searchQuery,
      );
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _products = products;
        _isLoading = false;
        _isFiltering = false;
      });
    } catch (error) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _loadError = error.toString();
        _isLoading = false;
        _isFiltering = false;
      });
    }
  }

  void _scheduleProductFilter() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      _filterProducts,
    );
  }

  void _showBranchPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: LiquidGlassContainer(
          borderRadius: 28,
          blurSigma: 24,
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20.0, vertical: 6.0),
                  child: Text(
                    'ជ្រើសរើសសាខាហាង (Select Store Branch)',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary),
                  ),
                ),
                Divider(color: AppColors.border.withValues(alpha: 0.5)),
                ..._branches.map((b) {
                  final isSelected = _selectedBranch?.id == b.id;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isSelected
                          ? AppColors.primary
                          : AppColors.primary.withValues(alpha: 0.10),
                      child: Icon(
                        Icons.storefront,
                        size: 20,
                        color: isSelected ? Colors.white : AppColors.primary,
                      ),
                    ),
                    title: Text(
                      b.name,
                      style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ),
                    ),
                    subtitle:
                        Text(b.address, style: const TextStyle(fontSize: 12)),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: AppColors.primary)
                        : null,
                    onTap: () {
                      setState(() => _selectedBranch = b);
                      Navigator.pop(ctx);
                    },
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showProductDetailSheet(Product product) {
    int qty = 1;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            0,
            12,
            12 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: LiquidGlassContainer(
            borderRadius: 30,
            blurSigma: 26,
            padding: const EdgeInsets.all(18),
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
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: AspectRatio(
                      aspectRatio: 1.6,
                      child: CachedNetworkImage(
                        imageUrl: product.imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          color: const Color(0xFFF1F5F9),
                          child: const Icon(Icons.fastfood_outlined,
                              size: 44, color: AppColors.textMuted),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          product.name,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        product.formattedPrice,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primaryOf(context),
                        ),
                      ),
                    ],
                  ),
                  if (product.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      product.description,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondaryOf(context),
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      LiquidGlassContainer(
                        borderRadius: 16,
                        blurSigma: 14,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: qty > 1
                                  ? () => setSheetState(() => qty--)
                                  : null,
                              icon: const Icon(Icons.remove_rounded, size: 18),
                            ),
                            Text(
                              '$qty',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            IconButton(
                              onPressed: qty < product.stock
                                  ? () => setSheetState(() => qty++)
                                  : null,
                              icon: const Icon(Icons.add_rounded, size: 18),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: product.inStock
                                ? () {
                                    for (int i = 0; i < qty; i++) {
                                      CartController.instance.addItem(product);
                                    }
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'បានបន្ថែម ${qty}x "${product.name}" ទៅកន្ត្រក!'),
                                        behavior: SnackBarBehavior.floating,
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                : null,
                            icon: const Icon(Icons.shopping_bag_outlined,
                                size: 18),
                            label: Text(
                              'បន្ថែម • \$${(product.price * qty).toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                          ),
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
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettingsController.instance,
      builder: (context, _) {
        final user = AuthController.instance.currentUser;
        final tr = AppSettingsController.instance.tr;
        final onSurface = Theme.of(context).colorScheme.onSurface;

        return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: LiquidGlassAppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFFE0F2FE),
              backgroundImage: (user?.avatarUrl ?? '').isNotEmpty
                  ? NetworkImage(user!.avatarUrl!)
                  : null,
              onBackgroundImageError: (user?.avatarUrl ?? '').isNotEmpty
                  ? (_, __) {}
                  : null,
              child: (user?.avatarUrl ?? '').isEmpty
                  ? Text(
                      (user?.displayName.trim().isNotEmpty ?? false)
                          ? user!.displayName.trim().substring(0, 1).toUpperCase()
                          : 'U',
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${tr('សួស្តី', 'Hello')}, ${user?.displayName ?? tr('អតិថិជន', 'Customer')}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: onSurface),
                  ),
                  GestureDetector(
                    onTap: _showBranchPicker,
                    child: Row(
                      children: [
                        const Icon(Icons.storefront,
                            size: 12, color: AppColors.primaryLight),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            _selectedBranch?.name ?? 'Toul Kork Flagship Store',
                            style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down,
                            size: 16, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.textSecondary),
            onPressed: _loadData,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppColors.primary,
        child: CustomScrollView(
          slivers: [
            // Search Input (Liquid Glass)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: LiquidGlassContainer(
                  borderRadius: 22,
                  blurSigma: 20,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      setState(() => _searchQuery = val);
                      _scheduleProductFilter();
                    },
                    decoration: InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText: tr(
                        'ស្វែងរកមុខម្ហូប ភេសជ្ជៈ ឬទំនិញ...',
                        'Search food, drinks, or items...',
                      ),
                      prefixIcon: const Icon(Icons.search,
                          color: AppColors.textSecondary),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                                _scheduleProductFilter();
                              },
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),

            if (_isFiltering)
              const SliverToBoxAdapter(
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.primary,
                  backgroundColor: Colors.transparent,
                ),
              ),

            if (_loadError != null && !_isLoading)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Material(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.cloud_off_outlined,
                              color: AppColors.danger, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _loadError!,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _isLoading ? null : _loadData,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Promo Banner
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: 6, bottom: 10),
                child: _PromoBannerCarousel(),
              ),
            ),

            // Categories Bar
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final cat = _categories[idx];
                    final isSelected = _selectedCategory == cat.name;
                    final isDark =
                        Theme.of(context).brightness == Brightness.dark;
                    return ChoiceChip(
                      label: Text(cat.nameKhmer ?? cat.name),
                      selected: isSelected,
                      selectedColor: AppColors.primary,
                      backgroundColor: isDark
                          ? const Color(0xFF0C0C0F).withValues(alpha: 0.85)
                          : Colors.white.withValues(alpha: 0.68),
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                      side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : isDark
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : Colors.white.withValues(alpha: 0.90),
                          width: 1.2),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      showCheckmark: false,
                      onSelected: (selected) {
                        if (selected) {
                          _searchDebounce?.cancel();
                          setState(() => _selectedCategory = cat.name);
                          _filterProducts();
                        }
                      },
                    );
                  },
                ),
              ),
            ),

            // Products Grid Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${tr('មុខទំនិញពេញនិយម', 'Popular Items')} (${_products.length})',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimaryOf(context)),
                    ),
                    if (_selectedCategory != 'All')
                      TextButton(
                        onPressed: () {
                          _searchDebounce?.cancel();
                          setState(() => _selectedCategory = 'All');
                          _filterProducts();
                        },
                        child: const Text('មើលទាំងអស់',
                            style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ),

            // Product Grid or Empty / Loading
            if (_isLoading)
              const SliverToBoxAdapter(
                child: ProductGridSkeleton(count: 6),
              )
            else if (_loadError != null && _products.isEmpty)
              SliverFillRemaining(
                child: EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'មិនអាចភ្ជាប់ទៅកាន់ server បាន',
                  message: _loadError!,
                  buttonText: 'ព្យាយាមម្ដងទៀត',
                  onButtonPressed: _loadData,
                ),
              )
            else if (_products.isEmpty)
              SliverFillRemaining(
                child: EmptyState(
                  icon: Icons.search_off,
                  title: 'មិនមានមុខទំនិញឡើយ',
                  message: 'សូមសាកល្បងស្វែងរកពាក្យផ្សេង ឬផ្លាស់ប្តូរ Category',
                  buttonText: 'មើលទំនិញទាំងអស់',
                  onButtonPressed: () {
                    _searchController.clear();
                    _searchQuery = '';
                    _searchDebounce?.cancel();
                    setState(() => _selectedCategory = 'All');
                    _filterProducts();
                  },
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    childAspectRatio: 0.66,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final product = _products[index];
                      return LiquidGlassEntrance(
                        index: index % 6,
                        child: ProductCard(
                          product: product,
                          onTap: () => _showProductDetailSheet(product),
                        ),
                      );
                    },
                    childCount: _products.length,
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

class _PromoBannerData {
  final String eyebrow;
  final String title;
  final String subtitle;
  final String code;
  final String badgeValue;
  final String badgeLabel;
  final Color accentColor;
  final Color tintColor;

  const _PromoBannerData({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.code,
    required this.badgeValue,
    required this.badgeLabel,
    required this.accentColor,
    required this.tintColor,
  });
}

class _PromoBannerCarousel extends StatefulWidget {
  const _PromoBannerCarousel();

  @override
  State<_PromoBannerCarousel> createState() => _PromoBannerCarouselState();
}

class _PromoBannerCarouselState extends State<_PromoBannerCarousel> {
  static const List<_PromoBannerData> _slides = [
    _PromoBannerData(
      eyebrow: 'ការផ្តល់ជូនពិសេស',
      title: 'បញ្ចុះតម្លៃ ២០%',
      subtitle: 'សម្រាប់ការកុម្ម៉ង់តាមកម្មវិធី',
      code: 'OMNI20',
      badgeValue: '20%',
      badgeLabel: 'OFF',
      accentColor: Color(0xFF0A84FF),
      tintColor: Color(0xFFF2F7FF),
    ),
    _PromoBannerData(
      eyebrow: 'សេវាដឹកជញ្ជូនរហ័ស',
      title: 'ដឹកជញ្ជូនឥតគិតថ្លៃ',
      subtitle: 'ជ្រើសរើសកាតក្នុងគណនីពេលទូទាត់ប្រាក់',
      code: 'FREESHIP',
      badgeValue: 'FREE',
      badgeLabel: 'DELIVERY',
      accentColor: Color(0xFFD97706),
      tintColor: Color(0xFFFFFBF2),
    ),
  ];

  final PageController _pageController = PageController(viewportFraction: 1);
  int _activeIndex = 0;
  Timer? _autoScrollTimer;

  @override
  void initState() {
    super.initState();
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final nextIndex = (_activeIndex + 1) % _slides.length;
      _pageController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 154,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _slides.length,
            onPageChanged: (idx) => setState(() => _activeIndex = idx),
            itemBuilder: (context, idx) {
              final slide = _slides[idx];
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final onSurface = Theme.of(context).colorScheme.onSurface;
              final subColor = Theme.of(context).textTheme.bodySmall?.color ??
                  AppColors.textSecondary;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LiquidGlassContainer(
                  borderRadius: 24,
                  blurSigma: 20,
                  tintColor: isDark ? const Color(0xFF0B0B0E) : slide.tintColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              slide.eyebrow,
                              style: TextStyle(
                                color: slide.accentColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              slide.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: onSurface,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              slide.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: subColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: slide.accentColor
                                    .withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: slide.accentColor
                                      .withValues(alpha: 0.28),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.card_giftcard_rounded,
                                    size: 13,
                                    color: slide.accentColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppSettingsController.instance.tr(
                                      'មានក្នុងកាតគណនី',
                                      'In Account Cards',
                                    ),
                                    style: TextStyle(
                                      color: slide.accentColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 78,
                        height: 88,
                        decoration: BoxDecoration(
                          color: (isDark
                                  ? const Color(0xFF141418)
                                  : Colors.white)
                              .withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.18)
                                : Colors.white,
                            width: 1.4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: slide.accentColor.withValues(alpha: 0.12),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              slide.badgeValue,
                              style: TextStyle(
                                color: slide.accentColor,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              slide.badgeLabel,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_slides.length, (idx) {
            final isActive = idx == _activeIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 6,
              width: isActive ? 18 : 6,
              decoration: BoxDecoration(
                color: isActive
                    ? AppColors.primary
                    : AppColors.textMuted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _WaterDropletPainter extends CustomPainter {
  final bool isDark;
  final bool isActive;

  const _WaterDropletPainter({
    required this.isDark,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(28));

    canvas.save();
    canvas.clipRRect(rrect);

    // Rich 3D iOS water-lens dome: cool ice-blue tint + top specular + bottom depth
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                const Color(0xFF38BDF8).withValues(alpha: isActive ? 0.30 : 0.20),
                const Color(0xFF0F172A).withValues(alpha: isActive ? 0.48 : 0.36),
                const Color(0xFF0A84FF).withValues(alpha: isActive ? 0.28 : 0.18),
              ]
            : [
                Colors.white.withValues(alpha: isActive ? 0.88 : 0.78),
                const Color(0xFFE0F2FE).withValues(alpha: isActive ? 0.56 : 0.44),
                const Color(0xFFBAE6FD).withValues(alpha: isActive ? 0.68 : 0.52),
              ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, bodyPaint);

    // Sculpted 3D inner-rim shading (gives thick rounded liquid lens depth)
    final innerRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.45 : 0.95),
          const Color(0xFF38BDF8).withValues(alpha: isActive ? 0.35 : 0.18),
          const Color(0xFF0A84FF).withValues(alpha: isActive ? 0.32 : 0.16),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(1.2), innerRimPaint);

    // Crisp glossy 3D specular highlight arc near top of water droplet
    final glossRect = Rect.fromLTWH(
      size.width * 0.14,
      3,
      size.width * 0.72,
      size.height * 0.30,
    );
    final glossPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.18, -0.45),
        radius: 0.88,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.45 : 0.92),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(glossRect);
    canvas.drawOval(glossRect, glossPaint);

    // Soft bottom caustic light bounce (refracted blue-cyan glow)
    final causticRect = Rect.fromLTWH(
      size.width * 0.18,
      size.height * 0.68,
      size.width * 0.64,
      size.height * 0.28,
    );
    final causticPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: isActive ? 0.38 : 0.22),
          Colors.transparent,
        ],
      ).createShader(causticRect);
    canvas.drawOval(causticRect, causticPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_WaterDropletPainter oldDelegate) {
    return oldDelegate.isDark != isDark || oldDelegate.isActive != isActive;
  }
}
