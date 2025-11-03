import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/order.dart';
import 'car_api_service.dart';
import 'auth_service.dart';

class OrderDeleteResponse {
  final bool success;
  final String message;
  final String? code;

  OrderDeleteResponse({
    required this.success,
    required this.message,
    this.code,
  });

  factory OrderDeleteResponse.fromJson(Map<String, dynamic> json) {
    // Some server responses may not include a 'status' field. Treat common
    // shapes as success when we see a deleted count > 0 or a message that
    // indicates deletion.
    bool success = false;
    try {
      if (json.containsKey('status')) {
        success = json['status'] == 'success';
      }
    } catch (_) {}
    try {
      if (!success && json.containsKey('deleted')) {
        final d = json['deleted'];
        if (d is int && d > 0) success = true;
        if (d is String && int.tryParse(d) != null && int.parse(d) > 0) success = true;
      }
    } catch (_) {}
    try {
      if (!success && json.containsKey('message')) {
        final msg = (json['message'] ?? '').toString().toLowerCase();
        if (msg.contains('deleted') || msg.contains('đã xóa') || msg.contains('deleted (dev unauth)')) success = true;
      }
    } catch (_) {}

    return OrderDeleteResponse(
      success: success,
      message: json['message'] ?? 'Không có thông báo',
      code: json['code'],
    );
  }
}

class OrderService {
  static String get _baseUrl => CarApiService.baseUrl;

  // Lấy danh sách đơn hàng
  static Future<List<Order>> getOrders() async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Vui lòng đăng nhập để xem đơn hàng');

    final url = Uri.parse('$_baseUrl/api/orders');
    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.map((json) => Order.fromJson(json)).toList();
    } else if (response.statusCode == 401) {
      throw Exception('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');
    } else {
      throw Exception('Không thể tải danh sách đơn hàng');
    }
  }

  // Lấy chi tiết đơn hàng
  static Future<Order> getOrder(int orderId) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Vui lòng đăng nhập để xem đơn hàng');

    final url = Uri.parse('$_baseUrl/api/orders/$orderId');
    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return Order.fromJson(data);
    } else if (response.statusCode == 401) {
      throw Exception('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');
    } else if (response.statusCode == 404) {
      throw Exception('Không tìm thấy đơn hàng này');
    } else {
      throw Exception('Không thể tải thông tin đơn hàng');
    }
  }

  // Xóa đơn hàng với response mới
  static Future<OrderDeleteResponse> deleteOrder(int orderId) async {
    final token = await AuthService.getToken();
    if (token == null) {
      return OrderDeleteResponse(
        success: false,
        message: 'Vui lòng đăng nhập để thực hiện chức năng này',
        code: 'AUTH_REQUIRED'
      );
    }

    // Diagnostic: log the token (masked) and header being sent to server
    try {
      final short = token.length > 20 ? token.substring(0, 20) + '...' : token;
      print('OrderService.deleteOrder - using token: $short');
      print('OrderService.deleteOrder - Authorization header: Bearer $short');
    } catch (_) {}

    final url = Uri.parse('$_baseUrl/api/orders/$orderId');
    try {
      final response = await http.delete(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      // Diagnostic: log status and body to help debug auth/response issues
      try {
        print('OrderService.deleteOrder - response status: ${response.statusCode}');
        print('OrderService.deleteOrder - response body: ${response.body}');
      } catch (_) {}

      // Parse response body
      Map<String, dynamic> body = {};
      try {
        if (response.body.isNotEmpty) {
          body = json.decode(response.body);
        }
      } catch (e) {
        print('Warning: Could not parse response body: ${response.body}');
      }

      // Handle different status codes
      switch (response.statusCode) {
        case 200:
          return OrderDeleteResponse.fromJson(body);
          
        case 401:
          return OrderDeleteResponse(
            success: false,
            message: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
            code: 'AUTH_EXPIRED'
          );

        case 403:
          return OrderDeleteResponse(
            success: false,
            message: body['message'] ?? 'Bạn không có quyền xóa đơn hàng này',
            code: body['code'] ?? 'PERMISSION_DENIED'
          );

        case 404:
          return OrderDeleteResponse(
            success: false,
            message: body['message'] ?? 'Không tìm thấy đơn hàng này',
            code: body['code'] ?? 'ORDER_NOT_FOUND'
          );

        default:
          return OrderDeleteResponse(
            success: false,
            message: body['message'] ?? 'Đã xảy ra lỗi khi xóa đơn hàng',
            code: body['code'] ?? 'UNKNOWN_ERROR'
          );
      }
    } catch (e) {
      return OrderDeleteResponse(
        success: false,
        message: 'Lỗi kết nối: ${e.toString()}',
        code: 'NETWORK_ERROR'
      );
    }
  }
}