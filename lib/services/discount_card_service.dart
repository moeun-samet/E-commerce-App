import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/discount_card_model.dart';

class DiscountCardService {
  final ApiClient _api = ApiClient();

  Future<List<DiscountCardModel>> getMyDiscountCards() async {
    final response = await _api.get(
      ApiConstants.myDiscountCards,
      requiresAuth: true,
    );
    if (response is! List) {
      throw ApiException('Unexpected discount cards response.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(DiscountCardModel.fromJson)
        .toList();
  }
}
