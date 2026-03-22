import 'package:fpteen/data/models/menu_item_model.dart';

class CartItemModel {
  const CartItemModel({
    required this.menuItem,
    required this.quantity,
  });

  final MenuItemModel menuItem;
  final int quantity;

  int get currentPrice {
    if (menuItem.isFlashSale &&
        menuItem.flashSalePrice != null &&
        menuItem.flashSaleEndTime != null &&
        menuItem.flashSaleEndTime!.isAfter(DateTime.now())) {
      return menuItem.flashSalePrice!;
    }
    return menuItem.price;
  }

  int get subtotal => currentPrice * quantity;

  CartItemModel copyWith({int? quantity}) => CartItemModel(
        menuItem: menuItem,
        quantity: quantity ?? this.quantity,
      );
}


