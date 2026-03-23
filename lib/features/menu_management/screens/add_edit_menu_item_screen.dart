import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:fpteen/data/models/menu_item_model.dart';
import 'package:fpteen/features/menu_management/providers/menu_management_provider.dart';

class AddEditMenuItemScreen extends ConsumerStatefulWidget {
  const AddEditMenuItemScreen({super.key, required this.menuItem});
  final MenuItemModel? menuItem;

  @override
  ConsumerState<AddEditMenuItemScreen> createState() =>
      _AddEditMenuItemScreenState();
}

class _AddEditMenuItemScreenState
    extends ConsumerState<AddEditMenuItemScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _descCtrl;
  late bool _isAvailable;
  late bool _isFlashSale;
  late final TextEditingController _flashSalePriceCtrl;
  late final TextEditingController _flashSaleHoursCtrl;
  late final TextEditingController _flashSaleMinutesCtrl;
  late final TextEditingController _flashSaleQtyCtrl;
  File? _imageFile;
  final _picker = ImagePicker();

  bool get _isEditing => widget.menuItem != null;

  @override
  void initState() {
    super.initState();
    final item = widget.menuItem;
    _nameCtrl = TextEditingController(text: item?.name ?? '');
    _priceCtrl = TextEditingController(
        text: item != null ? '${item.price}' : '');
    _descCtrl = TextEditingController(text: item?.description ?? '');
    _isAvailable = item?.isAvailable ?? true;
    _isFlashSale = item?.isFlashSale ?? false;
    _flashSalePriceCtrl = TextEditingController(
        text: item?.flashSalePrice != null ? '${item!.flashSalePrice}' : '');
        
    String hoursText = '';
    String minutesText = '';
    if (item?.flashSaleEndTime != null && item!.flashSaleEndTime!.isAfter(DateTime.now())) {
      final diff = item.flashSaleEndTime!.difference(DateTime.now());
      hoursText = diff.inHours.toString();
      minutesText = (diff.inMinutes % 60).toString();
    }
    _flashSaleHoursCtrl = TextEditingController(text: hoursText);
    _flashSaleMinutesCtrl = TextEditingController(text: minutesText);
    _flashSaleQtyCtrl = TextEditingController(text: item?.flashSaleQuantity != null ? '${item!.flashSaleQuantity}' : '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _flashSalePriceCtrl.dispose();
    _flashSaleHoursCtrl.dispose();
    _flashSaleMinutesCtrl.dispose();
    _flashSaleQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );
    if (picked != null) {
      setState(() => _imageFile = File(picked.path));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final price = int.tryParse(_priceCtrl.text.replaceAll(',', '').trim());
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Giá không hợp lệ')),
      );
      return;
    }

    int? flashPrice;
    DateTime? endTime;
    int? flashQty;
    if (_isFlashSale) {
      flashPrice = int.tryParse(_flashSalePriceCtrl.text.replaceAll(',', '').trim());
      final hours = int.tryParse(_flashSaleHoursCtrl.text.trim()) ?? 0;
      final minutes = int.tryParse(_flashSaleMinutesCtrl.text.trim()) ?? 0;
      final totalMinutes = hours * 60 + minutes;
      flashQty = int.tryParse(_flashSaleQtyCtrl.text.trim());
      
      if (flashPrice == null || flashPrice <= 0 || flashPrice >= price) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Giá Flash Sale phải nhỏ hơn giá gốc')),
        );
        return;
      }
      if (totalMinutes <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thời lượng Flash Sale phải lớn hơn 0 phút')),
        );
        return;
      }
      if (flashQty == null || flashQty <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Số lượng bán Flash Sale phải lớn hơn 0')),
        );
        return;
      }
      endTime = DateTime.now().toUtc().add(Duration(minutes: totalMinutes));
    }

    final success = await ref.read(menuManagementProvider.notifier).saveItem(
          existing: widget.menuItem,
          name: _nameCtrl.text.trim(),
          price: price,
          description:
              _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
          isAvailable: _isAvailable,
          imageFile: _imageFile,
          isFlashSale: _isFlashSale,
          flashSalePrice: flashPrice,
          flashSaleEndTime: endTime,
          flashSaleQuantity: flashQty,
        );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(_isEditing ? 'Cập nhật thành công!' : 'Thêm món thành công!'),
          backgroundColor: Colors.green,
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(menuManagementProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Sửa món ăn' : 'Thêm món ăn'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image picker
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: _imageFile != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Image.file(_imageFile!, fit: BoxFit.cover))
                      : widget.menuItem?.imageUrl != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: Image.network(widget.menuItem!.imageUrl!,
                                  fit: BoxFit.cover))
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_photo_alternate_outlined,
                                    size: 48,
                                    color: Colors.grey.shade400),
                                const SizedBox(height: 8),
                                Text('Thêm ảnh món ăn',
                                    style: TextStyle(
                                        color: Colors.grey.shade500)),
                              ],
                            ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Tên món ăn *'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Nhập tên món'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Giá (VNĐ) *',
                  prefixText: '₫ ',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Nhập giá';
                  final n = int.tryParse(v.replaceAll(',', '').trim());
                  if (n == null || n <= 0) return 'Giá không hợp lệ';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'Mô tả (tuỳ chọn)'),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                value: _isAvailable,
                onChanged: (v) => setState(() => _isAvailable = v),
                title: const Text('Còn hàng'),
                subtitle: Text(_isAvailable
                    ? 'Hiển thị trong menu'
                    : 'Ẩn khỏi menu khách hàng'),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 16),
              // ── Flash Sale Card ─────────────────────────────────────────
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _isFlashSale ? Colors.orange.shade300 : Colors.grey.shade200,
                    width: _isFlashSale ? 1.5 : 1,
                  ),
                  boxShadow: _isFlashSale
                      ? [BoxShadow(color: Colors.orange.withAlpha(30), blurRadius: 12, offset: const Offset(0, 4))]
                      : [],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header gradient bar
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _isFlashSale
                              ? [Colors.orange.shade500, Colors.deepOrange.shade400]
                              : [Colors.grey.shade300, Colors.grey.shade200],
                        ),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            color: _isFlashSale ? Colors.white : Colors.grey.shade500,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'FLASH SALE — Bán chớp nhoáng',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                letterSpacing: 0.5,
                                color: _isFlashSale ? Colors.white : Colors.grey.shade600,
                              ),
                            ),
                          ),
                          Switch(
                            value: _isFlashSale,
                            onChanged: (v) => setState(() => _isFlashSale = v),
                            activeColor: Colors.white,
                            activeTrackColor: Colors.orange.shade700,
                            inactiveTrackColor: Colors.grey.shade300,
                          ),
                        ],
                      ),
                    ),
                    // Body — only shown when active
                    if (_isFlashSale)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // --- Giá khuyến mãi ---
                            Row(
                              children: [
                                const Icon(Icons.sell_rounded, color: Colors.orange, size: 15),
                                const SizedBox(width: 6),
                                Text(
                                  'Giá khuyến mãi',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: Colors.orange.shade800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _flashSalePriceCtrl,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.attach_money_rounded, color: Colors.orange),
                                prefixText: '₫ ',
                                hintText: 'Nhập giá sale...',
                                filled: true,
                                fillColor: Colors.orange.shade50,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.orange.shade200),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.orange.shade200),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              ),
                            ),
                            const SizedBox(height: 16),
                            // --- Thời gian ---
                            Row(
                              children: [
                                const Icon(Icons.timer_outlined, color: Colors.orange, size: 15),
                                const SizedBox(width: 6),
                                Text(
                                  'Thời gian áp dụng',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: Colors.orange.shade800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _flashSaleHoursCtrl,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                                    decoration: InputDecoration(
                                      labelText: 'Giờ',
                                      suffixText: 'h',
                                      filled: true,
                                      fillColor: Colors.orange.shade50,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: Colors.orange.shade200),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: Colors.orange.shade200),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    ':',
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.orange.shade400,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: TextFormField(
                                    controller: _flashSaleMinutesCtrl,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                                    decoration: InputDecoration(
                                      labelText: 'Phút',
                                      suffixText: 'p',
                                      filled: true,
                                      fillColor: Colors.orange.shade50,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: Colors.orange.shade200),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: Colors.orange.shade200),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            // --- Số lượng ---
                            Row(
                              children: [
                                const Icon(Icons.inventory_2_outlined, color: Colors.orange, size: 15),
                                const SizedBox(width: 6),
                                Text(
                                  'Số lượng Flash Sale',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: Colors.orange.shade800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _flashSaleQtyCtrl,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                              decoration: InputDecoration(
                                prefixIcon: Icon(Icons.production_quantity_limits_rounded, color: Colors.orange.shade400),
                                hintText: 'VD: 20',
                                suffixText: 'suất',
                                filled: true,
                                fillColor: Colors.orange.shade50,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.orange.shade200),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.orange.shade200),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.amber.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.lightbulb_outline_rounded, color: Colors.amber.shade700, size: 14),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Khi bán hết số lượng hoặc hết giờ, App tự động trả giá gốc.',
                                      style: TextStyle(fontSize: 11, color: Colors.amber.shade900, height: 1.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (!_isFlashSale)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Text(
                          'Bật để thiết lập giá sale, thời gian và số lượng giới hạn.',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: state.isSaving ? null : _save,
                child: state.isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : Text(_isEditing ? 'Lưu thay đổi' : 'Thêm món'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


