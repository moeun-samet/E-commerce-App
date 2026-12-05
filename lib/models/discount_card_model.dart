class DiscountCardModel {
  final int id;
  final String code;
  final String title;
  final String? description;
  final String discountType; // PERCENT | FIXED | FREE_SHIPPING
  final double discountValue;
  final double minOrderAmount;
  final bool isUsed;
  final DateTime? expiresAt;

  const DiscountCardModel({
    required this.id,
    required this.code,
    required this.title,
    this.description,
    required this.discountType,
    required this.discountValue,
    this.minOrderAmount = 0.0,
    this.isUsed = false,
    this.expiresAt,
  });

  factory DiscountCardModel.fromJson(Map<String, dynamic> json) {
    return DiscountCardModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      discountType: ((json['discount_type'] as String?) ?? 'PERCENT').toUpperCase(),
      discountValue: (json['discount_value'] as num?)?.toDouble() ?? 0.0,
      minOrderAmount: (json['min_order_amount'] as num?)?.toDouble() ?? 0.0,
      isUsed: (json['is_used'] as bool?) ?? false,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : null,
    );
  }

  bool get isFreeShipping => discountType == 'FREE_SHIPPING';

  String get badgeText {
    if (discountType == 'FREE_SHIPPING') return 'FREE SHIP';
    if (discountType == 'PERCENT') return '-${discountValue.toStringAsFixed(0)}%';
    return '-\$${discountValue.toStringAsFixed(2)}';
  }

  bool isEligible(double subtotal) => !isUsed && subtotal >= minOrderAmount;

  double computeDiscount(double subtotal) {
    if (!isEligible(subtotal)) return 0.0;
    if (discountType == 'PERCENT') {
      return double.parse((subtotal * (discountValue / 100.0)).toStringAsFixed(2));
    }
    if (discountType == 'FIXED') {
      return discountValue > subtotal ? subtotal : discountValue;
    }
    return 0.0;
  }
}
