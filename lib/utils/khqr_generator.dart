/// Generates a valid EMVCo / KHQR-formatted payment payload with CRC-16/CCITT-FALSE
/// so any standard QR scanner or banking QR reader can decode the merchant,
/// currency (USD 840), exact amount, and order reference.
class KhqrGenerator {
  static String _tlv(String tag, String value) {
    final len = value.length.toString().padLeft(2, '0');
    return '$tag$len$value';
  }

  static String _crc16Ccitt(String input) {
    var crc = 0xFFFF;
    for (final unit in input.codeUnits) {
      crc ^= (unit << 8);
      for (var i = 0; i < 8; i++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  static String buildPayload({
    required double amount,
    required String referenceId,
    String merchantName = 'Multi Shop',
    String merchantAccount = 'multishop@aba',
    String merchantCity = 'Phnom Penh',
  }) {
    final cleanAmount = amount.toStringAsFixed(2);
    final merchantInfo = _tlv('00', merchantAccount) + _tlv('01', merchantName);
    final additionalData = _tlv('01', referenceId);

    final body = [
      _tlv('00', '01'),
      _tlv('01', '12'),
      _tlv('29', merchantInfo),
      _tlv('52', '5999'),
      _tlv('53', '840'),
      _tlv('54', cleanAmount),
      _tlv('58', 'KH'),
      _tlv('59', merchantName),
      _tlv('60', merchantCity),
      _tlv('62', additionalData),
      '6304',
    ].join();

    return '$body${_crc16Ccitt(body)}';
  }
}
