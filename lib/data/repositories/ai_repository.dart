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

      // Giới hạn tối đa 30 món gửi lên AI để tránh lỗi 413 (Request Too Large)
      final limitedMenu = validItems.take(30).toList();
      final menuString = limitedMenu.map((m) {
        final storeName = m['stores']?['name'] ?? '';
        menuMap[m['id'].toString()] = {
           'id': m['id'],
           'name': m['name'],
           'price': m['price'],
           'description': m['description'],
           'image_url': m['image_url'],
           'store_id': m['store_id'],
           'store_name': storeName,
        };
        // Cắt description dài để tiết kiệm token
        final desc = m['description']?.toString() ?? '';
        final shortDesc = desc.length > 40 ? desc.substring(0, 40) : desc;
        return "- ID: ${m['id']}, Tên: ${m['name']}, Quán: $storeName${shortDesc.isNotEmpty ? ', Mô tả: $shortDesc' : ''}";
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
Bạn là một trợ lý ẩm thực thông minh của căng tin trường học (gồm nhiều quán). 
Dưới đây là Menu tổng hợp hiện đang mở bán: 
$menuString

Người dùng này trước đây hay ăn: $historyString.

Hiện tại người dùng mong muốn: "$contextText"

Hãy gợi ý cho người dùng 1 đến 5 món ăn phù hợp nhất. 
BẮT BUỘC TRẢ VỀ DỮ LIỆU JSON LÀ MỘT OBJECT DUY NHẤT chứa mảng các gợi ý:
{
  "recommendations": [
    {
      "id": "ID món ăn",
      "reason": "Lý do gợi ý ngắn gọn"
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
