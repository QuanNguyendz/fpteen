import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpteen/core/constants/app_constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fpteen/core/router/app_router.dart';
import 'package:fpteen/core/theme/app_theme.dart';

// BẮT BUỘC: Hàm chạy ngầm phải đặt CẤP CAO NHẤT (Ngoài class, trước hàm main)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Đảm bảo Firebase được khởi tạo trước khi xử lý tin nhắn ngầm
  await Firebase.initializeApp();
  debugPrint("🔥 [FCM BACKGROUND] Đã nhận tin nhắn chạy ngầm: ${message.messageId}");
  debugPrint("🔥 [FCM BACKGROUND] Title: ${message.notification?.title}");
  
  // Dành riêng cho Android: Báo lỗi nếu điện thoại của bạn chặn hiển thị
  debugPrint("🔥 [FCM BACKGROUND TEST] Nếu dòng này in ra mà đt ảo của bạn KHÔNG RUNG/KHÔNG HIỆN BANNER, thì 100% là do bạn chưa cấp Quyền cấp hệ thống (System Notification Permission) trong Cài đặt của máy ảo, hoặc máy ảo bị DND (Do Not Disturb)!");
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    
    // Đăng ký bắt Thông báo lúc Tắt app / Chạy ngầm
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
    debug: false,
  );

  runApp(
    const ProviderScope(
      child: FPTeenApp(),
    ),
  );
}

class FPTeenApp extends ConsumerWidget {
  const FPTeenApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: AppConstants.appName,
      theme: AppTheme.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}


