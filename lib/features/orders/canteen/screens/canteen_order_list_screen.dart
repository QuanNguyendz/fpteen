import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fpteen/data/models/order_model.dart';
import 'package:fpteen/features/auth/providers/auth_provider.dart';
import 'package:fpteen/features/home/providers/stores_provider.dart';
import 'package:fpteen/features/orders/canteen/providers/canteen_orders_provider.dart';
import 'package:fpteen/shared/widgets/app_error_widget.dart';
import 'package:fpteen/shared/widgets/empty_state_widget.dart';
import 'package:fpteen/shared/widgets/loading_widget.dart';
import 'package:intl/intl.dart';

final _vndFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
final _timeFormat = DateFormat('HH:mm');

class CanteenOrderListScreen extends ConsumerWidget {
  const CanteenOrderListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(myStoreProvider);
    final ordersState = ref.watch(canteenOrdersProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: storeAsync.when(
          data: (s) => Text(s?.name ?? 'Cửa hàng'),
          loading: () => const Text('Cửa hàng'),
          error: (_, _) => const Text('Cửa hàng'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.insights_outlined),
            tooltip: 'Phân tích cửa hàng',
            onPressed: () => context.push('/canteen/analytics'),
          ),
          IconButton(
            icon: const Icon(Icons.restaurant_menu_outlined),
            tooltip: 'Quản lý menu',
            onPressed: () => context.push('/canteen/menu'),
          ),
          IconButton(
            icon: const Icon(Icons.store_outlined),
            tooltip: 'Thông tin cửa hàng',
            onPressed: () => context.push('/canteen/profile'),
          ),
          IconButton(
            icon: const Icon(Icons.logout_outlined),
            tooltip: 'Đăng xuất',
            onPressed: () =>
                ref.read(authNotifierProvider.notifier).signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary bar
          ordersState.when(
            data: (orders) {
              final paid = orders.where((o) => o.isPaid).length;
              final confirmed = orders.where((o) => o.isConfirmed).length;
              return Container(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    _SummaryChip(
                        label: 'Tổng hôm nay', count: orders.length, color: Colors.grey),
                    const SizedBox(width: 12),
                    _SummaryChip(
                        label: 'Chờ lấy', count: paid, color: Colors.orange),
                    const SizedBox(width: 12),
                    _SummaryChip(
                        label: 'Đã xong', count: confirmed, color: Colors.green),
                  ],
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          Expanded(
            child: ordersState.when(
              loading: () =>
                  const AppLoadingWidget(message: 'Đang tải đơn hàng...'),
              error: (e, _) => AppErrorWidget(
                message: e.toString(),
                onRetry: () =>
                    ref.read(canteenOrdersProvider.notifier).refresh(),
              ),
              data: (orders) {
                if (orders.isEmpty) {
                  return const EmptyStateWidget(
                    message: 'Chưa có đơn hàng hôm nay.',
                    icon: Icons.receipt_long_outlined,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () =>
                      ref.read(canteenOrdersProvider.notifier).refresh(),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) =>
                        _CanteenOrderCard(order: orders[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/canteen/scan'),
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Quét QR'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip(
      {required this.label, required this.count, required this.color});
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('$count',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 20, color: color)),
        Text(label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }
}

class _CanteenOrderCard extends ConsumerWidget {
  const _CanteenOrderCard({required this.order});
  final OrderModel order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isConfirmed = order.isConfirmed;
    final isCancelled = order.isCancelled;
    final canManualConfirm = order.isPaid && !isConfirmed;
    final canCancel = isConfirmed;

    // Card styling based on status
    final cardColor = isCancelled
        ? Colors.grey.shade50
        : isConfirmed
            ? Colors.green.shade50.withValues(alpha: 0.3)
            : Colors.white;
    final borderColor = isCancelled
        ? Colors.red.shade200
        : isConfirmed
            ? Colors.green.shade200
            : Colors.grey.shade300;

    return Card(
      elevation: (isConfirmed || isCancelled) ? 0 : 4,
      shadowColor: Colors.black.withValues(alpha: 0.05),
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 1),
      ),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Row: Order ID & Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade900,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '#${order.id.substring(0, 8).toUpperCase()}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isCancelled
                        ? Colors.red.withValues(alpha: 0.1)
                        : isConfirmed
                            ? Colors.green.withValues(alpha: 0.1)
                            : Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isCancelled
                            ? Icons.cancel
                            : isConfirmed
                                ? Icons.check_circle
                                : Icons.schedule,
                        size: 14,
                        color: isCancelled
                            ? Colors.red
                            : isConfirmed
                                ? Colors.green
                                : Colors.orange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isCancelled
                            ? 'Đã hủy'
                            : isConfirmed
                                ? 'Đã giao'
                                : 'Chờ lấy món',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isCancelled
                              ? Colors.red
                              : isConfirmed
                                  ? Colors.green
                                  : Colors.orange.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Middle: Customer & Time
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                  child: Icon(Icons.person,
                      size: 20, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.customerName ?? 'Khách vãng lai',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          decoration: (isConfirmed || isCancelled)
                              ? TextDecoration.lineThrough
                              : null,
                          color: (isConfirmed || isCancelled)
                              ? Colors.grey.shade600
                              : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.access_time, size: 12, color: Colors.grey.shade600),
                          const SizedBox(width: 4),
                          Text(
                            _timeFormat.format(
                                (order.pickupAt ?? order.createdAt).toLocal()),
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Tổng cộng',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    ),
                    Text(
                      _vndFormat.format(order.totalAmount),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: (isConfirmed || isCancelled)
                            ? Colors.grey.shade600
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 1),
            ),

            // Items List
            ...order.items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: (isConfirmed || isCancelled)
                              ? Colors.grey.shade200
                              : theme.colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${item.quantity}x',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: (isConfirmed || isCancelled)
                                ? Colors.grey.shade600
                                : theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.menuItemName ?? 'Món ăn',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                            color: (isConfirmed || isCancelled)
                                ? Colors.grey.shade500
                                : Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),

            if (order.note != null && order.note!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.comment, size: 16, color: Colors.amber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Ghi chú: ${order.note}',
                        style: TextStyle(
                            fontSize: 13,
                            color: Colors.amber.shade900,
                            fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Action Buttons
            if (canCancel) ...[
              const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: () async {
                    // Similar cancellation dialog logic
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Hủy đơn đã lấy món?'),
                        content: const Text(
                            'Bạn muốn hủy đơn này? Tính năng này chỉ dùng khi có sai sót thực tế.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Không')),
                          TextButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: Text('Hủy đơn',
                                  style: TextStyle(color: theme.colorScheme.error))),
                        ],
                      ),
                    );
                    if (ok != true) return;

                    try {
                      final supabase = ref.read(supabaseClientProvider);
                      final response = await supabase.functions.invoke(
                        'cancel-order',
                        body: {'order_id': order.id},
                      );
                      if (response.status == 200) {
                        ref
                            .read(canteenOrdersProvider.notifier)
                            .markCancelled(order.id);
                      }
                    } catch (_) {}
                  },
                  icon: Icon(Icons.remove_circle_outline,
                      color: Colors.grey.shade500, size: 18),
                  label: Text('Hủy / Hoàn tiền đơn này',
                      style: TextStyle(color: Colors.grey.shade600)),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}


