import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/car.dart';
import '../services/cart_service.dart';
import 'payment_success_screen.dart';

class CheckoutInfoScreen extends StatefulWidget {
  final Car car;
  const CheckoutInfoScreen({super.key, required this.car});

  @override
  State<CheckoutInfoScreen> createState() => _CheckoutInfoScreenState();
}

class _CheckoutInfoScreenState extends State<CheckoutInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  String? _selectedPaymentMethod;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _processPayment() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedPaymentMethod == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn phương thức thanh toán')),
      );
      return;
    }

    try {
      // Add to cart first
      await CartService.addToCart(widget.car.id);
      final items = await CartService.getCartItems();
      final ids = items.where((i) => i.carId == widget.car.id).map((e) => e.id).toList();
      if (ids.isEmpty) throw Exception('Không tìm thấy mục giỏ hàng');

      if (_selectedPaymentMethod == 'TRANSFER') {
        final qrData = await CartService.generatePaymentQR(widget.car.price.toDouble());
        if (!mounted) return;

        // Capture the outer context so we don't navigate using the dialog's context
        final outerContext = context;

        await showDialog(
          context: outerContext,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Quét mã QR để thanh toán'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                QrImageView(data: qrData, version: QrVersions.auto, size: 200.0),
                const SizedBox(height: 12),
                Text('Tổng tiền: ${widget.car.price.toStringAsFixed(0)} VNĐ'),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Hủy')),
              ElevatedButton(
                onPressed: () async {
                  // Close the dialog first
                  Navigator.pop(dialogContext);

                  // Create order using the outer (screen) context
                  final order = await CartService.createOrder(
                    ids,
                    'TRANSFER',
                    qrCode: qrData,
                    customerInfo: {
                      'name': _nameController.text,
                      'phone': _phoneController.text,
                      'address': _addressController.text,
                    },
                  );
                  if (!mounted) return;

                  // order is a Map returned from the server; parse safely
                  final amountRaw = order['amount'] ?? order['total'] ?? widget.car.price;
                  final orderAmount = amountRaw is num ? amountRaw.toDouble() : double.tryParse(amountRaw?.toString() ?? '') ?? widget.car.price.toDouble();
                  final paymentMethod = (order['payment_method'] ?? order['paymentMethod'] ?? _selectedPaymentMethod ?? 'TRANSFER').toString();

                  // Use the root navigator via the outer context to avoid nested navigator issues
                  Navigator.of(outerContext, rootNavigator: true).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (_) => PaymentSuccessScreen(
                        orderAmount: orderAmount,
                        paymentMethod: paymentMethod,
                      ),
                    ),
                    (Route<dynamic> route) => false,
                  );
                },
                child: const Text('Xác nhận đã thanh toán'),
              ),
            ],
          ),
        );
      } else {
        // COD payment
        final order = await CartService.createOrder(
          ids,
          'COD',
          customerInfo: {
            'name': _nameController.text,
            'phone': _phoneController.text,
            'address': _addressController.text,
          },
        );
        if (!mounted) return;
        final amountRaw = order['amount'] ?? order['total'] ?? widget.car.price;
        final orderAmount = amountRaw is num ? amountRaw.toDouble() : double.tryParse(amountRaw?.toString() ?? '') ?? widget.car.price.toDouble();
        final paymentMethod = (order['payment_method'] ?? order['paymentMethod'] ?? _selectedPaymentMethod ?? 'COD').toString();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => PaymentSuccessScreen(
              orderAmount: orderAmount,
              paymentMethod: paymentMethod,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông tin đặt xe'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Car info summary
              Card(
                child: ListTile(
                  title: Text(widget.car.title),
                  subtitle: Text('${widget.car.make} ${widget.car.model} - ${widget.car.year}'),
                  trailing: Text(
                    '${(widget.car.price / 1000000000).toStringAsFixed(2)} tỷ',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              
              // Customer info form
              const Text(
                'Thông tin khách hàng',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Họ tên',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Vui lòng nhập họ tên';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Vui lòng nhập số điện thoại';
                  }
                  if (!RegExp(r'^\d{10}$').hasMatch(value)) {
                    return 'Số điện thoại không hợp lệ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Địa chỉ',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Vui lòng nhập địa chỉ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Payment method selection
              const Text(
                'Phương thức thanh toán',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              RadioListTile<String>(
                title: const Text('Thanh toán khi nhận xe (COD)'),
                value: 'COD',
                groupValue: _selectedPaymentMethod,
                onChanged: (value) => setState(() => _selectedPaymentMethod = value),
              ),
              RadioListTile<String>(
                title: const Text('Chuyển khoản (QR)'),
                value: 'TRANSFER',
                groupValue: _selectedPaymentMethod,
                onChanged: (value) => setState(() => _selectedPaymentMethod = value),
              ),
              const SizedBox(height: 24),

              // Submit button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _processPayment,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text(
                    'Xác nhận đặt xe',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}