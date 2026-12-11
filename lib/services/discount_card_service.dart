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
    final parsed = response
        .whereType<Map<String, dynamic>>()
        .map(DiscountCardModel.fromJson)
        .toList();
    final seenTypes = <String>{};
    final deduped = <DiscountCardModel>[];
    for (final card in parsed) {
      if (seenTypes.add(card.discountType)) {
        deduped.add(card);
        if (deduped.length >= 3) break;
      }
    }
    return deduped;
  }
}
