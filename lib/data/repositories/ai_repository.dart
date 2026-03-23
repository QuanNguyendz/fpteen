import 'dart:convert';
import 'package:fpteen/core/errors/app_exception.dart';
import 'package:fpteen/core/services/groq_key_manager.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiRepository {
  AiRepository(this._supabase);

  final SupabaseClient _supabase;
  final _ai = GroqKeyManager.instance;

  /// Phân tích và gọi AI trả về JSON danh sách món ăn đầy đủ chi tiết
  Future<List<Map<String, dynamic>>> getFoodRecommendation({
    required String customerId,
    required String contextText,
  }) async {
    try {
      final menuData = await _supabase
          .from('menu_items')
          .select('id, name, price, description, store_id, image_url, stores(name, is_active)')
          .eq('is_available', true);
          
      final List<dynamic> menuList = menuData as List<dynamic>;
      final Map<String, Map<String, dynamic>> menuMap = {};
      
      // Lọc bỏ các món ăn rác/test (không có cửa hàng) 
      // VÀ phải thuộc về cửa hàng đang hoạt động (is_active = true)
      final validItems = menuList.where((m) {
        final store = m['stores'];
        if (store == null) return false;
        
        final storeName = store['name'];
        final isActive = store['is_active'] == true;
        
        return isActive && storeName != null && storeName.toString().trim().isNotEmpty;
      }).toList();

      // Lọc trước bằng từ khóa đễ đảm bảo AI nhận được những món CHẮC CHẮN liên quan
      final textLower = contextText.toLowerCase();
      
      // Stop words tiếng việt thường gặp
      final stopWords = {'thèm', 'muốn', 'ăn', 'uống', 'đồ', 'món', 'cho', 'tôi', 'có', 'không', 'gì', 'đó', 'một', 'cái', 'ly', 'tô', 'bát', 'dĩa', 'đĩa', 'phần', 'suất', 'thử', 'tìm', 'thấy'};
      
      final extendedWords = <String>{};
      final words = textLower.split(RegExp(r'[\s,\.]+'))
          .where((w) => w.length > 2 && !stopWords.contains(w));
      extendedWords.addAll(words);

      // Thêm nhóm keyword logic
      if (textLower.contains('tỉnh táo') || textLower.contains('buồn ngủ') || textLower.contains('mệt mỏi')) {
         extendedWords.addAll(['cà phê', 'cafe', 'coffee', 'trà', 'cay', 'tỏi', 'bò húc', 'redbull', 'sting']);
      }
      if (textLower.contains('nóng') || textLower.contains('khát') || textLower.contains('giải nhiệt') || textLower.contains('mát')) {
         extendedWords.addAll(['ép', 'trà', 'đá', 'chua', 'chanh', 'sinh tố', 'khát', 'mát', 'sữa chua', 'thạch']);
      }
      if (textLower.contains('no') || textLower.contains('đói')) {
         extendedWords.addAll(['cơm', 'bún', 'phở', 'bánh mì', 'xôi', 'mì', 'thịt', 'bò', 'gà']);
      }
      if (textLower.contains('nhẹ bụng') || textLower.contains('giảm cân') || textLower.contains('thanh đạm')) {
         extendedWords.addAll(['salad', 'rau', 'luộc', 'canh', 'trái cây', 'chay']);
      }

      // Sắp xếp ngẫu nhiên làm nền
      validItems.shuffle();
      
      // Tính điểm mỗi món ăn dựa trên khớp từ khóa
      for (var m in validItems) {
         final name = (m['name']?.toString().toLowerCase() ?? '');
         final desc = (m['description']?.toString().toLowerCase() ?? '');
         
         int score = 0;
         for (var w in extendedWords) {
            if (name.contains(w)) score += 3;
            if (desc.contains(w)) score += 1;
         }
         
         // Fix cứng các vị giác quan trọng
         if (textLower.contains('chua') && (name.contains('chua') || name.contains('chanh') || name.contains('me') || desc.contains('chua'))) score += 5;
         if (textLower.contains('cay') && (name.contains('cay') || name.contains('ớt') || desc.contains('cay'))) score += 5;
         if (textLower.contains('ngọt') && (name.contains('ngọt') || name.contains('sữa') || name.contains('đường') || desc.contains('ngọt'))) score += 3;
         if (textLower.contains('mặn') && (name.contains('mặn') || desc.contains('mặn'))) score += 5;

         // Lưu tạm điểm
         m['temp_score'] = score;
      }

      // Sắp xếp món điểm cao lên trước (cao -> thấp)
      validItems.sort((a, b) => (b['temp_score'] as int).compareTo(a['temp_score'] as int));

      // Lấy 80 món đứng đầu (nếu điểm ngang nhau thì randomize do đã shuffle phía trên)
      final selectedItems = validItems.take(80).toList();

      // Sắp xếp lại theo tên quán để danh sách gọn gàng khi đưa cho AI đọc
      selectedItems.sort((a, b) => (a['stores']?['name'] ?? '').compareTo(b['stores']?['name'] ?? ''));

      final menuString = selectedItems.map((m) {
        final storeName = m['stores']?['name'] ?? '';
        String desc = m['description']?.toString().replaceAll('\n', ' ').trim() ?? '';
        if (desc.length > 80) desc = '${desc.substring(0, 77)}...';

        menuMap[m['id'].toString()] = {
           'id': m['id'],
           'name': m['name'],
           'price': m['price'],
           'description': m['description'],
           'image_url': m['image_url'],
           'store_id': m['store_id'],
           'store_name': storeName,
        };
        
        final descStr = desc.isNotEmpty ? " | Mô tả: $desc" : "";
        return "- [${m['id']}] Quán: $storeName | Món: ${m['name']}$descStr";
      }).join('\n');

      final orderData = await _supabase
          .from('orders')
          .select('order_items(menu_items(name))')
          .eq('customer_id', customerId)
          .order('created_at', ascending: false)
          .limit(10);

      final List<String> historyItems = [];
      for (var order in (orderData as List)) {
        final items = order['order_items'] as List;
        for (var item in items) {
          final menuItemName = item['menu_items']?['name'];
          if (menuItemName != null) {
            historyItems.add(menuItemName.toString());
          }
        }
      }
      
      final historyString = historyItems.isEmpty 
          ? "Người dùng mới, chưa từng đặt hàng." 
          : historyItems.toSet().join(', ');

      final prompt = '''
Bạn là AI chuyên gia gợi ý ẩm thực của hệ thống căn tin trường học.
Nhiệm vụ của bạn là đọc kỹ 【YÊU CẦU CỦA NGƯỜI DÙNG】 và chỉ chọn ra những món ăn PHÙ HỢP NHẤT từ 【DANH MỤC MÓN ĂN HIỆN CÓ】.

=== DANH MỤC MÓN ĂN HIỆN CÓ ===
$menuString

=== LỊCH SỬ ĐẶT MÓN CỦA NGƯỜI DÙNG ===
$historyString

=== YÊU CẦU CỦA NGƯỜI DÙNG ===
"$contextText"

=== QUY TẮC PHÂN TÍCH (BẮT BUỘC TUÂN THỦ) ===
1. NGHIÊM CẤM TỰ BỊA MÓN ĂN: Chỉ được phép gợi ý các món có chính xác ID trong DANH MỤC MÓN ĂN HIỆN CÓ ở trên.
2. NẾU KHÔNG CÓ MÓN NÀO PHÙ HỢP (ví dụ người dùng đòi "ăn lẩu" mà không có lẩu, đòi "cay" mà quán không bán món có vị cay), HÃY TRẢ VỀ DANH SÁCH RỖNG []. Trả về danh sách rỗng TỐT HƠN là gợi ý một món không liên quan.
3. PHÂN TÍCH LÝ DO VÀ TRẠNG THÁI:
   - Các từ khóa liên quan vị giác (chua, cay, mặn, ngọt...): Chỉ chọn món mà tên/mô tả thực sự có các vị này.
   - Thể loại (cơm, bún, bánh, đồ uống, ăn nhẹ...): Phải chọn đúng thể loại.
   - Trạng thái cơ thể/Cảm xúc: 
     + Buồn ngủ, mệt mỏi → Chứa caffeine (cà phê, trà) hoặc cay nồng.
     + Nóng trong, khát → Giải nhiệt (nước ép, trái cây, trà đá, bạc hà, thanh mát).
     + Đói/Muốn no nhiều → Chứa nhiều tinh bột, đạm (cơm, bún mềm, thịt, no lâu).
     + Nhẹ bụng/Giảm cân → Ít dầu mỡ, salad, luộc, thanh đạm.
4. Mỗi món chọn ra phải kèm lý do RÕ RÀNG, CHÍNH XÁC giải thích tại sao đáp ứng được yêu cầu của người dùng.

BẮT BUỘC TRẢ VỀ JSON HỢP LỆ VỚI CẤU TRÚC SAU (không chứa markdown code block nếu không cần thiết):
{
  "recommendations": [
    {
      "id": "ID món ăn (copy chính xác từ danh sách)",
      "reason": "Giải thích chi tiết, thuyết phục tại sao món này cực kỳ phù hợp dựa trên mô tả hoặc tên món..."
    }
  ]
}
''';

      final String textResponse = await _ai.callWithRotation(
        prompt: prompt,
        isJsonResponse: true,
      );

      // Groq đôi khi bọc mảng trong object {'recommendations': [...]}
      // hoặc trả thẳng mảng [...]. Xử lý cả 2 trường hợp.
      final dynamic rawDecoded = jsonDecode(textResponse);
      final List<dynamic> decoded;
      if (rawDecoded is List) {
        decoded = rawDecoded;
      } else if (rawDecoded is Map) {
        // Lấy giá trị đầu tiên trong map mà là List
        final firstList = rawDecoded.values.firstWhere(
          (v) => v is List,
          orElse: () => <dynamic>[],
        ) as List<dynamic>;
        decoded = firstList;
      } else {
        decoded = [];
      }
      final List<Map<String, dynamic>> finalResults = [];
      
      for (var aiItem in decoded) {
        final String id = aiItem['id'].toString();
        final String reason = aiItem['reason'].toString();
        
        if (menuMap.containsKey(id)) {
           final Map<String, dynamic> fullDict = Map.from(menuMap[id]!);
           fullDict['reason'] = reason;
           finalResults.add(fullDict);
        }
      }
      
      return finalResults;

    } catch (e) {
      throw AppException("Lỗi AI: $e");
    }
  }

  /// Phân tích dinh dưỡng của một món ăn dựa trên tên + mô tả
  Future<Map<String, dynamic>> analyzeNutrition({
    required String itemName,
    String? description,
  }) async {
    final descPart = (description != null && description.isNotEmpty)
        ? ', Mô tả: $description'
        : '';

    final prompt = '''
Bạn là chuyên gia dinh dưỡng. Hãy phân tích món ăn sau:
Tên món: "$itemName"$descPart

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
  "allergy_warnings": [<danh sách cảnh báo dị ứng nếu có, ví dụ: "Chứa đậu phộng", "Chứa gluten">],
  "suitability": {
    "weight_loss": <"✅ Phù hợp" hoặc "⚠️ Hạn chế" hoặc "❌ Không phù hợp">,
    "muscle_gain": <"✅ Phù hợp" hoặc "⚠️ Hạn chế" hoặc "❌ Không phù hợp">,
    "healthy": <"✅ Phù hợp" hoặc "⚠️ Hạn chế" hoặc "❌ Không phù hợp">
  }
}
''';

    try {
      final String textResponse = await _ai.callWithRotation(
        prompt: prompt,
        isJsonResponse: true,
      );

      final decoded = jsonDecode(textResponse.trim()) as Map<String, dynamic>;
      return decoded;
    } catch (e) {
      throw AppException("Lỗi phân tích dinh dưỡng: $e");
    }
  }

}
