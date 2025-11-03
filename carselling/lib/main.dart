import 'package:flutter/material.dart';
import 'screens/car_list_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/order_history_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/change_password_screen.dart';
import 'screens/support_list_screen.dart';
import 'screens/create_support_screen.dart';
import 'screens/support_detail_screen.dart';
// Profile dashboard replaced by OrderHistoryScreen per request
import 'screens/admin/admin_dashboard_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Car Selling App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const CarListScreen(),
        '/cart': (context) => const CartScreen(),
  '/profile': (context) => const OrderHistoryScreen(),
        '/profile/edit': (context) => const ProfileScreen(),
        '/profile/orders': (context) => const OrderHistoryScreen(),
        '/profile/support': (context) => const SupportListScreen(),
        '/change-password': (context) => const ChangePasswordScreen(),
        '/support/new': (context) => const CreateSupportScreen(),
        '/support/details': (context) {
          final ticketId = ModalRoute.of(context)!.settings.arguments as int;
          return SupportDetailScreen(ticketId: ticketId);
        },
        '/admin': (context) {
          final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
          final initialTab = args != null && args['initialTab'] is int ? args['initialTab'] as int : 0;
          return AdminDashboardScreen(initialTab: initialTab);
        },
        '/admin/cars': (context) => AdminDashboardScreen(initialTab: 0),
        '/admin/makes': (context) => AdminDashboardScreen(initialTab: 1),
      },
    );
  }
}