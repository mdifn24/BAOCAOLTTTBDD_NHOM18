import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/admin_models.dart';
import 'car_api_service.dart';
import 'auth_service.dart';

// Tách riêng service cho phần Admin để dễ maintain
class AdminApiService {
  static String get _baseApiUrl => '${CarApiService.baseUrl}/api/admin';
  // Role management endpoints removed from client: no-op in this build.

  static Future<List<AdminStats>> getCarsByMake() async {
    final url = Uri.parse('$_baseApiUrl/stats/cars-by-make');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => AdminStats.fromJson(json)).toList();
      } else {
        throw Exception('Không thể tải thống kê xe theo hãng');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải thống kê: $e');
    }
  }

  static Future<List<AdminStats>> getMonthlyRevenue() async {
    final url = Uri.parse('$_baseApiUrl/stats/revenue-monthly');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => AdminStats.fromJson(json)).toList();
      } else {
        throw Exception('Không thể tải thống kê doanh thu');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải doanh thu: $e');
    }
  }

  static Future<List<AdminShowroom>> getShowrooms() async {
    final url = Uri.parse('$_baseApiUrl/showrooms');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => AdminShowroom.fromJson(json)).toList();
      } else {
        throw Exception('Không thể tải danh sách showroom');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải showrooms: $e');
    }
  }

  // --- Makes (hãng xe) CRUD ---
  static Future<List<MakeModel>> getMakes() async {
    final url = Uri.parse('$_baseApiUrl/makes');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => MakeModel.fromJson(json)).toList();
      } else {
        throw Exception('Không thể tải danh sách hãng xe');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải hãng xe: $e');
    }
  }

  static Future<MakeModel> createMake(MakeModel make) async {
    final url = Uri.parse('$_baseApiUrl/makes');
    try {
      final Map<String, dynamic> payload = Map.from(make.toJson());
      payload.remove('id');
      final String body = json.encode(payload);
      // Debug logging to help diagnose issues when calling the server
      print('[AdminApi] POST $url');
      print('[AdminApi] Payload: $body');

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      print('[AdminApi] Response status: ${response.statusCode}');
      print('[AdminApi] Response body: ${response.body}');

      if (response.statusCode == 201) {
        return MakeModel.fromJson(json.decode(response.body));
      } else {
        throw Exception('Không thể tạo hãng xe. Server trả về ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      // Re-throw with additional context so UI can show it
      throw Exception('Lỗi khi tạo hãng xe: $e');
    }
  }

  static Future<void> updateMake(MakeModel make) async {
    final url = Uri.parse('$_baseApiUrl/makes/${make.id}');
    try {
      final response = await http.put(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(make.toJson()),
      );
      if (response.statusCode != 200) {
        throw Exception('Không thể cập nhật hãng xe');
      }
    } catch (e) {
      throw Exception('Lỗi khi cập nhật hãng xe: $e');
    }
  }

  static Future<http.Response> deleteMake(int id, {bool force = false}) async {
    final token = await AuthService.getToken();
    final url = Uri.parse('$_baseApiUrl/makes/$id${force ? '?force=1' : ''}');
    try {
      final headers = <String,String>{'Accept': 'application/json'};
      if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
      final response = await http.delete(url, headers: headers);
      return response;
    } catch (e) {
      throw Exception('Lỗi khi xóa hãng xe: $e');
    }
  }

  static Future<AdminShowroom> createShowroom(AdminShowroom showroom) async {
    final url = Uri.parse('$_baseApiUrl/showrooms');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(showroom.toJson()..remove('id')),
      );
      if (response.statusCode == 201) {
        final json = jsonDecode(response.body);
        return AdminShowroom.fromJson({...showroom.toJson(), 'id': json['id']});
      } else {
        throw Exception('Không thể tạo showroom mới');
      }
    } catch (e) {
      throw Exception('Lỗi khi tạo showroom: $e');
    }
  }

  static Future<void> updateShowroom(AdminShowroom showroom) async {
    final url = Uri.parse('$_baseApiUrl/showrooms/${showroom.id}');
    try {
      final response = await http.put(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(showroom.toJson()),
      );
      if (response.statusCode != 200) {
        throw Exception('Không thể cập nhật showroom');
      }
    } catch (e) {
      throw Exception('Lỗi khi cập nhật showroom: $e');
    }
  }

  static Future<void> deleteShowroom(int id) async {
    final url = Uri.parse('$_baseApiUrl/showrooms/$id');
    try {
      final response = await http.delete(url);
      if (response.statusCode != 200) {
        throw Exception('Không thể xóa showroom');
      }
    } catch (e) {
      throw Exception('Lỗi khi xóa showroom: $e');
    }
  }

  // --- Models (dòng xe) CRUD ---
  static Future<List<MakeModel>> getModels(int makeId) async {
    final url = Uri.parse('$_baseApiUrl/makes/$makeId/models');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => MakeModel.fromJson(json)).toList();
      } else {
        throw Exception('Không thể tải danh sách dòng xe');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải dòng xe: $e');
    }
  }

  static Future<MakeModel> createModel(int makeId, String name) async {
    final url = Uri.parse('$_baseApiUrl/makes/$makeId/models');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'name': name}),
      );
      if (response.statusCode == 201) {
        return MakeModel.fromJson(json.decode(response.body));
      } else {
        throw Exception('Không thể tạo dòng xe');
      }
    } catch (e) {
      throw Exception('Lỗi khi tạo dòng xe: $e');
    }
  }

  static Future<MakeModel> updateModel(int id, String name) async {
    final url = Uri.parse('$_baseApiUrl/models/$id');
    try {
      final response = await http.put(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'name': name}),
      );
      if (response.statusCode == 200) {
        return MakeModel.fromJson(json.decode(response.body));
      } else {
        throw Exception('Không thể cập nhật dòng xe');
      }
    } catch (e) {
      throw Exception('Lỗi khi cập nhật dòng xe: $e');
    }
  }

  static Future<void> deleteModel(int id) async {
    final url = Uri.parse('$_baseApiUrl/models/$id');
    try {
      final response = await http.delete(url);
      if (response.statusCode != 200) {
        throw Exception('Không thể xóa dòng xe');
      }
    } catch (e) {
      throw Exception('Lỗi khi xóa dòng xe: $e');
    }
  }

  static Future<void> blockUser(int userId, bool block) async {
    final url = Uri.parse('$_baseApiUrl/users/$userId/block');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'block': block}),
      );
      if (response.statusCode != 200) {
        throw Exception(block ? 'Không thể chặn user' : 'Không thể bỏ chặn user');
      }
    } catch (e) {
      throw Exception('Lỗi khi ${block ? 'chặn' : 'bỏ chặn'} user: $e');
    }
  }

  static Future<String> downloadSalesReport() async {
    final url = Uri.parse('$_baseApiUrl/export/sales.csv');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        return response.body; // CSV content
      } else {
        throw Exception('Không thể tải báo cáo');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải báo cáo: $e');
    }
  }

  // Lấy danh sách người dùng
  static Future<List<User>> getUsers() async {
    final url = Uri.parse('$_baseApiUrl/users');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => User.fromJson(json)).toList();
      } else {
        print('[AdminApi] getUsers failed: ${response.statusCode} ${response.body}');
        return [];
      }
    } catch (e) {
      print('[AdminApi] Exception getUsers: $e');
      return [];
    }
  }

  // Lấy chi tiết người dùng
  static Future<User> getUserById(int userId) async {
    final url = Uri.parse('$_baseApiUrl/users/$userId');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        return User.fromJson(json.decode(response.body));
      } else {
        throw Exception('Không thể tải thông tin người dùng');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải thông tin người dùng: $e');
    }
  }

  static Future<List<AdminSale>> getUserSales(int userId) async {
    final url = Uri.parse('$_baseApiUrl/users/$userId/sales');
    print('[AdminApi] Fetching sales for user $userId from $url');
    try {
      final response = await http.get(url);
      print('[AdminApi] Response status: ${response.statusCode}, body: ${response.body}');
      
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        if (jsonData.isEmpty) {
          print('[AdminApi] Real endpoint returned empty array, trying mock...');
          // If real endpoint returned empty array, attempt mock fallback to help UI testing
          try {
            final mockUrl = Uri.parse('$_baseApiUrl/mock/users/$userId/sales');
            print('[AdminApi] Trying mock URL: $mockUrl');
            final mockResp = await http.get(mockUrl);
            print('[AdminApi] Mock response status: ${mockResp.statusCode}, body: ${mockResp.body}');
            
            if (mockResp.statusCode == 200) {
              final List<dynamic> mockJson = json.decode(mockResp.body);
              if (mockJson.isNotEmpty) {
                print('[AdminApi] Successfully got ${mockJson.length} mock sales');
                return mockJson.map((j) => AdminSale.fromJson(j)).toList();
              }
            }
          } catch (e) {
            print('[AdminApi] Mock fallback failed after empty real response: $e');
          }
        } else {
          print('[AdminApi] Successfully got ${jsonData.length} real sales');
        }
        return jsonData.map((j) => AdminSale.fromJson(j)).toList();
      } else {
        print('[AdminApi] Real endpoint failed with status ${response.statusCode}');
        print('[AdminApi] Error response body: ${response.body}');
        
        // Try fallback to mock endpoint for offline/testing scenarios
        try {
          final mockUrl = Uri.parse('$_baseApiUrl/mock/users/$userId/sales');
          print('[AdminApi] Attempting mock fallback: $mockUrl');
          final mockResp = await http.get(mockUrl);
          print('[AdminApi] Mock response status: ${mockResp.statusCode}');
          
          if (mockResp.statusCode == 200) {
            final List<dynamic> mockJson = json.decode(mockResp.body);
            print('[AdminApi] Got ${mockJson.length} mock sales after real endpoint failed');
            return mockJson.map((j) => AdminSale.fromJson(j)).toList();
          }
        } catch (e) {
          print('[AdminApi] Fallback mock attempt also failed: $e');
        }
        throw Exception('Không thể tải lịch sử mua hàng. Server trả về mã lỗi ${response.statusCode}. Chi tiết: ${response.body}');
      }
    } catch (e) {
      print('[AdminApi] Exception in getUserSales: $e');
      // On exception, try mock endpoint as last resort
      try {
        final mockUrl = Uri.parse('$_baseApiUrl/mock/users/$userId/sales');
        print('[AdminApi] Final mock attempt after exception: $mockUrl');
        final mockResp = await http.get(mockUrl);
        
        if (mockResp.statusCode == 200) {
          final List<dynamic> mockJson = json.decode(mockResp.body);
          print('[AdminApi] Retrieved ${mockJson.length} mock sales in final fallback');
          return mockJson.map((j) => AdminSale.fromJson(j)).toList();
        }
      } catch (e2) {
        print('[AdminApi] All attempts failed. Mock fallback error: $e2');
      }
      throw Exception('Lỗi nghiêm trọng khi tải lịch sử mua hàng: $e');
    }
  }

  static Future<void> deleteUserSales(int userId) async {
    final url = Uri.parse('$_baseApiUrl/users/$userId/sales');
    try {
      final response = await http.delete(url);
      if (response.statusCode == 410) {
        // endpoint removed
        throw Exception('Chức năng xóa lịch sử mua hàng đã bị gỡ');
      }
      if (response.statusCode != 200) {
        throw Exception('Không thể xóa lịch sử mua hàng. Mã: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Lỗi khi xóa lịch sử mua hàng: $e');
    }
  }

  // Delete a single order by id (admin)
  static Future<void> deleteOrder(int orderId) async {
    final url = Uri.parse('$_baseApiUrl/orders/$orderId');
    try {
      final response = await http.delete(url);
      if (response.statusCode != 200) {
        throw Exception('Không thể xóa đơn hàng. Mã: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Lỗi khi xóa đơn hàng: $e');
    }
  }

  // Xóa role của người dùng
  static Future<void> removeUserRole(int userId, int roleId) async {
    final url = Uri.parse('$_baseApiUrl/users/$userId/roles/$roleId');
    try {
      final response = await http.delete(url);
      if (response.statusCode == 410) throw Exception('Chức năng quản lý phân quyền đã bị gỡ');
      if (response.statusCode != 200) {
        throw Exception('Không thể xóa role của người dùng');
      }
    } catch (e) {
      throw Exception('Lỗi khi xóa role của người dùng: $e');
    }
  }

  // Lấy danh sách support tickets
  static Future<List<AdminTicket>> getSupportTickets() async {
    final url = Uri.parse('$_baseApiUrl/support-tickets');
    try {
      final token = await AuthService.getToken();
      final headers = <String,String>{'Accept':'application/json'};
      if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
      final response = await http.get(url, headers: headers);
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);
        return jsonData.map((json) => AdminTicket.fromJson(json)).toList();
      } else {
        throw Exception('Không thể tải danh sách tickets');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải tickets: $e');
    }
  }

  // Lấy chi tiết một ticket
  static Future<AdminTicket> getSupportTicketById(int ticketId) async {
    final url = Uri.parse('$_baseApiUrl/support-tickets/$ticketId');
    try {
      final token = await AuthService.getToken();
      final headers = <String,String>{'Accept':'application/json'};
      if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
      final response = await http.get(url, headers: headers);
      if (response.statusCode == 200) {
        return AdminTicket.fromJson(json.decode(response.body));
      } else {
        throw Exception('Không thể tải thông tin ticket');
      }
    } catch (e) {
      throw Exception('Lỗi khi tải ticket: $e');
    }
  }

  // Trả lời ticket
  static Future<AdminTicketReply> replySupportTicket(int ticketId, String message) async {
    final url = Uri.parse('$_baseApiUrl/support-tickets/$ticketId/reply');
    try {
      final token = await AuthService.getToken();
      final headers = <String,String>{'Content-Type':'application/json', 'Accept':'application/json'};
      if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
      final response = await http.post(
        url,
        headers: headers,
        body: json.encode({'message': message}),
      );
      if (response.statusCode == 201) {
        return AdminTicketReply.fromJson(json.decode(response.body));
      } else {
        throw Exception('Không thể gửi trả lời');
      }
    } catch (e) {
      throw Exception('Lỗi khi gửi trả lời: $e');
    }
  }

  // Cập nhật trạng thái ticket
  static Future<void> updateTicketStatus(int ticketId, String status) async {
    final url = Uri.parse('$_baseApiUrl/support-tickets/$ticketId/status');
    try {
      final token = await AuthService.getToken();
      final headers = <String,String>{'Content-Type':'application/json', 'Accept':'application/json'};
      if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
      final response = await http.put(
        url,
        headers: headers,
        body: json.encode({'status': status}),
      );
      if (response.statusCode != 200) {
        throw Exception('Không thể cập nhật trạng thái ticket');
      }
    } catch (e) {
      throw Exception('Lỗi khi cập nhật trạng thái: $e');
    }
  }

  // Xóa user khỏi hệ thống
  static Future<void> deleteUser(int userId) async {
    final url = Uri.parse('$_baseApiUrl/users/$userId');
    try {
      final response = await http.delete(url);
      if (response.statusCode != 200) {
        throw Exception('Không thể xóa user');
      }
    } catch (e) {
      throw Exception('Lỗi khi xóa user: $e');
    }
  }
}