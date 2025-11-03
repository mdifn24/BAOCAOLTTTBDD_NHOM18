import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../screens/car_list_screen.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: FutureBuilder<bool>(
        future: AuthService.isAdmin(),
        builder: (context, snapshot) {
          final isAdmin = snapshot.data == true;
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              const DrawerHeader(
                decoration: BoxDecoration(color: Colors.blue),
                child: Text('Menu', style: TextStyle(color: Colors.white, fontSize: 24)),
              ),
              if (isAdmin) ...[
                ListTile(
                  leading: const Icon(Icons.directions_car),
                  title: const Text('Quản lý xe'),
                  onTap: () {
                    Navigator.pop(context);
                    if (Navigator.of(context).mounted) {
                      Navigator.pushNamed(context, '/admin', arguments: {'initialTab': 0});
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.business),
                  title: const Text('Quản lý hãng xe'),
                  onTap: () {
                    Navigator.pop(context);
                    if (Navigator.of(context).mounted) {
                      Navigator.pushNamed(context, '/admin', arguments: {'initialTab': 1});
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.store),
                  title: const Text('Quản lý Showroom'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/admin', arguments: {'initialTab': 2});
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.people),
                  title: const Text('Quản lý Người dùng'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/admin', arguments: {'initialTab': 3});
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: const Text('Quản lý hỗ trợ'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/admin', arguments: {'initialTab': 4});
                  },
                ),
              ],
              if (!isAdmin) ...[
                ListTile(
                  leading: const Icon(Icons.account_circle),
                  title: const Text('Chỉnh sửa hồ sơ'),
                  onTap: () async {
                    Navigator.pop(context);
                    final result = await Navigator.pushNamed(context, '/profile/edit');
                    // Refresh if profile was updated (result == true)
                    if (result == true && context.mounted) {
                      final scaffoldState = Scaffold.of(context);
                      if (scaffoldState.hasDrawer) {
                        final parentState = scaffoldState.context.findAncestorStateOfType<CarListScreenState>();
                        if (parentState != null) {
                          print('Refreshing main screen after profile update'); // Debug log
                          await parentState.initUserRole();
                        }
                      }
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('Lịch sử đơn hàng'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/profile/orders');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: const Text('Hỗ trợ'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushNamed(context, '/profile/support');
                  },
                ),
              ],
              const Divider(height: 1, thickness: 1),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Đăng xuất'),
                onTap: () async {
                  await AuthService.logout();
                  if (!Navigator.of(context).mounted) return;
                  Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
