import 'dart:convert';
import 'package:crypto/crypto.dart';

class HashUtil {
  /// Hashes a plain text PIN with an optional salt using SHA-256.
  static String hashPin(String pin, {String salt = 'keba_trust_salt'}) {
    final bytes = utf8.encode(pin + salt);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Generates a deterministic transaction hash based on standardized params.
  static String generateTransactionHash({
    required DateTime timestamp,
    required double originalAmount,
    required String originalCurrency,
    required double exchangeRateAtTime,
    required String rawContext,
    required List<String> participantPinHashes,
  }) {
    final data = StringBuffer();
    // Deterministic chronological component
    data.write(timestamp.toUtc().toIso8601String());
    
    // Deterministic formatting (.toStringAsFixed)
    data.write(originalAmount.toStringAsFixed(4));
    
    // Normalize string properties (trim, lowercase)
    data.write(originalCurrency.trim().toLowerCase());
    data.write(exchangeRateAtTime.toStringAsFixed(4));
    data.write(rawContext.trim().toLowerCase());
    
    // Sort pin hashes to ensure consistent ordering regardless of participant sequence
    final sortedPins = List<String>.from(participantPinHashes)..sort();
    data.write(sortedPins.join());

    return _hashString(data.toString());
  }

  /// Generates a shift handover (relais) log hash.
  static String generateRelaisHash({
    required String previousShiftHash,
    required String outgoingAdminPinHash,
    required String incomingAdminPinHash,
    required DateTime timestamp,
  }) {
    final data = StringBuffer();
    data.write(previousShiftHash);
    data.write(outgoingAdminPinHash);
    data.write(incomingAdminPinHash);
    data.write(timestamp.toUtc().toIso8601String());

    return _hashString(data.toString());
  }

  /// General internal hashing method
  static String _hashString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }
}
