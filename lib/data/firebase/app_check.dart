import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Chave do site do Fraud Defense (reCAPTCHA Enterprise), chave "Calcio
/// Firenze Web" do projeto calcio-firenze. É pública: aparece no próprio site.
/// Pode ser trocada no build com `--dart-define=RECAPTCHA_SITE_KEY=...`.
const _chaveRecaptcha = String.fromEnvironment(
  'RECAPTCHA_SITE_KEY',
  defaultValue: '6LdNjUYuAAAAAC6Cl7nyQXf7DPqaBD2ZXaW8hlT9',
);

/// Liga o Firebase App Check: prova ao Firebase que as chamadas vêm do app
/// verdadeiro (Play Integrity no Android, DeviceCheck no iPhone, Fraud Defense
/// no site). Firestore, Auth e notificações passam a mandar o atestado
/// sozinhos.
///
/// Enquanto o console estiver em modo de monitoramento, nada é bloqueado. Se
/// a ativação falhar, o app segue normalmente.
Future<void> ativarAppCheck() async {
  if (kIsWeb && _chaveRecaptcha.isEmpty) return;
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode ? const AppleDebugProvider() : const AppleDeviceCheckProvider(),
      providerWeb: kIsWeb ? ReCaptchaEnterpriseProvider(_chaveRecaptcha) : null,
    );
    await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);
  } catch (e) {
    debugPrint('App Check: $e');
  }
}
