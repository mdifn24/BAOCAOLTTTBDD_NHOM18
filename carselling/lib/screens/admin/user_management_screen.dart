import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
// revenue report removed; re-add when server/client are reimplemented
import 'user_sales_history_screen.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  late Future<List<User>> _usersFuture;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() {
      // Start requests
      _usersFuture = AdminApiService.getUsers();
    });
    try {
      await _usersFuture;
    } catch (e) {
      // Convert future to completed error so FutureBuilder can show error state
      setState(() {
        _usersFuture = Future.error(e);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi tải danh sách người dùng: $e')),
        );
      }
    }
  }
  // Role assignment UI removed

  Future<void> _toggleBlockUser(User user) async {
    try {
      await AdminApiService.blockUser(user.id, !user.isBlocked);
      _refreshData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              user.isBlocked
                  ? 'Đã mở khóa người dùng ${user.username}'
                  : 'Đã khóa người dùng ${user.username}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    }
  }

  // The per-user sales dialog was replaced by a full-screen sales history
  // screen (`UserSalesHistoryScreen`). The old helper was removed.

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý người dùng'),
        actions: [
          // Revenue report removed; uncomment and wire navigation after reimplementation
        ],
      ),
      body: FutureBuilder<List<User>>(
        future: _usersFuture,
        builder: (context, snapshot) {
        // Add an AppBar action via surrounding Scaffold when used in a route.
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text('Lỗi: ${snapshot.error}'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _refreshData,
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          );
        }

  final users = snapshot.data!;

        if (users.isEmpty) {
          return const Center(child: Text('Không có người dùng nào'));
        }

        return RefreshIndicator(
          onRefresh: () async => _refreshData(),
          child: ListView.builder(
            itemCount: users.length,
            itemBuilder: (context, index) {
              final user = users[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(user.username.isNotEmpty ? user.username[0].toUpperCase() : '?'),
                  ),
                  title: Text(user.fullName.isNotEmpty ? user.fullName : user.username),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.email),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        children: user.roles.map((role) {
                          return Chip(
                            label: Text(
                              role.name,
                              style: const TextStyle(fontSize: 12),
                            ),
                            backgroundColor: Colors.blue.withOpacity(0.1),
                            padding: EdgeInsets.zero,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton(
                      itemBuilder: (context) => [
                        // Phân quyền removed from UI
                        PopupMenuItem(
                          value: 'block',
                          child: Row(
                            children: [
                              Icon(
                                user.isBlocked
                                    ? Icons.lock_open
                                    : Icons.lock_person,
                                color: user.isBlocked ? Colors.green : Colors.red,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                user.isBlocked ? 'Mở khóa' : 'Khóa',
                                style: TextStyle(
                                  color: user.isBlocked ? Colors.green : Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'view_sales',
                          child: Row(
                            children: const [
                              Icon(Icons.history),
                              SizedBox(width: 8),
                              Text('Xem lịch sử đơn hàng'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: const [
                              Icon(Icons.delete, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Xóa tài khoản', style: TextStyle(color: Colors.red)),
                            ],
                          ),
                        ),
                        // Xóa lịch sử mua hàng removed from UI
                      ],
                      onSelected: (value) async {
                        switch (value) {
                          // role assignment removed
                          case 'block':
                            _toggleBlockUser(user);
                            break;
                          case 'view_sales':
                            // Navigate to full-screen sales history for better UX
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => UserSalesHistoryScreen(user: user)),
                            );
                            break;
                          case 'delete':
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Xác nhận xóa'),
                                content: Text('Bạn có chắc muốn xóa tài khoản "${user.username}"? Hành động này không thể hoàn tác.'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Hủy'),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Xóa'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              try {
                                await AdminApiService.deleteUser(user.id);
                                await _refreshData();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Đã xóa tài khoản thành công')),);
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Lỗi khi xóa user: $e')),
                                  );
                                }
                              }
                            }
                            break;
                          // delete user sales removed
                        }
                      },
                  ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
  }
}