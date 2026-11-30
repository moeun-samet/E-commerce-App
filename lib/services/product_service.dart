import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/branch_model.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

class ProductService {
  final ApiClient _api = ApiClient();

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
