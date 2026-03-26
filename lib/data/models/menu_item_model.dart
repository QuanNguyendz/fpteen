class MenuItemModel {
  const MenuItemModel({
    required this.id,
    required this.storeId,
    this.categoryId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    required this.isAvailable,
    required this.createdAt,
    this.avgRating,
    this.ratingCount,
    this.nutritionInfo,
    this.isFlashSale = false,
    this.flashSalePrice,
    this.flashSaleEndTime,
    this.flashSaleQuantity,
  });

  final String id;
  final String storeId;
  final String? categoryId;
  final String name;
  final String? description;
  final int price; // VNĐ integer
  final String? imageUrl;
  final bool isAvailable;
  final DateTime createdAt;
  final double? avgRating;
  final int? ratingCount;

  final Map<String, dynamic>? nutritionInfo;

  // Flash Sale fields
  final bool isFlashSale;
  final int? flashSalePrice;
  final DateTime? flashSaleEndTime;
  final int? flashSaleQuantity;

  factory MenuItemModel.fromJson(Map<String, dynamic> json) => MenuItemModel(
        id: json['id'] as String,
        storeId: json['store_id'] as String,
        categoryId: json['category_id'] as String?,
        name: json['name'] as String,
        description: json['description'] as String?,
        price: (json['price'] as num).toInt(),
        imageUrl: json['image_url'] as String?,
        isAvailable: json['is_available'] as bool? ?? true,
        createdAt: DateTime.parse(json['created_at'] as String),
        avgRating: (json['avg_rating'] as num?)?.toDouble(),
        ratingCount: (json['rating_count'] as num?)?.toInt(),
        nutritionInfo: json['nutrition_info'] as Map<String, dynamic>?,
        isFlashSale: json['is_flash_sale'] as bool? ?? false,
        flashSalePrice: (json['flash_sale_price'] as num?)?.toInt(),
        flashSaleEndTime: json['flash_sale_end_time'] != null
            ? DateTime.parse(json['flash_sale_end_time'] as String)
            : null,
        flashSaleQuantity: (json['flash_sale_quantity'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'store_id': storeId,
        'category_id': categoryId,
        'name': name,
        'description': description,
        'price': price,
        'image_url': imageUrl,
        'is_available': isAvailable,
        'created_at': createdAt.toIso8601String(),
        'avg_rating': avgRating,
        'rating_count': ratingCount,
        if (nutritionInfo != null) 'nutrition_info': nutritionInfo,
        'is_flash_sale': isFlashSale,
        if (flashSalePrice != null) 'flash_sale_price': flashSalePrice,
        if (flashSaleEndTime != null) 'flash_sale_end_time': flashSaleEndTime?.toIso8601String(),
        if (flashSaleQuantity != null) 'flash_sale_quantity': flashSaleQuantity,
      };

  MenuItemModel copyWith({
    String? name,
    String? description,
    int? price,
    String? imageUrl,
    bool? isAvailable,
    String? categoryId,
    double? avgRating,
    int? ratingCount,
    Map<String, dynamic>? nutritionInfo,
    bool? isFlashSale,
    int? flashSalePrice,
    DateTime? flashSaleEndTime,
    int? flashSaleQuantity,
  }) =>
      MenuItemModel(
        id: id,
        storeId: storeId,
        categoryId: categoryId ?? this.categoryId,
        name: name ?? this.name,
        description: description ?? this.description,
        price: price ?? this.price,
        imageUrl: imageUrl ?? this.imageUrl,
        isAvailable: isAvailable ?? this.isAvailable,
        createdAt: createdAt,
        avgRating: avgRating ?? this.avgRating,
        ratingCount: ratingCount ?? this.ratingCount,
        nutritionInfo: nutritionInfo ?? this.nutritionInfo,
        isFlashSale: isFlashSale ?? this.isFlashSale,
        flashSalePrice: flashSalePrice ?? this.flashSalePrice,
        flashSaleEndTime: flashSaleEndTime ?? this.flashSaleEndTime,
        flashSaleQuantity: flashSaleQuantity ?? this.flashSaleQuantity,
      );
}


