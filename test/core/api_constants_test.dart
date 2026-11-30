import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/core/constants/api_constants.dart';

void main() {
  group('ApiConstants.normalizeBaseUrl', () {
    test('adds the API path to a server root', () {
      expect(
        ApiConstants.normalizeBaseUrl('http://192.168.1.10:8000/'),
        'http://192.168.1.10:8000/api/v1',
      );
    });

    test('preserves a full API URL', () {
      expect(
        ApiConstants.normalizeBaseUrl('http://localhost:8000/api/v1/'),
        'http://localhost:8000/api/v1',
      );
    });

    test('rejects unsupported schemes and missing hosts', () {
      expect(
        () => ApiConstants.normalizeBaseUrl('ftp://server.example'),
        throwsFormatException,
      );
      expect(
        () => ApiConstants.normalizeBaseUrl('/api/v1'),
        throwsFormatException,
      );
    });
  });
}
