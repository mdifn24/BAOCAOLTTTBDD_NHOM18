import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/cart_item.dart';
import '../services/cart_service.dart';
import 'order_success_screen.dart';

class PaymentScreen extends StatefulWidget {
  final List<CartItem> items;
  final double total;

  const PaymentScreen({super.key, required this.items, required this.total});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtl = TextEditingController();
  final _phoneCtl = TextEditingController();
  final _addressCtl = TextEditingController();
  String _method = 'COD';
  String? _qrData;
  bool _isProcessing = false;

  @override
  void dispose() {
    _nameCtl.dispose();
    _phoneCtl.dispose();
    _addressCtl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isProcessing = true);

    final buyer = {
      'name': _nameCtl.text.trim(),
      'phone': _phoneCtl.text.trim(),
      'address': _addressCtl.text.trim(),
    };

    try {
      if (_method == 'TRANSFER') {
        // generate QR on server
        final qr = await CartService.generatePaymentQR(widget.total);
        setState(() => _qrData = qr);
      } else {
  // create order directly
  await CartService.createOrder(widget.items.map((e) => e.id).toList(), 'COD', customerInfo: buyer);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const OrderSuccessScreen()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _confirmTransfer() async {
    if (_qrData == null) return;
    // create order with qr code
    try {
      await CartService.createOrder(widget.items.map((e) => e.id).toList(), 'TRANSFER', customerInfo: {
        'name': _nameCtl.text.trim(),
        'phone': _phoneCtl.text.trim(),
        'address': _addressCtl.text.trim(),
      }, qrCode: _qrData);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const OrderSuccessScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _nameCtl,
                decoration: const InputDecoration(labelText: 'Họ và tên'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Vui lòng nhập tên' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtl,
                decoration: const InputDecoration(labelText: 'Số điện thoại'),
                keyboardType: TextInputType.phone,
                validator: (v) => v == null || v.trim().isEmpty ? 'Vui lòng nhập số điện thoại' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtl,
                decoration: const InputDecoration(labelText: 'Địa chỉ giao hàng'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Vui lòng nhập địa chỉ' : null,
              ),
              const SizedBox(height: 16),
              const Text('Phương thức thanh toán', style: TextStyle(fontWeight: FontWeight.bold)),
              RadioListTile<String>(
                title: const Text('Thanh toán khi nhận (COD)'),
                value: 'COD',
                groupValue: _method,
                onChanged: (v) => setState(() => _method = v!),
              ),
              RadioListTile<String>(
                title: const Text('Chuyển khoản (QR)'),
                value: 'TRANSFER',
                groupValue: _method,
                onChanged: (v) => setState(() => _method = v!),
              ),
              const SizedBox(height: 16),
              if (_isProcessing) const Center(child: CircularProgressIndicator()),
              if (_qrData != null)
                Column(
                  children: [
                    QrImageView(data: _qrData!, version: QrVersions.auto, size: 220.0),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _confirmTransfer, child: const Text('Xác nhận đã chuyển khoản')),
                  ],
                )
              else
                ElevatedButton(onPressed: _isProcessing ? null : _submit, child: const Text('Tiếp tục'))
            ],
          ),
        ),
      ),
    );
  }
}
