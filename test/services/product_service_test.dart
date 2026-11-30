import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/core/constants/api_constants.dart';
import 'package:omni_delivery_mobile/core/network/api_client.dart';
import 'package:omni_delivery_mobile/services/product_service.dart';

void main() {
  late HttpServer server;
  late ProductService productService;

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      response.headers.contentType = ContentType.json;
      if (request.uri.path == '/api/v1/products' &&
          request.uri.queryParameters['search'] == 'unavailable') {
        response.statusCode = HttpStatus.serviceUnavailable;
        response.write(jsonEncode({'detail': 'Catalog service unavailable'}));
      } else if (request.uri.path == '/api/v1/products') {
        response.write(jsonEncode([
          {
            'id': 7,
            'name': 'Iced Coffee',
            'price': 2.5,
            'category': 'Drinks',
            'stock': 4,
          }
        ]));
      } else {
        response.write(jsonEncode([]));
      }
      await response.close();
    });
    ApiConstants.setFullBaseUrl(
      'http://${InternetAddress.loopbackIPv4.address}:${server.port}/api/v1',
    );
    productService = ProductService();
  });

  tearDownAll(() async {
    await server.close(force: true);
  });

  test('loads products from the API response', () async {
    final products = await productService.getProducts(
      category: 'Drinks',
      search: 'coffee',
    );

    expect(products, hasLength(1));
    expect(products.single.name, 'Iced Coffee');
    expect(products.single.stock, 4);
  });

  test('surfaces server errors instead of showing an empty catalog', () async {
    await expectLater(
      productService.getProducts(search: 'unavailable'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Catalog service unavailable',
        ),
      ),
    );
  });
}
