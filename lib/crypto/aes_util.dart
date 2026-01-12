import 'dart:typed_data';
import 'package:encrypt/encrypt.dart';
import 'package:crypto/crypto.dart';

class AESUtil {
  static final key = Key.fromUtf8(
    "langsnalisnitlangsnalisnit123456" // 32 bytes
  );

  static Encrypted encrypt(Uint8List data, IV iv) {
    final aes = Encrypter(AES(key, mode: AESMode.cbc));
    return aes.encryptBytes(data, iv: iv);
  }

  static Uint8List decrypt(Encrypted enc, IV iv) {
    final aes = Encrypter(AES(key, mode: AESMode.cbc));
    return Uint8List.fromList(aes.decryptBytes(enc, iv: iv));
  }

  static Uint8List hash(Uint8List data) {
    return Uint8List.fromList(sha256.convert(data).bytes);
  }
}
