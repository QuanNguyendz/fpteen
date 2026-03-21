import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';

const keys = [
  'AIzaSyAqxjrEitU01XfyVeUB2Nuqx8H1hzu3uyk',
  'AIzaSyAQpFnmGxxi9uW71PMrBMob-U1bWeFfaBI',
  'AIzaSyA1x8NAZxDUln1NYvinhLvt6F6Eyt4YMRw',
];

void main() async {
  print('=== Test Gemini API Keys ===\n');

  for (var i = 0; i < keys.length; i++) {
    final key = keys[i];
    final shortKey = '...${key.substring(key.length - 8)}';
    stdout.write('Key ${i + 1} ($shortKey): ');

    try {
      final model = GenerativeModel(model: 'gemini-2.5-flash', apiKey: key);
      final resp = await model
          .generateContent([Content.text('Reply with one word: OK')])
          .timeout(const Duration(seconds: 20));
      final text = resp.text?.trim() ?? '';
      print('✅  HOẠT ĐỘNG — "$text"');
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('429') ||
          msg.contains('quota') ||
          msg.toLowerCase().contains('resource_exhausted')) {
        print('⚠️  HẾT QUOTA / RATE LIMIT');
      } else if (msg.contains('API_KEY_INVALID') ||
          msg.contains('403') ||
          msg.toLowerCase().contains('invalid')) {
        print('❌  KEY KHÔNG HỢP LỆ');
      } else {
        print('❌  LỖI: $msg');
      }
    }
  }

  print('\n=== Xong ===');
  exit(0);
}
