import 'dart:convert';
import 'package:crypto/crypto.dart';

class CryptoUtils {
  /// Melakukan hash SHA-256 pada PIN dengan salt untuk penyimpanan aman
  static String hashPin(String pin, {String salt = 'DompetKu_Secure_Salt_2026'}) {
    final bytes = utf8.encode('$salt:$pin:$salt');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Verifikasi kecocokan PIN dengan hash tersimpan
  static bool verifyPin(String enteredPin, String storedHash, {String salt = 'DompetKu_Secure_Salt_2026'}) {
    final computedHash = hashPin(enteredPin, salt: salt);
    return computedHash == storedHash;
  }
}
