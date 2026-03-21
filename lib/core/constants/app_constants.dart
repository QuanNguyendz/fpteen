class AppConstants {
  AppConstants._();

  static const String appName = 'FPTeen';

  // ── Supabase ──────────────────────────────────────────────
  // Replace these with your actual Supabase project values.
  // Go to: Supabase Dashboard → Project Settings → API
  static const String supabaseUrl = 'https://cfsazspmdabmmesydunl.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_ZnvZ8uP_uKbcw4_ngwrmIw_DhEIP7uU';
  
  // ── Gemini AI ─────────────────────────────────────────────
  // Keys được truyền qua --dart-define khi build.
  // KHÔNG đặt key thật trực tiếp ở đây — dùng Codemagic Environment Variables.
  // Xem hướng dẫn: thêm GEMINI_KEY_1, GEMINI_KEY_2, GEMINI_KEY_3 vào Codemagic.
  static const _k1 = String.fromEnvironment('GEMINI_KEY_1');
  static const _k2 = String.fromEnvironment('GEMINI_KEY_2');
  static const _k3 = String.fromEnvironment('GEMINI_KEY_3');
  static const _k4 = String.fromEnvironment('GEMINI_KEY_4');
  static const _k5 = String.fromEnvironment('GEMINI_KEY_5');
  static const _k6 = String.fromEnvironment('GEMINI_KEY_6');
  static const _k7 = String.fromEnvironment('GEMINI_KEY_7');
  static const _k8 = String.fromEnvironment('GEMINI_KEY_8');

  static List<String> get geminiApiKeys => [_k1, _k2, _k3, _k4, _k5, _k6, _k7, _k8]
      .where((k) => k.isNotEmpty)
      .toList();

  /// Giữ lại để tương thích với code cũ — trỏ tới key đầu tiên.  
  static String get geminiApiKey => geminiApiKeys.isNotEmpty ? geminiApiKeys.first : '';

  // ── Payment ───────────────────────────────────────────────
  // The WebView intercepts navigation to this URL pattern to detect payment completion.
  // This must match the redirect URL set in the payment-webhook Edge Function.
  static const String paymentCallbackHost = 'fpteen.app';
  static const String paymentCallbackPath = '/payment/callback';

  // ── Order status ──────────────────────────────────────────
  static const int paymentTimeoutMinutes = 15;
  static const String statusPending = 'pending';
  static const String statusPaid = 'paid';
  static const String statusConfirmed = 'confirmed';
  static const String statusCancelled = 'cancelled';

  // ── User roles ────────────────────────────────────────────
  static const String roleAdmin = 'admin';
  static const String roleStoreOwner = 'store_owner';
  static const String roleCustomer = 'customer';

  // ── Payment methods ───────────────────────────────────────
  static const String gatewayVnpay = 'vnpay';
  static const String gatewayMomo = 'momo';
  static const String gatewayZalopay = 'zalopay';
  /// Chỉ dùng trong debug — bỏ qua thanh toán thật, đánh dấu paid luôn.
  static const String gatewayTest = 'test';

  static const String googleWebClientId = '1001949644556-2lbr7i544mmrmctt0kb3jds97ub5jsnq.apps.googleusercontent.com';
}


