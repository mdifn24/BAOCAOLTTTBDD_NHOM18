import 'package:flutter/material.dart';
import 'order_history_screen.dart';

class PaymentSuccessScreen extends StatelessWidget {
  final double orderAmount;
  final String paymentMethod;

  const PaymentSuccessScreen({
    super.key,
    required this.orderAmount,
    required this.paymentMethod,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.check_circle_outline,
              color: Colors.green,
              size: 100,
            ),
            const SizedBox(height: 24),
            const Text(
              'Đặt xe thành công!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Số tiền: ${orderAmount.toStringAsFixed(0)} VNĐ',
              style: const TextStyle(fontSize: 18),
            ),
            Text(
              'Phương thức: ${paymentMethod == 'COD' ? 'Thanh toán khi nhận xe' : 'Chuyển khoản'}',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                // Navigate directly to the OrderHistoryScreen and clear previous routes to
                // avoid any route-name resolution issues. This ensures we land exactly on
                // the user's order history screen regardless of routing setup.
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
                  (Route<dynamic> route) => false,
                );
              },
              child: const Text('Xem lịch sử đơn hàng'),
            ),
          ],
        ),
      ),
    );
  }
}