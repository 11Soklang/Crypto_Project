import 'package:crypto/crypto.dart';

class HashUtil {
  static String sha256Bytes(List<int> data) {
    return sha256.convert(data).toString();
  }
}
