import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';

class UserSalesHistoryScreen extends StatefulWidget {
  final User user;
  const UserSalesHistoryScreen({super.key, required this.user});

  @override
  State<UserSalesHistoryScreen> createState() => _UserSalesHistoryScreenState();
}

class _UserSalesHistoryScreenState extends State<UserSalesHistoryScreen> {
  bool _loading = true;
  String? _error;
  List<AdminSale> _sales = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final s = await AdminApiService.getUserSales(widget.user.id);
      setState(() { _sales = s; });
    } catch (e) {
      setState(() { _error = e.toString(); });
    } finally {
      setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Lịch sử mua hàng: ${widget.user.username}')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text('Lỗi: $_error'))
                : _sales.isEmpty
                    ? const Center(child: Text('Không có đơn hàng'))
                    : ListView.separated(
                        itemCount: _sales.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (context, index) {
                          final s = _sales[index];
                          return ListTile(
                            title: Text(s.carTitle ?? 'Xe #${s.carId}'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Người mua: ${widget.user.fullName.isNotEmpty ? widget.user.fullName : widget.user.username}'),
                                const SizedBox(height: 4),
                                Text('Ngày: ${s.soldAt}'),
                                Text('Số tiền: ${s.amount.toStringAsFixed(0)}'),
                              ],
                            ),
                            trailing: Text('#${s.id}'),
                            isThreeLine: true,
                          );
                        },
                      ),
      ),
    );
  }
}
