import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpteen/core/services/groq_key_manager.dart';
import 'package:fpteen/data/models/menu_item_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:convert';
import 'dart:developer';

// ── App colors ──────────────────────────────────────────────
const _kOrange = Color(0xFFE85D04);
const _kAmber  = Color(0xFFFFB703);

// ── Provider ────────────────────────────────────────────────
// Key là String (itemId) thay vì MenuItemModel để Riverpod cache đúng.
// MenuItemModel không implement == và hashCode nên Riverpod luôn coi là object khác.
final _nutritionProvider = FutureProvider.family<Map<String, dynamic>, ({String id, String name, String? description, Map<String, dynamic>? nutritionInfo})>(
  (ref, args) async {
    // Nếu đã có sẵn từ DB -> trả về ngay, KHÔNG gọi AI
    if (args.nutritionInfo != null) {
      return args.nutritionInfo!;
    }

    final descPart = (args.description != null && args.description!.isNotEmpty)
        ? ', Mô tả: ${args.description}'
        : '';

    final prompt = '''
Bạn là chuyên gia dinh dưỡng của Việt Nam. Xin hãy phân tích món ăn sau dựa trên khẩu phần 1 người ăn bình thường (chuẩn Việt Nam) và trả về nội dung dưới định dạng JSON:
Tên món: "${args.name}"$descPart

Quy tắc ước tính calo (chuẩn khẩu phần 1 người):
- Cân nhắc kĩ: Cơm/Mì/Cháo/Phở/Bún (khoảng 400-600 kcal tuỳ thịt)
- Gà rán/Pizza (khoảng 250-400 kcal/phần)
- Trà sữa/trà đào/trà trái cây (size M khoảng 200-350 kcal)
- Đồ ăn vặt nhỏ (khô gà, khoai mỡ, cá viên chiên 1 xiên) khoảng 100-250 kcal.

Quy tắc cảnh báo dị ứng:
CHỈ ghi các nhóm dị ứng cực kỳ rõ ràng dựa vào nguyên liệu (VD: "Sữa", "Đậu phộng", "Hải sản", "Đậu nành", "Gluten/Bột mì", "Trứng"). NẾU KHÔNG CÓ THÌ BẮT BUỘC TRẢ VỀ MẢNG RỖNG []. Không bịa ra cảnh báo vô lý.

CHỈ TRẢ VỀ JSON (không giải thích thêm):
{
  "calories": <số kcal ước tính, số nguyên>,
  "ingredients": [<3-5 nguyên liệu chính>],
  "nutrients": {
    "protein": "<g>",
    "carb": "<g>",
    "fat": "<g>",
    "fiber": "<g>"
  },
  "allergy_warnings": [<cảnh báo dị ứng, [] nếu không có>],
  "suitability": {
    "weight_loss": "<✅ Phù hợp | ⚠️ Hạn chế | ❌ Không phù hợp>",
    "muscle_gain": "<✅ Phù hợp | ⚠️ Hạn chế | ❌ Không phù hợp>",
    "healthy": "<✅ Phù hợp | ⚠️ Hạn chế | ❌ Không phù hợp>"
  }
}
''';

    final String text = await GroqKeyManager.instance.callWithRotation(
      prompt: prompt,
      isJsonResponse: true,
    );
    
    final resultMap = jsonDecode(text.trim()) as Map<String, dynamic>;

    try {
      await Supabase.instance.client.rpc(
        'save_menu_item_nutrition',
        params: {
          'p_item_id': args.id,
          'p_nutrition': resultMap,
        },
      );
      log('Đã lưu nutrition cho ${args.name} vào máy chủ', name: 'AI_CACHE');
    } catch (e) {
      log('Lỗi không thể lưu DB Cache AI cho item ${args.id}: $e');
    }

    return resultMap;
  },
);

// ── Entry point ─────────────────────────────────────────────
void showNutritionSheet(
  BuildContext context, {
  required MenuItemModel item,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _NutritionSheet(item: item),
  );
}

// ── Sheet ────────────────────────────────────────────────────
class _NutritionSheet extends ConsumerWidget {
  const _NutritionSheet({required this.item});
  final MenuItemModel item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (
      id: item.id,
      name: item.name,
      description: item.description,
      nutritionInfo: item.nutritionInfo,
    );
    final nutritionAsync = ref.watch(_nutritionProvider(args));

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (_, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_kOrange, _kAmber],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.local_dining_rounded,
                          color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Phân tích dinh dưỡng AI',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: _kOrange,
                            ),
                          ),
                          Text(
                            item.name,
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close, color: Colors.grey.shade500),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content
              Expanded(
                child: nutritionAsync.when(
                  loading: () => const _LoadingState(),
                  error: (e, _) => _ErrorState(message: e.toString()),
                  data: (data) => _NutritionBody(
                    data: data,
                    scrollCtrl: scrollCtrl,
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

// ── Loading ──────────────────────────────────────────────────
class _LoadingState extends StatelessWidget {
  const _LoadingState();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _kOrange.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(_kOrange),
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 16),
          const Text('AI đang phân tích món ăn...',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 6),
          Text('Vui lòng chờ trong giây lát',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
        ],
      ),
    );
  }
}

// ── Error ────────────────────────────────────────────────────
class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 20),
          Icon(Icons.error_outline_rounded,
              size: 48, color: Colors.red.shade400),
          const SizedBox(height: 12),
          const Text('Không thể phân tích lúc này',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: SelectableText(
              message,
              style: TextStyle(fontSize: 11, color: Colors.red.shade800, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Body ─────────────────────────────────────────────────────
class _NutritionBody extends StatelessWidget {
  const _NutritionBody({required this.data, required this.scrollCtrl});
  final Map<String, dynamic> data;
  final ScrollController scrollCtrl;

  @override
  Widget build(BuildContext context) {
    final calories = (data['calories'] is num) ? (data['calories'] as num).toInt() : (int.tryParse(data['calories']?.toString() ?? '') ?? 0);
    
    // An toàn parse ingredients
    List<String> ingredients = [];
    if (data['ingredients'] is List) {
      ingredients = (data['ingredients'] as List).map((e) => e.toString()).toList();
    } else if (data['ingredients'] is String) {
      ingredients = [data['ingredients'].toString()];
    }

    // An toàn parse nutrients
    Map<String, dynamic> nutrients = {};
    if (data['nutrients'] is Map) {
      nutrients = Map<String, dynamic>.from(data['nutrients'] as Map);
    }

    // An toàn parse allergy
    List<String> allergyWarnings = [];
    if (data['allergy_warnings'] is List) {
      allergyWarnings = (data['allergy_warnings'] as List).map((e) => e.toString()).toList();
    } else if (data['allergy_warnings'] is String) {
      allergyWarnings = [data['allergy_warnings'].toString()];
    }

    // An toàn parse suitability
    Map<String, dynamic> suitability = {};
    if (data['suitability'] is Map) {
      suitability = Map<String, dynamic>.from(data['suitability'] as Map);
    }

    return SingleChildScrollView(
      controller: scrollCtrl,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Calories hero ──────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_kOrange, _kAmber],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  '$calories',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
                const Text(
                  'kcal / khẩu phần',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Macros ─────────────────────────────────────────
          Row(
            children: [
              _MacroChip(
                label: 'Protein',
                value: nutrients['protein'] ?? '—',
                color: _kOrange,
                icon: Icons.fitness_center_rounded,
              ),
              const SizedBox(width: 8),
              _MacroChip(
                label: 'Carb',
                value: nutrients['carb'] ?? '—',
                color: const Color(0xFFFFB703),
                icon: Icons.grain_rounded,
              ),
              const SizedBox(width: 8),
              _MacroChip(
                label: 'Fat',
                value: nutrients['fat'] ?? '—',
                color: const Color(0xFFFF6584),
                icon: Icons.water_drop_rounded,
              ),
              const SizedBox(width: 8),
              _MacroChip(
                label: 'Fiber',
                value: nutrients['fiber'] ?? '—',
                color: const Color(0xFF00C9A7),
                icon: Icons.eco_rounded,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Ingredients ────────────────────────────────────
          if (ingredients.isNotEmpty) ...[
            _SectionTitle(
                title: 'Thành phần chính',
                icon: Icons.restaurant_menu_rounded),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ingredients
                  .map((ing) => Chip(
                        label: Text(
                          ing,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        backgroundColor: _kOrange.withValues(alpha: 0.07),
                        side: BorderSide(
                            color: _kOrange.withValues(alpha: 0.25)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 0),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 20),
          ],

          // ── Allergy warnings ───────────────────────────────
          if (allergyWarnings.isNotEmpty) ...[
            _SectionTitle(
                title: 'Cảnh báo dị ứng',
                icon: Icons.warning_amber_rounded,
                color: Colors.orange),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: allergyWarnings
                    .map((w) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              const Text('⚠️',
                                  style: TextStyle(fontSize: 13)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(w,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.orange.shade800,
                                        fontWeight: FontWeight.w500)),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // ── Suitability ────────────────────────────────────
          _SectionTitle(
              title: 'Mức độ phù hợp',
              icon: Icons.people_alt_rounded),
          const SizedBox(height: 10),
          _SuitabilityRow(
              label: 'Người giảm cân',
              value: suitability['weight_loss'] ?? '—',
              icon: '⚖️'),
          const SizedBox(height: 8),
          _SuitabilityRow(
              label: 'Người tăng cơ',
              value: suitability['muscle_gain'] ?? '—',
              icon: '💪'),
          const SizedBox(height: 8),
          _SuitabilityRow(
              label: 'Ăn healthy',
              value: suitability['healthy'] ?? '—',
              icon: '🥗'),

          const SizedBox(height: 20),
          // Disclaimer
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Số liệu dinh dưỡng là ước tính dựa trên thông tin món ăn. Có thể sai lệch tuỳ cách chế biến.',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                        height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Section title ────────────────────────────────────────────
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.icon,
    this.color = _kOrange,
  });
  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Text(title,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.grey.shade800)),
      ],
    );
  }
}

// ── Macro chip ───────────────────────────────────────────────
class _MacroChip extends StatelessWidget {
  const _MacroChip({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 13, color: color)),
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

// ── Suitability row ──────────────────────────────────────────
class _SuitabilityRow extends StatelessWidget {
  const _SuitabilityRow({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final String icon;

  @override
  Widget build(BuildContext context) {
    Color bgColor = Colors.grey.shade100;
    if (value.contains('✅')) bgColor = Colors.green.shade50;
    if (value.contains('⚠️')) bgColor = Colors.orange.shade50;
    if (value.contains('❌')) bgColor = Colors.red.shade50;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          Text(value,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
