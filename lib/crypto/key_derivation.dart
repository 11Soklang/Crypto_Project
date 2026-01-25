import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

class KeyDerivation {
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  static final Uint8List preSharedKey = Uint8List.fromList(
    utf8.encode('langsnalisnitlangsnalisnit123456'),
  );

  static Future<SecretKey> deriveSessionKey(
      Uint8List controllerNonce, Uint8List droneNonce) async {
    final psk = SecretKey(preSharedKey);
    final combinedNonce = Uint8List.fromList(controllerNonce + droneNonce);

    final derivedKey = await _hkdf.deriveKey(
      secretKey: psk,
      nonce: combinedNonce,
      info: utf8.encode('drone-session-v1'),
    );

    debugPrint('Session key derived from ${combinedNonce.length} bytes of nonces');
    return derivedKey;
  }

  static Uint8List generateNonce() {
    return Uint8List.fromList(
      List.generate(32, (_) => SecureRandom.fast.nextInt(256)),
    );
  }
}
