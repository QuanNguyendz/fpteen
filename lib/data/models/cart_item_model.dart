import 'package:fpteen/data/models/menu_item_model.dart';

class CartItemModel {
  const CartItemModel({
    required this.menuItem,
    required this.quantity,
  });

  final MenuItemModel menuItem;
  final int quantity;

  bool get _isFlashSaleActive =>
      menuItem.isFlashSale &&
      menuItem.flashSalePrice != null &&
      menuItem.flashSaleEndTime != null &&
      menuItem.flashSaleEndTime!.isAfter(DateTime.now().toUtc());

  /// Price shown on UI — always the sale price if active (for display purposes)
  int get currentPrice => _isFlashSaleActive ? menuItem.flashSalePrice! : menuItem.price;

  /// Flash sale quantity still available (null = unlimited)
  int? get flashSaleLimit => menuItem.flashSaleQuantity;

  /// Quantity that gets the flash sale price (capped by available stock)
  int get flashSaleQty {
    if (!_isFlashSaleActive) return 0;
    if (flashSaleLimit == null) return quantity; // no limit
    return quantity < flashSaleLimit! ? quantity : flashSaleLimit!;
  }

  /// Quantity charged at normal price (overflow beyond flash sale limit)
  int get normalQty => quantity - flashSaleQty;

  /// Correct subtotal: flash sale suất × sale price + overflow × normal price
  int get subtotal =>
      flashSaleQty * currentPrice + normalQty * menuItem.price;

  CartItemModel copyWith({int? quantity}) => CartItemModel(
        menuItem: menuItem,
        quantity: quantity ?? this.quantity,
      );
}


