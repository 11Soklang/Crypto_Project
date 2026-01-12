import 'dart:convert';
import 'package:crypto/crypto.dart';

const String MASTER_KEY = "langsnalisnit";

class SessionKey {
  static List<int> derive(String nonce) {
    return sha256.convert(utf8.encode(MASTER_KEY + nonce)).bytes;
  }
}
