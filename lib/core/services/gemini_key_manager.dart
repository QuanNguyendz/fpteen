import 'dart:developer';
import 'package:fpteen/core/constants/app_constants.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

/// Singleton quản lý và xoay vòng Gemini API key tự động.
/// Có cooldown per-key để tránh retry ngay sau khi bị rate limit.
class GeminiKeyManager {
  GeminiKeyManager._();
  static final GeminiKeyManager instance = GeminiKeyManager._();

  List<String> get _keys => AppConstants.geminiApiKeys;

  // Thời điểm mỗi key bị rate limit lần cuối
  final Map<String, DateTime> _rateLimitedAt = {};

  // Trỏ tới vị trí key tiếp theo (để xoay vòng thực sự thay vì luôn bắt đầu từ 0)
  int _currentIndex = 0;

  // Thời gian chờ trước khi thử lại key bị rate limit (giây)
  static const _cooldownSeconds = 10;

  // Thời gian chờ giữa 2 lần retry (ms)
  static const _retryDelayMs = 1000;

  bool _isInCooldown(String key) {
    final t = _rateLimitedAt[key];
    if (t == null) return false;
    return DateTime.now().difference(t).inSeconds < _cooldownSeconds;
  }

  /// Gọi Gemini với tự động xoay key khi gặp bất kỳ lỗi nào.
  /// Key đang trong cooldown sẽ bị bỏ qua và thử sau.
  Future<T> callWithRotation<T>({
    required Future<T> Function(GenerativeModel model) promptBuilder,
    String model = 'gemini-2.5-flash',
    GenerationConfig? generationConfig,
  }) async {
    final keys = _keys;
    if (keys.isEmpty) throw Exception('Không tìm thấy Gemini API Key');
    Object? lastError;

    // Thử 2 vòng: vòng 1 bỏ qua key đang cooldown, vòng 2 thử tất cả
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < keys.length; i++) {
        final keyIndex = (_currentIndex + i) % keys.length;
        final key = keys[keyIndex];
        
        // Vòng 1: bỏ qua key đang cooldown
        if (pass == 0 && _isInCooldown(key)) continue;

        final shortKey = '...${key.substring(key.length - 8)}';

        try {
          final m = GenerativeModel(
            model: model,
            apiKey: key,
            generationConfig: generationConfig,
          );
          final result = await promptBuilder(m);
          log('[GeminiKeyManager] Key $shortKey ✅ thành công', name: 'Gemini');
          // Xoá cooldown nếu có
          _rateLimitedAt.remove(key);
          // Cập nhật vị trí bắt đầu cho lần gọi MỚI tiếp theo
          _currentIndex = (keyIndex + 1) % keys.length;
          return result;
        } catch (e) {
          lastError = e;
          final errLower = e.toString().toLowerCase();
          final isRateLimit = errLower.contains('429') ||
              errLower.contains('quota') ||
              errLower.contains('exhausted') ||
              errLower.contains('rate');
              
          final isBadRequest = errLower.contains('400') ||
              errLower.contains('invalid argument');

          if (isRateLimit) {
            _rateLimitedAt[key] = DateTime.now();
            log('[GeminiKeyManager] Key $shortKey ❌ RATE LIMIT (cooldown ${_cooldownSeconds}s)', name: 'Gemini');
          } else if (isBadRequest) {
            log('[GeminiKeyManager] Key $shortKey ❌ LỖI DỮ LIỆU ĐẦU VÀO (Không retry): $e', name: 'Gemini');
            // Nếu lỗi do format JSON hoặc input từ client sai, KHÔNG ĐƯỢC RETRY.
            // Việc rotate sang key khác với cùng input sai sẽ chỉ thiêu rụi Quota của 8 keys!
            throw e;
          } else {
            log('[GeminiKeyManager] Key $shortKey ❌ LỖI: $e', name: 'Gemini');
          }

          // Delay trước khi thử key tiếp theo
          if (i < keys.length - 1) {
            log('[GeminiKeyManager] Chuyển sang key tiếp theo (${i + 2}/${keys.length})...', name: 'Gemini');
            await Future.delayed(const Duration(milliseconds: _retryDelayMs));
          }
        }
      }

      // Nếu vòng 1 không có key nào available, đợi rồi thử lại vòng 2
      if (pass == 0) {
        log('[GeminiKeyManager] Tất cả key đang cooldown, đợi ${_cooldownSeconds}s...', name: 'Gemini');
        await Future.delayed(const Duration(seconds: _cooldownSeconds));
      }
    }

    throw lastError ??
        Exception('Tất cả Gemini API key đều thất bại. Vui lòng thử lại sau.');
  }
}
