import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fpteen/data/models/menu_item_model.dart';
import 'package:fpteen/data/models/store_model.dart';
import 'package:fpteen/features/feedback/providers/store_feedback_provider.dart';
import 'package:fpteen/features/home/providers/stores_provider.dart';
import 'package:fpteen/features/menu/providers/cart_provider.dart';
import 'package:fpteen/features/menu/providers/menu_provider.dart';
import 'package:fpteen/shared/widgets/app_error_widget.dart';
import 'package:fpteen/shared/widgets/loading_widget.dart';
import 'package:intl/intl.dart';
import 'package:fpteen/features/menu/screens/nutrition_analysis_sheet.dart';

final _vndFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

final _storeProvider = FutureProvider.family.autoDispose<StoreModel, String>(
    (ref, storeId) {
  return ref.watch(storeRepositoryProvider).fetchStore(storeId);
});

class StoreMenuScreen extends ConsumerWidget {
  const StoreMenuScreen({super.key, required this.storeId});
  final String storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menuAsync = ref.watch(storeMenuProvider(storeId));
    final cart = ref.watch(cartProvider);
    final storeAsync = ref.watch(_storeProvider(storeId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Menu'),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.warning_amber_rounded,
              color: Colors.red,
            ),
            tooltip: 'Báo cáo cửa hàng',
            onPressed: () {
              final storeName = storeAsync.valueOrNull?.name ?? 'Cửa hàng';
              context.push(
                '/home/report/$storeId',
                extra: {'storeName': storeName},
              );
            },
          ),
          if (!cart.isEmpty)
            Stack(
              alignment: Alignment.topRight,
              children: [
                IconButton(
                  icon: const Icon(Icons.shopping_cart_outlined),
                  onPressed: () => context.push('/home/cart'),
                ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${cart.totalQuantity}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: menuAsync.when(
        loading: () => const AppLoadingWidget(message: 'Đang tải menu...'),
        error: (e, _) => AppErrorWidget(
          message: e.toString(),
          onRetry: () => ref.invalidate(storeMenuProvider(storeId)),
        ),
        data: (menuData) {
          final allCategories = [
            ...menuData.categories,
          ];
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: _StoreMenuHeader(
                    storeId: storeId,
                    storeAsync: storeAsync,
                  ),
                ),
              ),
              // Category chips
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      for (final cat in allCategories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            label: Text(cat.name),
                            onPressed: () {},
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Items grouped by category
              for (final cat in allCategories)
                ..._buildCategorySliver(
                    context, ref, cat.name, menuData.itemsByCategory(cat.id),
                    storeId),
              // Uncategorized
              if (menuData.uncategorized.isNotEmpty)
                ..._buildCategorySliver(context, ref, 'Món ăn',
                    menuData.uncategorized, storeId),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          );
        },
      ),
      bottomNavigationBar:
          cart.containsStore(storeId) && !cart.isEmpty
          ? _CartBar(cart: cart, storeId: storeId)
          : null,
    );
  }

  List<Widget> _buildCategorySliver(BuildContext context, WidgetRef ref,
      String catName, List<MenuItemModel> items, String storeId) {
    if (items.isEmpty) return [];
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            catName,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (ctx, i) => _MenuItemTile(item: items[i], storeId: storeId),
          childCount: items.length,
        ),
      ),
    ];
  }
}

class _StoreMenuHeader extends ConsumerWidget {
  const _StoreMenuHeader({
    required this.storeId,
    required this.storeAsync,
  });

  final String storeId;
  final AsyncValue<StoreModel> storeAsync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(storeRatingStatsProvider(storeId));

    return storeAsync.when(
      loading: () => const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (store) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.15),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info Section
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Logo
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade100),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: store.logoUrl != null
                            ? CachedNetworkImage(
                                imageUrl: store.logoUrl!,
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                width: 72,
                                height: 72,
                                color: Colors.grey.shade100,
                                child: Icon(Icons.storefront_outlined, color: Colors.grey.shade400, size: 32),
                              ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Details
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            store.name,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.2, color: Colors.black87),
                          ),
                          const SizedBox(height: 6),
                          // Rating & Status
                          Row(
                            children: [
                              const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                              const SizedBox(width: 4),
                              statsAsync.maybeWhen(
                                data: (stats) => Text(
                                  stats.ratingCount == 0 ? 'Mới' : '${stats.avgRating.toStringAsFixed(1)} (${stats.ratingCount} lượt)',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.grey.shade800),
                                ),
                                orElse: () => Text('...', style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: store.isOpenNow ? Colors.green.shade50 : Colors.grey.shade200, 
                                  borderRadius: BorderRadius.circular(4)
                                ),
                                child: Text(
                                  store.isOpenNow ? 'Đang mở cửa' : 'Đã đóng cửa', 
                                  style: TextStyle(
                                    color: store.isOpenNow ? Colors.green.shade700 : Colors.grey.shade700, 
                                    fontSize: 11, 
                                    fontWeight: FontWeight.w800
                                  )
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // Address
                          if (store.address != null)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.location_on_rounded, color: Colors.redAccent, size: 14),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    store.address!,
                                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.w500),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
              Divider(height: 1, thickness: 1, color: Colors.grey.shade100),
              // Feedback Action
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.push('/home/store/$storeId/feedback'),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.rate_review_outlined, color: Colors.deepOrange.shade400, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Xem đánh giá & bình luận',
                          style: TextStyle(color: Colors.deepOrange.shade600, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        const Spacer(),
                        Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MenuItemTile extends ConsumerWidget {
  const _MenuItemTile({required this.item, required this.storeId});
  final MenuItemModel item;
  final String storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qty = ref.watch(cartProvider.select((c) => c.quantityOf(item.id)));
    final theme = Theme.of(context);
    
    final bool isFlashSaleActive = item.isFlashSale && 
        item.flashSalePrice != null && 
        item.flashSaleEndTime != null && 
        item.flashSaleEndTime!.isAfter(DateTime.now());
    
    final int displayPrice = isFlashSaleActive ? item.flashSalePrice! : item.price;

    return Opacity(
      opacity: item.isAvailable ? 1.0 : 0.5,
      child: GestureDetector(
        onTap: () => showNutritionSheet(
          context,
          item: item,
        ),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Thumbnail
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: item.imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: item.imageUrl!,
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            width: 80,
                            height: 80,
                            color: Colors.grey.shade200,
                            child: Icon(Icons.fastfood_outlined,
                                color: Colors.grey.shade400),
                          ),
                  ),
                  if (isFlashSaleActive)
                    Positioned(
                      top: 0,
                      left: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        decoration: const BoxDecoration(
                          color: Colors.orange,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(12),
                            bottomRight: Radius.circular(8),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bolt, color: Colors.white, size: 10),
                            Text('SALE', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 15)),
                    if ((item.ratingCount ?? 0) > 0) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.star,
                              size: 14, color: Colors.amber.shade700),
                          const SizedBox(width: 4),
                          Text(
                            '${(item.avgRating ?? 0).toStringAsFixed(1)} (${item.ratingCount})',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (item.description != null)
                      Text(item.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600)),
                    const SizedBox(height: 4),
                    if (isFlashSaleActive)
                      Row(
                        children: [
                          Text(
                            _vndFormat.format(displayPrice),
                            style: TextStyle(
                              color: Colors.orange.shade700,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _vndFormat.format(item.price),
                            style: TextStyle(
                              decoration: TextDecoration.lineThrough,
                              color: Colors.grey.shade500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        _vndFormat.format(displayPrice),
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    if (isFlashSaleActive)
                      _FlashSaleCountdown(
                        endTime: item.flashSaleEndTime!,
                        quantity: item.flashSaleQuantity,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (item.isAvailable)
                _QuantityControl(item: item, qty: qty, storeId: storeId)
              else
                Text('Hết hàng',
                    style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.error,
                        fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuantityControl extends ConsumerWidget {
  const _QuantityControl(
      {required this.item, required this.qty, required this.storeId});
  final MenuItemModel item;
  final int qty;
  final String storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.read(cartProvider.notifier);
    final color = Theme.of(context).colorScheme.primary;

    if (qty == 0) {
      return GestureDetector(
        onTap: () => cart.addItem(item, storeId),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.add, color: Colors.white, size: 20),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => cart.removeItem(item.id),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              border: Border.all(color: color),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.remove, color: color, size: 18),
          ),
        ),
        SizedBox(
          width: 32,
          child: Text('$qty',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ),
        GestureDetector(
          onTap: () => cart.addItem(item, storeId),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const Icon(Icons.add, color: Colors.white, size: 18),
          ),
        ),
      ],
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar({required this.cart, required this.storeId});
  final CartState cart;
  final String storeId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ElevatedButton(
          onPressed: () => context.push('/home/cart'),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${cart.totalQuantityForStore(storeId)} món',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              const Text('Xem giỏ hàng',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(
                _vndFormat.format(cart.totalAmountForStore(storeId)),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlashSaleCountdown extends StatefulWidget {
  const _FlashSaleCountdown({required this.endTime, this.quantity});
  final DateTime endTime;
  final int? quantity;

  @override
  State<_FlashSaleCountdown> createState() => _FlashSaleCountdownState();
}

class _FlashSaleCountdownState extends State<_FlashSaleCountdown> {
  late Timer _timer;
  late Duration _duration;

  @override
  void initState() {
    super.initState();
    _calculateDuration();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _calculateDuration();
    });
  }

  void _calculateDuration() {
    if (!mounted) return;
    setState(() {
      _duration = widget.endTime.difference(DateTime.now().toUtc());
      if (_duration.isNegative) {
        _duration = Duration.zero;
        _timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_duration.isNegative || _duration == Duration.zero) return const SizedBox.shrink();

    final h = _duration.inHours;
    final m = _duration.inMinutes % 60;
    final s = _duration.inSeconds % 60;
    final isUrgent = _duration.inMinutes < 10;
    
    final timeStr = h > 0
        ? '${h}h ${m.toString().padLeft(2, '0')}p'
        : m > 0
            ? '${m}p ${s.toString().padLeft(2, '0')}s'
            : '${s}s';

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          if (widget.quantity != null) ...[
            const Icon(Icons.local_fire_department_rounded, color: Colors.redAccent, size: 12),
            const SizedBox(width: 2),
            Text(
              'Còn ${widget.quantity} suất',
              style: TextStyle(
                fontSize: 11,
                color: widget.quantity! <= 5 ? Colors.red.shade700 : Colors.orange.shade800,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Container(width: 1, height: 11, color: Colors.orange.shade200),
            const SizedBox(width: 8),
          ],
          Icon(Icons.access_time_filled_rounded, size: 12,
              color: isUrgent ? Colors.red.shade600 : Colors.orange.shade600),
          const SizedBox(width: 2),
          Text(
            'Còn $timeStr',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isUrgent ? Colors.red.shade700 : Colors.orange.shade700,
            ),
          ),
        ],
      ),
    );
  }
}
