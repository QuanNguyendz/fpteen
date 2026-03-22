import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fpteen/data/models/store_model.dart';
import 'package:fpteen/features/auth/providers/auth_provider.dart';
import 'package:fpteen/features/home/providers/stores_provider.dart';
import 'package:fpteen/features/menu/providers/cart_provider.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:fpteen/shared/widgets/app_error_widget.dart';
import 'package:fpteen/shared/widgets/empty_state_widget.dart';
import 'package:fpteen/shared/widgets/loading_widget.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isGridView = false;

  @override
  void initState() {
    super.initState();
    _setupPushNotifications();
  }

  Future<void> _setupPushNotifications() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await messaging.subscribeToTopic('flash_sales');

      // Bắt thông báo cục bộ chỉ hiển thị khi Sinh viên đang ĐỨNG tại HomeScreen
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (message.notification != null && mounted) {
          // Ktra HomeScreen có đang là màn hình hiển thị trên cùng không
          if (ModalRoute.of(context)?.isCurrent == true) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.notification!.title ?? 'Flash Sale!',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message.notification!.body ?? '',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
                backgroundColor: Colors.orange.shade800,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
                elevation: 6,
              ),
            );
          }
        }
      });
    } catch (e) {
      debugPrint('Lỗi cài đặt Push Notification: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).user;
    final storesAsync = ref.watch(activeStoresProvider);
    final cart = ref.watch(cartProvider);

    return Scaffold(

      appBar: AppBar(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Text(
          'FPTeen',
          style: TextStyle(fontWeight: FontWeight.w800, color: Colors.deepOrange),
        ),
        actions: [
          // Nút gọi ý AI
          IconButton(
            icon: const Icon(Icons.auto_awesome, color: Colors.amber),
            tooltip: 'Hôm nay ăn gì? (AI)',
            onPressed: () => context.push('/home/ai'),
          ),
          // Cart
          if (!cart.isEmpty)
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.shopping_cart_outlined, color: Colors.black87),
                  tooltip: 'Giỏ hàng',
                  onPressed: () => context.push('/home/cart'),
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${cart.totalQuantity}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          IconButton(
            icon: Icon(
              _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
              color: Colors.black87,
            ),
            tooltip: _isGridView ? 'Hiển thị danh sách' : 'Hiển thị lưới',
            onPressed: () => setState(() => _isGridView = !_isGridView),
          ),
          IconButton(
            icon: const Icon(Icons.history_rounded, color: Colors.black87),
            tooltip: 'Lịch sử',
            onPressed: () => context.push('/home/orders'),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.black87),
            tooltip: 'Đăng xuất',
            onPressed: () async {
              await ref.read(authNotifierProvider.notifier).signOut();
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: Colors.deepOrange,
        onRefresh: () async {
          ref.read(activeStoresProvider.notifier).refresh();
          // Thêm delay nhẹ để UI RefreshIndicator xoay đẹp hơn
          await Future.delayed(const Duration(milliseconds: 600));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // GREETING BANNER
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.deepOrange.shade100,
                      child: const Icon(Icons.person_rounded, color: Colors.deepOrange),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Xin chào, ${user?.fullName ?? 'bạn'} 👋',
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Hôm nay bạn muốn ăn gì?',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // AUTO-SCROLLING BANNER
            const SliverToBoxAdapter(
              child: _HomeBannerSlider(),
            ),

            // TITLE: CỬA HÀNG
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                child: Row(
                  children: [
                    const Icon(Icons.storefront_rounded, color: Colors.deepOrange, size: 22),
                    const SizedBox(width: 8),
                    const Text(
                      'Cửa hàng nổi bật',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Tất cả',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.deepOrange.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // STORES LIST OR GRID
            storesAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: AppLoadingWidget(message: 'Đang tải cửa hàng...')),
              ),
              error: (e, _) => SliverFillRemaining(
                child: Center(
                  child: AppErrorWidget(
                    message: e.toString(),
                    onRetry: () => ref.read(activeStoresProvider.notifier).refresh(),
                  ),
                ),
              ),
              data: (stores) {
                if (stores.isEmpty) {
                  return const SliverFillRemaining(
                    child: Center(
                      child: EmptyStateWidget(
                        message: 'Hiện tại chưa có cửa hàng nào hoạt động.',
                        icon: Icons.store_outlined,
                      ),
                    ),
                  );
                }

                if (_isGridView) {
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.75,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) => _StoreGridCard(store: stores[i]),
                        childCount: stores.length,
                      ),
                    ),
                  );
                } else {
                  return SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) => _StoreCard(store: stores[i]),
                        childCount: stores.length,
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── BANNER SLIDER WIDGET ─────────────────────────────────────────────────────

class _HomeBannerSlider extends StatefulWidget {
  const _HomeBannerSlider();

  @override
  State<_HomeBannerSlider> createState() => _HomeBannerSliderState();
}

class _HomeBannerSliderState extends State<_HomeBannerSlider> {
  final PageController _pageController = PageController(viewportFraction: 0.92);
  int _currentPage = 0;
  Timer? _timer;

  final List<Map<String, String>> _banners = [
    {
      'image': 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=1000&q=80',
      'title': 'Khởi động\nngày mới'
    },
    {
      'image': 'https://images.unsplash.com/photo-1541592106381-b31e9677c0e5?w=1000&q=80',
      'title': 'Đồ ăn nhanh\nCực đã'
    },
    {
      'image': 'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=1000&q=80',
      'title': 'Pizza tưng bừng\nKhuyến mãi'
    },
    {
      'image': 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=1000&q=80',
      'title': 'Thịt nướng BBQ\nĐậm vị'
    },
    {
      'image': 'https://images.unsplash.com/photo-1511920170033-f8396924c348?w=1000&q=80',
      'title': 'Giải khát\nMùa hè'
    },
    {
      'image': 'https://images.unsplash.com/photo-1556881286-fc6915169721?w=1000&q=80',
      'title': 'Tráng miệng\nNgọt ngào'
    },
  ];

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 4), (Timer timer) {
      if (_pageController.hasClients) {
        int nextPage = _currentPage + 1;
        if (nextPage >= _banners.length) {
          nextPage = 0;
          _pageController.animateToPage(
            nextPage,
            duration: const Duration(milliseconds: 600),
            curve: Curves.fastOutSlowIn,
          );
        } else {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutQuart,
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 16),
        SizedBox(
          height: 150,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (idx) => setState(() => _currentPage = idx),
            itemCount: _banners.length,
            itemBuilder: (context, index) {
              final banner = _banners[index];
              return AnimatedBuilder(
                animation: _pageController,
                builder: (context, child) {
                  double value = 1.0;
                  if (_pageController.position.haveDimensions) {
                    value = _pageController.page! - index;
                    value = (1 - (value.abs() * 0.2)).clamp(0.8, 1.0);
                  }
                  return Center(
                    child: SizedBox(
                      height: Curves.easeOut.transform(value) * 150,
                      width: double.infinity,
                      child: child,
                    ),
                  );
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      )
                    ],
                    image: DecorationImage(
                      image: CachedNetworkImageProvider(banner['image']!),
                      fit: BoxFit.cover,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.6),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    alignment: Alignment.bottomLeft,
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      banner['title']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _banners.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              height: 6,
              width: _currentPage == index ? 20 : 6,
              decoration: BoxDecoration(
                color: _currentPage == index ? Colors.deepOrange : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── STORE CARD LIST VIEW ─────────────────────────────────────────────────────
// Layout ngang: Logo vuông bên trái, thông tin bên phải -> Tránh bị cắt ảnh logo.

class _StoreCard extends StatelessWidget {
  const _StoreCard({required this.store});
  final StoreModel store;

  @override
  Widget build(BuildContext context) {
    final avgRating = store.avgRating ?? 0;
    final ratingCount = store.ratingCount ?? 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/home/store/${store.id}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // LOGO STORE
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: store.logoUrl != null
                          ? CachedNetworkImage(
                              imageUrl: store.logoUrl!,
                              height: 90,
                              width: 90,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => _PlaceholderImage(size: 90),
                              errorWidget: (_, _, _) => _PlaceholderImage(size: 90),
                            )
                          : _PlaceholderImage(size: 90),
                    ),
                    if (avgRating >= 4.0 && ratingCount >= 5)
                      Positioned(
                        top: 0,
                        left: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(12),
                              bottomRight: Radius.circular(8),
                            ),
                          ),
                          child: const Text(
                            '🔥 HOT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                // STORE DETAILS
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              store.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.black87,
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (ratingCount > 0) ...[
                            const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '${avgRating.toStringAsFixed(1)} ($ratingCount)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: store.isOpenNow ? Colors.green.shade50 : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: store.isOpenNow ? Colors.green.shade200 : Colors.grey.shade400),
                            ),
                            child: Text(
                              store.isOpenNow ? 'Đang mở cửa' : 'Đã đóng cửa',
                              style: TextStyle(
                                fontSize: 10,
                                color: store.isOpenNow ? Colors.green.shade700 : Colors.grey.shade700,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (store.description != null && store.description!.isNotEmpty) ...[
                        Text(
                          store.description!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey.shade800, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                      ],
                      if (store.address != null)
                        Row(
                          children: [
                            const Icon(Icons.location_on_rounded, size: 14, color: Colors.redAccent),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                store.address!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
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
        ),
      ),
    );
  }
}

// ── STORE GRID CARD ────────────────────────────────────────────────────────
// Nâng cấp thẻ Grid đẹp hơn, ảnh logo chiếm phần lớn với style premium.

class _StoreGridCard extends StatelessWidget {
  const _StoreGridCard({required this.store});
  final StoreModel store;

  @override
  Widget build(BuildContext context) {
    final avgRating = store.avgRating ?? 0;
    final ratingCount = store.ratingCount ?? 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/home/store/${store.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      child: store.logoUrl != null
                          ? CachedNetworkImage(
                              imageUrl: store.logoUrl!,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => _PlaceholderImage(),
                              errorWidget: (_, _, _) => _PlaceholderImage(),
                            )
                          : _PlaceholderImage(),
                    ),
                    if (avgRating >= 4.0 && ratingCount >= 5)
                      Positioned(
                        top: 0,
                        left: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(16),
                              bottomRight: Radius.circular(12),
                            ),
                          ),
                          child: const Text(
                            '🔥 HOT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      store.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (ratingCount > 0) ...[
                          const Icon(Icons.star_rounded, color: Colors.amber, size: 12),
                          const SizedBox(width: 2),
                          Text(
                            avgRating.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            store.isOpenNow ? 'Đang mở cửa' : 'Đã đóng cửa',
                            style: TextStyle(
                              fontSize: 9,
                              color: store.isOpenNow ? Colors.green.shade700 : Colors.grey.shade600,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (store.description != null && store.description!.isNotEmpty) ...[
                      Text(
                        store.description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.grey.shade800, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                    ],
                    if (store.address != null)
                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded, size: 10, color: Colors.redAccent),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              store.address!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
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
      ),
    );
  }
}

class _PlaceholderImage extends StatelessWidget {
  final double? size;
  const _PlaceholderImage({this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size ?? double.infinity,
      width: size ?? double.infinity,
      color: Colors.grey.shade100,
      child: Icon(Icons.restaurant_rounded, size: (size ?? 100) * 0.4, color: Colors.grey.shade300),
    );
  }
}