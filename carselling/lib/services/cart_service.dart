import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/cart_item.dart';
import 'car_api_service.dart';
import 'auth_service.dart';

class CartService {
  static String get _baseUrl => CarApiService.baseUrl;

  // Lấy danh sách items trong giỏ hàng
  static Future<List<CartItem>> getCartItems() async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');

    final url = Uri.parse('$_baseUrl/api/cart');
    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.map((json) => CartItem.fromJson(json)).toList();
    } else {
      // Try to include server-provided message for easier debugging (e.g., 401 Unauthorized)
      String body = response.body;
      try {
        final parsed = json.decode(response.body);
        if (parsed is Map && parsed['message'] != null) body = parsed['message'];
      } catch (_) {}
      throw Exception('Không thể lấy giỏ hàng (HTTP ${response.statusCode}): $body');
    }
  }

  // Thêm xe vào giỏ hàng
  static Future<int?> addToCart(int carId) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');

    final url = Uri.parse('$_baseUrl/api/cart');
    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: json.encode({
        'car_id': carId,
      }),
    );

    if (response.statusCode != 201) {
      throw Exception('Không thể thêm vào giỏ hàng');
    }

    // try to return inserted id if provided
    try {
      final data = json.decode(response.body);
      if (data != null && data['id'] != null) return data['id'];
    } catch (_) {}
    return null;
  }

  // Xóa xe khỏi giỏ hàng
  static Future<void> removeFromCart(int cartItemId) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');

    final url = Uri.parse('$_baseUrl/api/cart/$cartItemId');
    final response = await http.delete(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode != 200) {
      throw Exception('Không thể xóa khỏi giỏ hàng');
    }
  }

  // Tạo mã QR cho thanh toán
  static Future<String> generatePaymentQR(double amount) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');

    final url = Uri.parse('$_baseUrl/api/payment/qr');
    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: json.encode({
        'amount': amount,
      }),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['qr_code'];
    } else {
      throw Exception('Không thể tạo mã QR');
    }
  }

  // Tạo đơn hàng mới
  static Future<Map<String, dynamic>> createOrder(
    List<int> cartItemIds,
    String paymentMethod, {
    String? qrCode,
    Map<String, String>? customerInfo,
  }) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');

    final url = Uri.parse('$_baseUrl/api/orders');
    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: json.encode({
        'cart_item_ids': cartItemIds,
        'payment_method': paymentMethod,
        'qr_code': qrCode,
        'customer_info': customerInfo,
      }),
    );

    if (response.statusCode != 201) {
      throw Exception('Không thể tạo đơn hàng');
    }

    return json.decode(response.body);
  }
}