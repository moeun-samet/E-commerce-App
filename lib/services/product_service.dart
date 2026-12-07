import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../core/storage/storage_service.dart';
import '../models/branch_model.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

class CatalogBootstrapData {
  final List<Category> categories;
  final List<Branch> branches;
  final List<Product> products;

  CatalogBootstrapData({
    required this.categories,
    required this.branches,
    required this.products,
  });
}

class ProductService {
  final ApiClient _api = ApiClient();

  CatalogBootstrapData? _parseBootstrapMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final rawCats = map['categories'];
    final rawBranches = map['branches'];
    final rawProds = map['products'];
    if (rawCats is! List || rawBranches is! List || rawProds is! List) {
      return null;
    }
    return CatalogBootstrapData(
      categories: rawCats
          .map((json) => Category.fromJson(json as Map<String, dynamic>))
          .toList(),
      branches: rawBranches
          .map((json) => Branch.fromJson(json as Map<String, dynamic>))
          .toList(),
      products: rawProds
          .map((json) => Product.fromJson(json as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<CatalogBootstrapData?> getCachedBootstrap() async {
    final storage = await StorageService.getInstance();
    return _parseBootstrapMap(storage.getBootstrapCache());
  }

  Future<CatalogBootstrapData> fetchCatalogBootstrap() async {
    try {
      final response = await _api.get(
        '${ApiConstants.products}/bootstrap',
        requiresAuth: false,
      );
      if (response is Map<String, dynamic>) {
        final parsed = _parseBootstrapMap(response);
        if (parsed != null) {
          final storage = await StorageService.getInstance();
          await storage.saveBootstrapCache(response);
          return parsed;
        }
      }
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }

    final results = await Future.wait<dynamic>([
      _api.get(ApiConstants.categories, requiresAuth: false),
      _api.get(ApiConstants.branches, requiresAuth: false),
      _api.get(ApiConstants.products, requiresAuth: false),
    ]);
    final rawMap = <String, dynamic>{
      'categories': results[0] is List ? results[0] : [],
      'branches': results[1] is List ? results[1] : [],
      'products': results[2] is List ? results[2] : [],
    };
    final parsed = _parseBootstrapMap(rawMap)!;
    final storage = await StorageService.getInstance();
    await storage.saveBootstrapCache(rawMap);
    return parsed;
  }

  Future<List<Category>> getCategories() async {
    final response =
        await _api.get(ApiConstants.categories, requiresAuth: false);
    if (response is! List) {
      throw ApiException('Unexpected categories response from the server.');
    }
    return response
        .map((json) => Category.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<List<Branch>> getBranches() async {
    final response = await _api.get(ApiConstants.branches, requiresAuth: false);
    if (response is! List) {
      throw ApiException('Unexpected branches response from the server.');
    }
    return response
        .map((json) => Branch.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<List<Product>> getProducts({String? category, String? search}) async {
    final queryParams = <String, dynamic>{};
    if (category != null && category.isNotEmpty && category != 'All') {
      queryParams['category'] = category;
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final response = await _api.get(
      ApiConstants.products,
      queryParams: queryParams,
      requiresAuth: false,
    );
    if (response is! List) {
      throw ApiException('Unexpected products response from the server.');
    }
    return response
        .map((json) => Product.fromJson(json as Map<String, dynamic>))
        .toList();
  }
}
