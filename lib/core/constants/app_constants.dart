class AppConstants {
  AppConstants._();

  static const String appName = 'FPTeen';

  // ── Supabase ──────────────────────────────────────────────
  // Replace these with your actual Supabase project values.
  // Go to: Supabase Dashboard → Project Settings → API
  static const String supabaseUrl = 'https://cfsazspmdabmmesydunl.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_ZnvZ8uP_uKbcw4_ngwrmIw_DhEIP7uU';
  
  // ── Groq AI ─────────────────────────────────────────────
  // Cấu hình tương tự với các biến môi trường
  // Xem hướng dẫn: thêm GROQ_KEY_1, GROQ_KEY_2... vào Codemagic.
  static const _k1 = String.fromEnvironment('GROQ_KEY_1');
  static const _k2 = String.fromEnvironment('GROQ_KEY_2');
  static const _k3 = String.fromEnvironment('GROQ_KEY_3');
  static const _k4 = String.fromEnvironment('GROQ_KEY_4');

  static List<String> get groqApiKeys {
    // TẠM ẨN KEY ĐỂ PUSH LÊN GIT AN TOÀN
    // TÍ NỮA BẠN DÁN LẠI 4 KEY VÀO ĐÂY NHÉ:
    final hardcodedKeys = [
      '',
      '',
      '', 
      '', 
    ];

    return [
      _k1, _k2, _k3, _k4,
      ...hardcodedKeys
    ].where((k) => k.trim().length > 15).toSet().toList();
  }

  static String get groqApiKey => groqApiKeys.isNotEmpty ? groqApiKeys.first : '';
 
  static const String groqModel = 'llama-3.3-70b-versatile';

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
