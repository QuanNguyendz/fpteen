import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpteen/core/services/gemini_key_manager.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'dart:convert';

// ── App colors ──────────────────────────────────────────────
const _kOrange = Color(0xFFE85D04);
const _kAmber  = Color(0xFFFFB703);

// ── Provider ────────────────────────────────────────────────
final _nutritionProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String name, String? description})>(
  (ref, args) async {
    final descPart = (args.description != null && args.description!.isNotEmpty)
        ? ', Mô tả: ${args.description}'
        : '';

    final prompt = '''
Bạn là chuyên gia dinh dưỡng. Hãy phân tích món ăn sau:
Tên món: "${args.name}"$descPart

CHỈ TRẢ VỀ JSON ĐÚNG ĐỊNH DẠNG sau (không giải thích thêm):
{
  "calories": <số kcal ước tính, dạng số nguyên>,
  "ingredients": [<danh sách 3-6 nguyên liệu chính, dạng chuỗi>],
  "nutrients": {
    "protein": "<g>",
    "carb": "<g>",
    "fat": "<g>",
    "fiber": "<g>"
  },
  "allergy_warnings": [<danh sách cảnh báo dị ứng nếu có. Trả về mảng rỗng [] nếu không có>],
  "suitability": {
    "weight_loss": <"✅ Phù hợp" hoặc "⚠️ Hạn chế" hoặc "❌ Không phù hợp">,
    "muscle_gain": <"✅ Phù hợp" hoặc "⚠️ Hạn chế" hoặc "❌ Không phù hợp">,
    "healthy": <"✅ Phù hợp" hoặc "⚠️ Hạn chế" hoặc "❌ Không phù hợp">
  }
}
''';

    final config = GenerationConfig(responseMimeType: 'application/json');
    String text = await GeminiKeyManager.instance.callWithRotation<String>(
      generationConfig: config,
      promptBuilder: (m) async {
        final resp = await m.generateContent([Content.text(prompt)]);
        return resp.text?.trim() ?? '';
      },
    );
    if (text.startsWith('```json')) {
      text = text.replaceFirst('```json', '');
      if (text.endsWith('```')) text = text.substring(0, text.length - 3);
    } else if (text.startsWith('```')) {
      text = text.replaceFirst('```', '');
      if (text.endsWith('```')) text = text.substring(0, text.length - 3);
    }
    return jsonDecode(text.trim()) as Map<String, dynamic>;
  },
);

// ── Entry point ─────────────────────────────────────────────
void showNutritionSheet(
  BuildContext context, {
  required String itemName,
  String? description,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _NutritionSheet(itemName: itemName, description: description),
  );
}

// ── Sheet ────────────────────────────────────────────────────
class _NutritionSheet extends ConsumerWidget {
  const _NutritionSheet({required this.itemName, this.description});
  final String itemName;
  final String? description;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (name: itemName, description: description);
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
                            itemName,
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 48, color: Colors.red.shade400),
            const SizedBox(height: 12),
            const Text('Không thể phân tích lúc này',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 12, color: Colors.grey.shade600),
                maxLines: 3),
          ],
        ),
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
    final calories = data['calories'] ?? 0;
    final ingredients = List<String>.from(data['ingredients'] ?? []);
    final nutrients = data['nutrients'] as Map<String, dynamic>? ?? {};
    final allergyWarnings =
        List<String>.from(data['allergy_warnings'] ?? []);
    final suitability =
        data['suitability'] as Map<String, dynamic>? ?? {};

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
