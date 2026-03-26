import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpteen/data/models/menu_item_model.dart';
import 'package:fpteen/features/menu/providers/menu_provider.dart';

/// Fetches all currently active flash sale items from every store.
class ActiveFlashSaleNotifier
    extends StateNotifier<AsyncValue<List<MenuItemModel>>> {
  ActiveFlashSaleNotifier(this._ref)
      : super(const AsyncValue.loading()) {
    _load();
    // Refresh every 30 seconds so expired items drop off automatically
    _periodicTimer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  final Ref _ref;
  Timer? _periodicTimer;

  Future<void> _load() async {
    try {
      final repo = _ref.read(menuRepositoryProvider);
      final items = await repo.fetchActiveFlashSaleItems();
      if (mounted) state = AsyncValue.data(items);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() => _load();

  @override
  void dispose() {
    _periodicTimer?.cancel();
    super.dispose();
  }
}

final activeFlashSaleProvider = StateNotifierProvider.autoDispose<
    ActiveFlashSaleNotifier, AsyncValue<List<MenuItemModel>>>((ref) {
  return ActiveFlashSaleNotifier(ref);
});
