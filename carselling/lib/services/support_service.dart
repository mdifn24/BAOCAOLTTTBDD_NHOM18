import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/support.dart';
import 'car_api_service.dart';
import 'auth_service.dart';

class SupportService {
  static String get _baseUrl => CarApiService.baseUrl;

  // Lấy danh sách ticket hỗ trợ của user
  static Future<List<Support>> getTickets() async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');
    final url = Uri.parse('$_baseUrl/api/support');
    final response = await http.get(url, headers: {
      'Authorization': 'Bearer $token',
    });
    if (response.statusCode == 200) {
      return supportFromJson(response.body);
    } else {
      throw Exception('Không thể lấy danh sách ticket');
    }
  }

  // Tạo ticket hỗ trợ mới
  static Future<Support> createTicket(String subject, String message) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');
    final url = Uri.parse('$_baseUrl/api/support');
    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: json.encode({
        'subject': subject,
        'message': message,
      }),
    );
    if (response.statusCode == 201) {
      return Support.fromJson(json.decode(response.body));
    } else {
      throw Exception('Không thể tạo ticket');
    }
  }

  // Lấy chi tiết một ticket
  static Future<Support> getTicket(int ticketId) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');
    final url = Uri.parse('$_baseUrl/api/support/$ticketId');
    final response = await http.get(url, headers: {
      'Authorization': 'Bearer $token',
    });
    if (response.statusCode == 200) {
      return Support.fromJson(json.decode(response.body));
    } else {
      throw Exception('Không thể lấy thông tin ticket');
    }
  }

  // User: reply to a ticket
  static Future<bool> replyToTicket(int ticketId, String message) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');
    final url = Uri.parse('$_baseUrl/api/support/$ticketId/reply');
    final response = await http.post(url, headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json'
    }, body: json.encode({ 'message': message }));
    return response.statusCode == 201;
  }

  // User: clear ticket status
  static Future<bool> clearTicketStatus(int ticketId) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');
    final url = Uri.parse('$_baseUrl/api/support/$ticketId/status');
    final response = await http.delete(url, headers: {
      'Authorization': 'Bearer $token',
    });
    return response.statusCode == 200;
  }

  // Xóa ticket hỗ trợ của user
  static Future<bool> deleteTicket(int ticketId) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception('Chưa đăng nhập');
    final url = Uri.parse('$_baseUrl/api/support/$ticketId');
    final response = await http.delete(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    // treat 200 as success; parse body for deleted count if present
    if (response.statusCode == 200) {
      try {
        final body = json.decode(response.body);
        if (body is Map && body.containsKey('deleted')) {
          final d = body['deleted'];
          if (d is int && d > 0) return true;
        }
      } catch (_) {}
      return true;
    }
    return false;
  }
}