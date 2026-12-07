import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../state/app_settings_controller.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../../widgets/status_badge.dart';
import 'delivery_tracking_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final OrderService _orderService = OrderService();

  List<Order> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    try {
      final cached = await _orderService.getCachedMyOrders();
      if (cached.isNotEmpty && mounted) {
        setState(() {
          _orders = cached;
          _isLoading = false;
        });
      }
    } catch (_) {}

    if (_orders.isEmpty && mounted) {
      setState(() => _isLoading = true);
    }

    final list = await _orderService.getMyOrders();
    if (mounted) {
      setState(() {
        _orders = list;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettingsController.instance,
      builder: (context, _) {
        final tr = AppSettingsController.instance.tr;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: LiquidGlassAppBar(
            title: Text(tr('ប្រវត្តិការកុម្ម៉ង់', 'Order History')),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh, color: AppColors.textSecondary),
                onPressed: _loadOrders,
              ),
            ],
          ),
          body: _isLoading
              ? const OrderListSkeleton(count: 5)
              : _orders.isEmpty
                  ? EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: tr('មិនទាន់មានការកុម្ម៉ង់ឡើយ', 'No orders yet'),
                      message: tr(
                        'រាល់ការកុម្ម៉ង់ទំនិញរបស់អ្នកនឹងបង្ហាញនៅទីនេះ។',
                        'Your order history will appear here.',
                      ),
                    )
                  : RefreshIndicator(
                  onRefresh: _loadOrders,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: _orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      final order = _orders[idx];
                      final itemsSummary = order.items.isNotEmpty
                          ? order.items.map((i) => '${i.quantity}x ${i.productName}').join(', ')
                          : 'មុខទំនិញដឹកជញ្ជូន';

                      return LiquidGlassEntrance(
                        index: idx,
                        child: LiquidGlassContainer(
                          borderRadius: 22,
                          blurSigma: 20,
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(22),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(22),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        DeliveryTrackingScreen(orderId: order.id),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        order.orderNumber,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: isDark
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusBadge(status: order.status),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  itemsSummary,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark
                                        ? const Color(0xFFCBD5E1)
                                        : AppColors.textSecondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const Divider(height: 20),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tr('ទឹកប្រាក់សរុប', 'Total Amount'),
                                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                        ),
                                        Text(
                                          '\$${order.totalAmount.toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryOf(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => DeliveryTrackingScreen(orderId: order.id),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.location_searching, size: 16),
                                      label: Text(
                                        tr('តាមដានការដឹក', 'Track Order'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        backgroundColor: isDark
                                            ? AppColors.primary.withValues(alpha: 0.22)
                                            : const Color(0xFFE0F2FE),
                                        foregroundColor: isDark
                                            ? const Color(0xFF60A5FA)
                                            : AppColors.primary,
                                        elevation: 0,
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
        );
      },
    );
  }
}
