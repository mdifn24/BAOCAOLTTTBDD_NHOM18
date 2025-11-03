import 'package:flutter/material.dart';
import 'order_history_screen.dart';

class OrderSuccessScreen extends StatelessWidget {
  final String message;
  const OrderSuccessScreen({super.key, this.message = 'Đặt hàng thành công!'});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hoàn tất')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 96),
              const SizedBox(height: 16),
              Text(message, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const OrderHistoryScreen(),
                    ),
                    (route) => false,
                  );
                },
                child: const Text('Xem lịch sử đơn hàng'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
