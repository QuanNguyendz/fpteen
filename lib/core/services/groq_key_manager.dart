import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:fpteen/core/constants/app_constants.dart';

/// Singleton quản lý và xoay vòng Groq API key tự động.
/// Có cooldown per-key để tránh retry ngay sau khi bị rate limit.
class GroqKeyManager {
  GroqKeyManager._() {
    _dio.options.baseUrl = 'https://api.groq.com/openai/v1/chat/completions';
    _dio.options.connectTimeout = const Duration(seconds: 10);
    _dio.options.receiveTimeout = const Duration(seconds: 30);
  }

  static final GroqKeyManager instance = GroqKeyManager._();
  final Dio _dio = Dio();

  List<String> get _keys => AppConstants.groqApiKeys;

  // Thời điểm mỗi key bị rate limit lần cuối
  final Map<String, DateTime> _rateLimitedAt = {};
  
  // Thời điểm mỗi key hết Quota
  final Map<String, DateTime> _quotaExhaustedAt = {};

  int _currentIndex = 0;

  static const _cooldownSeconds = 10;
  static const _retryDelayMs = 1000;

  /// Gọi Groq API với tự động xoay key khi gặp bất kỳ lỗi nào.
  Future<String> callWithRotation({
    required String prompt,
    String model = 'llama-3.1-8b-instant',
    bool isJsonResponse = false,
  }) async {
    final keys = _keys;
    if (keys.isEmpty) throw Exception('Không tìm thấy Groq API Key');
    Object? lastError;

    int availableKeysForRateLimit = 0;

    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < keys.length; i++) {
        final keyIndex = (_currentIndex + i) % keys.length;
        final key = keys[keyIndex];
        
        // Bỏ qua vĩnh viễn trong 24h nếu key đã hết Quota ngày
        final quotaT = _quotaExhaustedAt[key];
        if (quotaT != null && DateTime.now().difference(quotaT).inHours < 24) {
           continue; 
        }

        if (pass == 0) availableKeysForRateLimit++;

        // Vòng 1: bỏ qua key đang cooldown (Rate Limit)
        final rateT = _rateLimitedAt[key];
        if (pass == 0 && rateT != null && DateTime.now().difference(rateT).inSeconds < _cooldownSeconds) {
           continue;
        }

        final shortKey = '...${key.substring(key.length - 8)}';

        try {
          final data = {
            "model": model,
            "messages": [
              {"role": "user", "content": prompt}
            ],
          };
          
          if (isJsonResponse) {
            data["response_format"] = {"type": "json_object"};
          }

          final response = await _dio.post(
            '',
            data: data,
            options: Options(
              headers: {
                "Authorization": "Bearer $key",
                "Content-Type": "application/json",
              },
            ),
          );

          log('[GroqKeyManager] Key $shortKey ✅ thành công', name: 'Groq');
          _rateLimitedAt.remove(key);
          _currentIndex = (keyIndex + 1) % keys.length;
          
          return response.data['choices'][0]['message']['content'].toString();
          
        } on DioException catch (e) {
          lastError = e;
          final statusCode = e.response?.statusCode;
          final errBody = e.response?.data?.toString().toLowerCase() ?? '';
          
          final isQuotaExhausted = statusCode == 429 && (errBody.contains('quota') || errBody.contains('exhausted') || errBody.contains('balance'));
          final isRateLimit = statusCode == 429 && !isQuotaExhausted;
          final isBadRequest = statusCode == 400 || statusCode == 422;

          if (isQuotaExhausted) {
            _quotaExhaustedAt[key] = DateTime.now();
            log('[GroqKeyManager] Key $shortKey ❌ QUOTA EXHAUSTED (Block 24h)', name: 'Groq');
          } else if (isRateLimit) {
            _rateLimitedAt[key] = DateTime.now();
            log('[GroqKeyManager] Key $shortKey ❌ RATE LIMIT (cooldown ${_cooldownSeconds}s)', name: 'Groq');
          } else if (isBadRequest) {
            log('[GroqKeyManager] Key $shortKey ❌ LỖI DỮ LIỆU ĐẦU VÀO: $errBody', name: 'Groq');
            throw Exception('Lỗi API đầu vào: $errBody');
          } else {
            log('[GroqKeyManager] Key $shortKey ❌ LỖI KHÁC: $e', name: 'Groq');
          }

          if (i < keys.length - 1 && !isQuotaExhausted) {
             await Future.delayed(const Duration(milliseconds: _retryDelayMs));
          }
        } catch (e) {
             log('[GroqKeyManager] Key $shortKey ❌ UNKNOWN ERROR: $e', name: 'Groq');
             lastError = e;
        }
      }

      if (pass == 0 && availableKeysForRateLimit == 0) {
        log('[GroqKeyManager] TẤT CẢ key đã cạn kiệt Quota ngày. Dừng request.', name: 'Groq');
        break;
      }

      if (pass == 0) {
        log('[GroqKeyManager] Đợi ${_cooldownSeconds}s trước vòng thử lại (Vòng 2)...', name: 'Groq');
        await Future.delayed(const Duration(seconds: _cooldownSeconds));
      }
    }

    throw lastError ?? Exception('Tất cả Groq API key đều thất bại. Vui lòng thử lại sau.');
  }
}
