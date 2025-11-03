import 'package:flutter/material.dart';
import '../models/order.dart';
import '../services/order_service.dart';
import '../services/auth_service.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<Order> _orders = [];
  bool _isLoading = true;
  Set<int> _deletingOrders = {}; // Track orders being deleted

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  void _showLoginDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.pushReplacementNamed(context, '/login');
            },
            child: const Text('Đăng nhập'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
       // Verify token first
       final token = await AuthService.getToken();
       if (token == null) {
         _showLoginDialog('Chưa đăng nhập', 'Vui lòng đăng nhập để xem đơn hàng.');
         return;
       }
     
      final orders = await OrderService.getOrders();
      if (!mounted) return;
      
      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      
      setState(() {
        _isLoading = false;
      });

       print('Error loading orders: $e'); // Add logging
       final message = e.toString().toLowerCase();
       if (message.contains('đăng nhập') || message.contains('phiên') || 
           message.contains('401') || message.contains('unauthorized')) {
         await AuthService.logout(); // Clear potentially invalid token
        _showLoginDialog('Phiên đăng nhập đã hết hạn', 'Vui lòng đăng nhập lại để xem đơn hàng.');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    }
  }

  Future<void> _handleDeleteOrder(Order order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc muốn xóa đơn hàng này? Hành động không thể hoàn tác.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy')
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.red,
            ),
            child: const Text('Xóa')
          ),
        ],
      ),
    );

    if (confirm == true) {
      // Show loading state
      setState(() {
        _deletingOrders.add(order.id);
      });

      try {
        final result = await OrderService.deleteOrder(order.id);
        if (!mounted) return;

        if (result.success) {
          // Optimistically remove the order from the local list so the UI
          // updates immediately without requiring a manual refresh.
          if (mounted) {
            setState(() {
              _orders.removeWhere((o) => o.id == order.id);
            });
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã xóa đơn hàng thành công'))
          );
          // Also refresh from server to ensure list is in sync
          await _loadOrders();
        } else {
          // Handle different error codes
          switch (result.code) {
            case 'AUTH_REQUIRED':
            case 'AUTH_EXPIRED':
              await AuthService.logout(); // Clear invalid token
              _showLoginDialog(
                'Yêu cầu đăng nhập',
                result.message
              );
              break;
            
            case 'NOT_ORDER_OWNER':
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: const Text('Bạn không có quyền xóa đơn hàng này'),
                backgroundColor: Colors.orange,
              ));
              break;

            case 'ORDER_NOT_FOUND':
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Đơn hàng không còn tồn tại'),
              ));
              await _loadOrders(); // Refresh list
              break;

            default:
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(result.message),
                backgroundColor: Colors.red,
              ));
          }
        }
      } finally {
        // Clear loading state
        if (mounted) {
          setState(() {
            _deletingOrders.remove(order.id);
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử đơn hàng'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pushReplacementNamed(context, '/home'),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? const Center(
                  child: Text('Chưa có đơn hàng nào'),
                )
              : RefreshIndicator(
                  onRefresh: _loadOrders,
                  child: ListView.builder(
                    itemCount: _orders.length,
                    itemBuilder: (context, index) {
                      final order = _orders[index];
                      return Card(
                        margin: const EdgeInsets.all(8),
                        child: ListTile(
                          title: Text(order.carTitle),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Số tiền: ${order.amount.toStringAsFixed(0)} VNĐ',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Phương thức thanh toán: ${order.paymentMethod}',
                              ),
                              Text(
                                'Ngày đặt: ${order.createdAt.toLocal().toString().split('.')[0]}',
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (order.status == 'pending' && order.paymentMethod == 'TRANSFER' && order.qrCode != null)
                                TextButton(
                                  onPressed: () {
                                    showDialog(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('Mã QR thanh toán'),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Image.network(order.qrCode!),
                                            const SizedBox(height: 16),
                                            Text(
                                              'Số tiền: ${order.amount.toStringAsFixed(0)} VNĐ',
                                            ),
                                          ],
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context),
                                            child: const Text('Đóng'),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                  child: const Text('Xem QR'),
                                ),
                              if (_deletingOrders.contains(order.id))
                                const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              else
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.redAccent),
                                  tooltip: 'Xóa đơn hàng',
                                  onPressed: () => _handleDeleteOrder(order),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}