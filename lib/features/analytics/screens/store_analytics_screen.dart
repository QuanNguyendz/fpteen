import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpteen/features/analytics/providers/store_analytics_provider.dart';
import 'package:fpteen/shared/widgets/loading_widget.dart';
import 'package:fpteen/shared/widgets/app_error_widget.dart';
import 'package:intl/intl.dart';

final _currency = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

class StoreAnalyticsScreen extends ConsumerWidget {
  const StoreAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(storeAnalyticsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.grey.shade50, // Premium light background
      appBar: AppBar(
        title: const Text('Phân tích cửa hàng'),
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      body: async.when(
        loading: () =>
            const AppLoadingWidget(message: 'Đang tải số liệu phân tích...'),
        error: (e, _) => AppErrorWidget(
          message: e.toString(),
          onRetry: () => ref.invalidate(storeAnalyticsProvider),
        ),
        data: (data) {
          final stats = data.ratingStats;
          final avgRating = (stats['avg_rating'] ?? 0.0) as num;
          final ratingCount = (stats['rating_count'] ?? 0) as num;
          final latestRevenue = data.revenueByMonth.isNotEmpty
              ? data.revenueByMonth.first['total_revenue'] ?? 0
              : 0;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Overview KPIs
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        title: 'Doanh thu tháng',
                        value: latestRevenue > 0
                            ? _currency.format(latestRevenue)
                            : '—',
                        icon: Icons.monetization_on_rounded,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _KpiCard(
                        title: 'Đánh giá ($ratingCount)',
                        value: ratingCount > 0
                            ? avgRating.toStringAsFixed(1)
                            : 'Chưa có',
                        icon: Icons.star_rounded,
                        color: Colors.amber.shade600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // 2. Revenue History Card
                _SectionCard(
                  title: 'Doanh thu theo tháng',
                  icon: Icons.bar_chart_rounded,
                  child: data.revenueByMonth.isEmpty
                      ? const _EmptyState(text: 'Chưa có đơn hàng để tính doanh thu.')
                      : Column(
                          children: data.revenueByMonth.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final row = entry.value;
                            return Column(
                              children: [
                                ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${row['month']}/${row['year']}',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: theme.colorScheme.primary),
                                    ),
                                  ),
                                  title: Text(
                                    _currency.format(row['total_revenue']),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15),
                                  ),
                                  subtitle: Text(
                                      '${row['orders_count']} đơn hoàn tất',
                                      style: TextStyle(
                                          color: Colors.grey.shade600)),
                                ),
                                if (idx != data.revenueByMonth.length - 1)
                                  const Divider(height: 1),
                              ],
                            );
                          }).toList(),
                        ),
                ),
                const SizedBox(height: 24),

                // 3. Best Sellers Leaderboard
                _SectionCard(
                  title: 'Top Món Bán Chạy',
                  icon: Icons.local_fire_department_rounded,
                  iconColor: Colors.redAccent,
                  child: data.bestSellers.isEmpty
                      ? const _EmptyState(text: 'Chưa có dữ liệu món bán chạy.')
                      : Column(
                          children: data.bestSellers.asMap().entries.map((entry) {
                            final rank = entry.key + 1;
                            final row = entry.value;
                            final isTop = rank <= 3;

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  // Rank Badge
                                  Container(
                                    width: 32,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isTop
                                          ? theme.colorScheme.primary
                                          : Colors.grey.shade200,
                                    ),
                                    child: Text(
                                      '#$rank',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: isTop
                                            ? Colors.white
                                            : Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  // Item Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          row['name'] as String,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 15),
                                        ),
                                        Text(
                                          '${row['total_quantity']} phần đã bán',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Revenue Generation
                                  Text(
                                    _currency.format(row['total_revenue']),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                ),
                const SizedBox(height: 24),

                // 4. Ratings Distribution
                _SectionCard(
                  title: 'Phân bố đánh giá',
                  icon: Icons.thumbs_up_down_rounded,
                  child: ratingCount == 0
                      ? const _EmptyState(text: 'Chưa có đánh giá nào.')
                      : Column(
                          children: [
                            for (int star = 5; star >= 1; star--)
                              _StarBar(
                                star: star,
                                count: (stats['star_$star'] ?? 0) as int,
                                total: ratingCount.toInt(),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    this.iconColor,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Color? iconColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: iconColor ?? Colors.black87),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.grey.shade400, fontStyle: FontStyle.italic),
      ),
    );
  }
}

class _StarBar extends StatelessWidget {
  const _StarBar({required this.star, required this.count, required this.total});
  final int star;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Row(
              children: [
                Text('$star', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 4),
                const Icon(Icons.star_rounded, size: 14, color: Colors.amber),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: ratio,
                backgroundColor: Colors.grey.shade100,
                color: Colors.amber.shade500,
                minHeight: 10,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 24,
            child: Text(
              '$count',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ),
        ],
      ),
    );
  }
}

