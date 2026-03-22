import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:fpteen/core/services/groq_key_manager.dart';
import 'package:fpteen/data/models/menu_item_model.dart';
import 'package:fpteen/data/models/category_model.dart';
import 'package:fpteen/data/repositories/menu_repository.dart';
import 'package:fpteen/features/menu/providers/cart_provider.dart';
import 'package:fpteen/features/menu/providers/menu_provider.dart';
import 'package:intl/intl.dart';

final _vndFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

// ── App colors ──────────────────────────────────────────────
const _kOrange = Color(0xFFE85D04);
const _kAmber  = Color(0xFFFFB703);

// ── Model ───────────────────────────────────────────────────
class ComboSuggestion {
  const ComboSuggestion({required this.item, required this.reason});
  final MenuItemModel item;
  final String reason;
}

// ── Provider ────────────────────────────────────────────────
// Key = "storeId|item1,item2,..." — thay đổi theo nội dung giỏ hàng
// để Riverpod tạo instance mới và gọi AI lại khi thêm/bớt món.
final comboSuggestionsProvider =
    FutureProvider.family<List<ComboSuggestion>, String>((ref, compositeKey) async {
  // compositeKey = "storeId|id1,id2,id3" (đã sort)
  final storeId = compositeKey.split('|').first;

  final cartItemIds = ref
      .read(cartProvider)
      .itemsForStore(storeId)
      .map((i) => i.menuItem.id)
      .toSet();
  if (cartItemIds.isEmpty) return [];

  // Nếu menu đã được load vào StateNotifier thì dùng luôn, không thì fetch từ repo
  final menuAsync = ref.read(storeMenuProvider(storeId));
  final StoreMenuData menuData;
  if (menuAsync.valueOrNull != null) {
    menuData = menuAsync.value!;
  } else {
    // Fetch menu trực tiếp từ repository (tránh phụ thuộc vào StateNotifier chưa load)
    final repo = ref.read(menuRepositoryProvider);
    final results = await Future.wait([
      repo.fetchCategories(storeId),
      repo.fetchMenuItems(storeId),
    ]);
    menuData = StoreMenuData(
      categories: results[0] as List<CategoryModel>,
      items: results[1] as List<MenuItemModel>,
    );
  }

  final allItems = [
    ...menuData.uncategorized,
    for (final cat in menuData.categories) ...menuData.itemsByCategory(cat.id),
  ];

  final cartMenuItems = allItems.where((m) => cartItemIds.contains(m.id)).toList();
  if (cartMenuItems.isEmpty) return [];

  final available = allItems
      .where((m) => m.isAvailable && !cartItemIds.contains(m.id))
      .toList();
  if (available.isEmpty) return [];

  String _truncate(String? text) {
    if (text == null) return '';
    final t = text.replaceAll('\n', ' ').trim();
    return t.length > 80 ? '${t.substring(0, 77)}...' : t;
  }

  // Chuỗi mô tả giỏ hàng
  final cartStr = cartMenuItems
      .map((m) {
        final d = _truncate(m.description);
        return '- ${m.name}${d.isNotEmpty ? " ($d)" : ""}';
      })
      .join('\n');

  // Giới hạn 20 món gửi lên AI (đồ uống ưu tiên lên đầu để AI dễ gợi ý hơn)
  bool isDrink(MenuItemModel m) {
    final n = m.name.toLowerCase();
    return n.contains('nước') || n.contains('trà') || n.contains('cà phê') ||
        n.contains('sữa') || n.contains('sinh tố') || n.contains('nước ép') ||
        n.contains('juice') || n.contains('tea') || n.contains('coffee') ||
        n.contains('cola') || n.contains('pepsi');
  }

  final limited = [
    ...available.where(isDrink),
    ...available.where((m) => !isDrink(m)),
  ].take(20).toList();

  // Dùng chỉ số (1, 2, 3...) thay UUID để tránh AI bị cắt giữa chừng
  final indexedItems = limited.asMap().entries.toList(); // {0: item, 1: item, ...}
  final itemByIndex  = {for (final e in indexedItems) (e.key + 1): e.value};
  final menuStr = indexedItems
      .map((e) {
        final d = _truncate(e.value.description);
        return '${e.key + 1}. ${e.value.name} | ${e.value.price}đ${d.isNotEmpty ? " | $d" : ""}';
      })
      .join('\n');

  final prompt = '''
Bạn là trợ lý AI chuyên gợi ý combo đồ ăn/thức uống thông minh.

Giỏ hàng hiện tại của khách:
$cartStr

Danh sách món còn lại của quán (STT | Tên | Giá | Mô tả):
$menuStr

Nhiệm vụ: Gợi ý TỐI ĐA 3 món CHÍNH XÁC TỪ DANH SÁCH TRÊN để ăn kèm/uống kèm cho phù hợp.
- Nếu giỏ chưa có nước, ưu tiên cao nhất là đồ uống.
- Nếu giỏ đã có nước, gợi ý đồ ăn nhẹ, topping, tráng miệng.
- Lý do gợi ý giải thích sự cân bằng hương vị (ví dụ: "Giải khát chống ngán", "Thêm topping cho trà sữa") dài dưới 15 từ.

QUY TẮC BẮT BUỘC:
1. TUYỆT ĐỐI KHÔNG BỊA RA món ăn không có trong danh sách. Chỉ sử dụng "idx" là STT có thật trong danh sách món.
2. Nếu giỏ hàng đã quá đủ món (vd: đã có cơm + nước + tráng miệng) hoặc không có món nào hợp lý để mix, BẮT BUỘC trả về mảng rỗng: {"items": []}. Không cố gắng ép người dùng mua thêm đồ vô nghĩa.

BẮT BUỘC TRẢ VỀ JSON HỢP LỆ THEO CẤU TRÚC:
{
  "items": [
    {
      "idx": <số thứ tự>,
      "reason": "<Lý do thuyết phục nhưng cực ngắn gọn>"
    }
  ]
}
''';

  String text = await GroqKeyManager.instance.callWithRotation(
    prompt: prompt,
    isJsonResponse: true,
  );

  List<dynamic> decoded = [];
  try {
    final dynamic rawDecoded = jsonDecode(text);
    if (rawDecoded is List) {
      decoded = rawDecoded;
    } else if (rawDecoded is Map) {
      final firstList = rawDecoded.values.firstWhere(
        (v) => v is List,
        orElse: () => <dynamic>[],
      ) as List<dynamic>;
      decoded = firstList;
    }
  } catch (e) {
    log('[ComboSuggestions] JSON parse FAILED: $e\nRaw: $text', name: 'Groq');
    return [];
  }

  final results = <ComboSuggestion>[];
  for (final entry in decoded) {
    final idx    = (entry['idx'] as num?)?.toInt() ?? 0;
    final reason = entry['reason']?.toString() ?? '';
    final item   = itemByIndex[idx];
    if (item != null) results.add(ComboSuggestion(item: item, reason: reason));
  }
  return results;
});

// ── Main widget ─────────────────────────────────────────────
class CartComboSuggestions extends ConsumerWidget {
  const CartComboSuggestions({super.key, required this.storeId});
  final String storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch cart để tính composite key — mỗi khi giỏ thay đổi, key mới → gọi AI mới
    final cartItemIds = ref
        .watch(cartProvider)
        .itemsForStore(storeId)
        .map((i) => i.menuItem.id)
        .toList()
      ..sort();
    final compositeKey = '$storeId|${cartItemIds.join(",")}';
    
    final suggestionsAsync = ref.watch(comboSuggestionsProvider(compositeKey));
    return suggestionsAsync.when(
      loading: () => const _SuggestionLoading(),
    error: (err, _) => Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, size: 16, color: Colors.red.shade600),
              const SizedBox(width: 8),
              Text('AI gợi ý kèm bị lỗi', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.red.shade700, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            err.toString(),
            style: TextStyle(fontSize: 11, color: Colors.red.shade800, fontFamily: 'monospace'),
          ),
        ],
      ),
    ),
      data: (suggestions) {
        if (suggestions.isEmpty) return const SizedBox.shrink();
        return _SuggestionCard(suggestions: suggestions, storeId: storeId);
      },
    );
  }
}

// ── Loading skeleton ─────────────────────────────────────────
class _SuggestionLoading extends StatelessWidget {
  const _SuggestionLoading();
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _kOrange.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kOrange.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(_kOrange),
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'AI đang gợi ý món kèm...',
            style: TextStyle(
              fontSize: 13,
              color: _kOrange,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Suggestion card ──────────────────────────────────────────
class _SuggestionCard extends ConsumerWidget {
  const _SuggestionCard({required this.suggestions, required this.storeId});
  final List<ComboSuggestion> suggestions;
  final String storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [_kOrange, _kAmber],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: const [
                Icon(Icons.auto_awesome, size: 16, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Gợi ý thêm vào giỏ',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...suggestions.map(
            (s) => _SuggestionItemRow(suggestion: s, storeId: storeId),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ── Single suggestion row ────────────────────────────────────
class _SuggestionItemRow extends ConsumerWidget {
  const _SuggestionItemRow({required this.suggestion, required this.storeId});
  final ComboSuggestion suggestion;
  final String storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item         = suggestion.item;
    final qty          = ref.watch(cartProvider.select((c) => c.quantityOf(item.id)));
    final alreadyInCart = qty > 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          // Thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: item.imageUrl != null
                ? CachedNetworkImage(
                    imageUrl: item.imageUrl!,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => const _ThumbPlaceholder(),
                    errorWidget: (_, _, _) => const _ThumbPlaceholder(),
                  )
                : const _ThumbPlaceholder(),
          ),
          const SizedBox(width: 10),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.lightbulb_outline,
                        size: 11, color: Colors.white70),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        suggestion.reason,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _vndFormat.format(item.price),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Action button
          if (alreadyInCart)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '✓ Đã thêm',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            )
          else
            GestureDetector(
              onTap: () => ref.read(cartProvider.notifier).addItem(item, storeId),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '+ Thêm',
                  style: TextStyle(
                    color: _kOrange,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Thumbnail placeholder ────────────────────────────────────
class _ThumbPlaceholder extends StatelessWidget {
  const _ThumbPlaceholder();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.fastfood_rounded, color: Colors.white54, size: 24),
    );
  }
}
