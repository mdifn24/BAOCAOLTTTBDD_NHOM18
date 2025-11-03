import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';

class UserSalesScreen extends StatefulWidget {
  final User user;
  const UserSalesScreen({required this.user, super.key});

  @override
  State<UserSalesScreen> createState() => _UserSalesScreenState();
}

class _UserSalesScreenState extends State<UserSalesScreen> {
  late Future<List<AdminSale>> _salesFuture;

  @override
  void initState() {
    super.initState();
    _salesFuture = AdminApiService.getUserSales(widget.user.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Lịch sử mua: ${widget.user.username}')),
      body: FutureBuilder<List<AdminSale>>(
        future: _salesFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Lỗi: ${snap.error}'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _salesFuture = AdminApiService.getUserSales(widget.user.id);
                    });
                  },
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          );
          final sales = snap.data ?? [];
          if (sales.isEmpty) return const Center(child: Text('Chưa có lịch sử mua hàng'));
          return ListView.builder(
            itemCount: sales.length,
            itemBuilder: (context, i) {
              final s = sales[i];
              // Format amount and date; intentionally do not show any 'status' field here
              final amountStr = (s.amount).toString();
              String dateStr = s.soldAt;
              try {
                // Try to parse ISO8601 date if available and format shorter
                final dt = DateTime.parse(s.soldAt);
                dateStr = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
              } catch (_) {}

              return ListTile(
                title: Text(s.carTitle ?? 'Xe #${s.carId}'),
                subtitle: Text('Số tiền: $amountStr    Ngày: $dateStr'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.redAccent),
                  tooltip: 'Xóa đơn hàng',
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Xác nhận xóa'),
                        content: const Text('Bạn có chắc muốn xóa đơn hàng này? Hành động không thể hoàn tác.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Hủy')),
                          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Xóa')),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      try {
                        await AdminApiService.deleteOrder(s.id);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa đơn hàng')));
                        setState(() {
                          _salesFuture = AdminApiService.getUserSales(widget.user.id);
                        });
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi khi xóa: $e')));
                      }
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
