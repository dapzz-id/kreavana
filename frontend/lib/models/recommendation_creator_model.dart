class RecommendationCreatorModel {
  final String id;
  final String name;
  final String username;
  final String? avatarUrl;
  final String? coverUrl;
  final String? subRole;
  final String? category;
  final String? location;
  final String? startingPrice;
  final bool isVerified;
  final int reviewCount;
  final double performanceBoost;
  final int positiveMarketplaceReviewsCount;
  final int positiveContractReviewsCount;
  final double rating;
  final List<String> serviceCategories;
  final int completedContractsCount;
  final int portfolioCount;
  final double completionRate;
  final bool isRisingTalent;

  RecommendationCreatorModel({
    required this.id,
    required this.name,
    required this.username,
    this.avatarUrl,
    this.coverUrl,
    this.subRole,
    this.category,
    this.location,
    this.startingPrice,
    this.isVerified = false,
    this.reviewCount = 0,
    this.performanceBoost = 1.0,
    this.positiveMarketplaceReviewsCount = 0,
    this.positiveContractReviewsCount = 0,
    this.rating = 0.0,
    this.serviceCategories = const [],
    this.completedContractsCount = 0,
    this.portfolioCount = 0,
    this.completionRate = 0.0,
    this.isRisingTalent = false,
  });

  factory RecommendationCreatorModel.fromJson(Map<String, dynamic> json) {
    final posMarket = json['positive_marketplace_reviews_count'] != null
        ? int.tryParse(json['positive_marketplace_reviews_count'].toString()) ?? 0
        : 0;
    final posContract = json['positive_contract_reviews_count'] != null
        ? int.tryParse(json['positive_contract_reviews_count'].toString()) ?? 0
        : 0;
    final explicitReviewCount = json['review_count'] != null
        ? int.tryParse(json['review_count'].toString())
        : null;

    return RecommendationCreatorModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      avatarUrl: json['avatar_url']?.toString(),
      coverUrl: json['cover_url']?.toString(),
      subRole: json['sub_role']?.toString(),
      category: json['category']?.toString(),
      location: json['location']?.toString(),
      startingPrice: json['starting_price']?.toString(),
      isVerified: json['is_verified'] == true || json['is_verified'] == 1,
      reviewCount: explicitReviewCount ?? (posMarket + posContract),
      performanceBoost: json['performance_boost'] != null
          ? double.tryParse(json['performance_boost'].toString()) ?? 1.0
          : 1.0,
      positiveMarketplaceReviewsCount: posMarket,
      positiveContractReviewsCount: posContract,
      rating: json['rating'] != null
          ? double.tryParse(json['rating'].toString()) ?? 0.0
          : 0.0,
      serviceCategories:
          json['service_categories'] != null &&
              json['service_categories'] is List
          ? (json['service_categories'] as List)
                .map((e) => e.toString())
                .toList()
          : [],
      completedContractsCount: json['completed_contracts_count'] != null
          ? int.tryParse(json['completed_contracts_count'].toString()) ?? 0
          : 0,
      portfolioCount: json['portfolio_count'] != null
          ? int.tryParse(json['portfolio_count'].toString()) ?? 0
          : 0,
      completionRate: json['completion_rate'] != null
          ? double.tryParse(json['completion_rate'].toString()) ?? 0.0
          : 0.0,
      isRisingTalent:
          json['is_rising_talent'] == true || json['is_rising_talent'] == 1,
    );
  }

  Map<String, dynamic> toDashboardMap() => {
        'id': id,
        'user_id': id,
        'name': name,
        'username': username,
        'avatar_url': avatarUrl,
        'cover_url': coverUrl ?? avatarUrl,
        'sub_role': subRole,
        'category': category ??
            (serviceCategories.isNotEmpty ? serviceCategories.first : 'Creator'),
        'location': location ?? 'Indonesia',
        'starting_price': startingPrice,
        'is_verified': isVerified,
        'review_count': reviewCount,
        'rating': rating.toStringAsFixed(1),
        'service_categories': serviceCategories,
        'completed_contracts_count': completedContractsCount,
        'portfolio_count': portfolioCount,
        'completion_rate': completionRate,
        'is_rising_talent': isRisingTalent,
      };
}
