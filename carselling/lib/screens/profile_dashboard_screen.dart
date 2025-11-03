import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/app_drawer.dart';

class ProfileDashboardScreen extends StatelessWidget {
  const ProfileDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      drawer: const AppDrawer(),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Chỉnh sửa hồ sơ'),
            onTap: () => Navigator.of(context).pushNamed('/profile/edit'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Đơn hàng của tôi'),
            onTap: () => Navigator.of(context).pushNamed('/profile/orders'),
          ),
          ListTile(
            leading: const Icon(Icons.support_agent),
            title: const Text('Hỗ trợ'),
            onTap: () => Navigator.of(context).pushNamed('/profile/support'),
          ),
          ListTile(
            leading: const Icon(Icons.lock),
            title: const Text('Đổi mật khẩu'),
            onTap: () => Navigator.of(context).pushNamed('/change-password'),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: ElevatedButton.icon(
              onPressed: () async {
                await AuthService.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
              },
              icon: const Icon(Icons.exit_to_app),
              label: const Text('Đăng xuất'),
            ),
          ),
        ],
      ),
    );
  }
}