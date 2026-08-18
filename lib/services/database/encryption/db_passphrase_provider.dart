import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Generates and persists the SQLCipher encryption key for the local
/// database. The key is stored Keystore/Keychain-backed via
/// flutter_secure_storage, never in plaintext app storage.
class DbPassphraseProvider {
  // AndroidOptions() defaults to AES-GCM storage encryption with RSA-OAEP
  // key wrapping (Keystore-backed) — no extra flags needed as of
  // flutter_secure_storage 11.
  DbPassphraseProvider({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(aOptions: AndroidOptions());

  static const _storageKey = 'drivevault_db_key';

  final FlutterSecureStorage _storage;

  /// Returns the SQLCipher raw-key literal (`x'<64 hex chars>'`), creating
  /// and persisting a new random one on first call.
  Future<String> getOrCreatePassphrase() async {
    final existing = await _storage.read(key: _storageKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final keyLiteral = _generateKeyLiteral();
    await _storage.write(key: _storageKey, value: keyLiteral);
    return keyLiteral;
  }

  String _generateKeyLiteral() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return "x'$hex'";
  }
}
