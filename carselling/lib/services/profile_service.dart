import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/profile.dart';
import 'car_api_service.dart';
import 'auth_service.dart';

class ProfileService {
  static String get _baseUrl => CarApiService.baseUrl;
  static Profile? _currentProfile;
  static DateTime? _lastFetch;

  // Lấy profile từ cache nếu có
  static Profile? get currentProfile => _currentProfile;

  // Lấy thông tin profile từ server
  static Future<Profile> getProfile() async {
    // Kiểm tra cache (hiệu lực trong 5 phút)
    if (_currentProfile != null && _lastFetch != null) {
      final difference = DateTime.now().difference(_lastFetch!);
      if (difference.inMinutes < 5) {
        return _currentProfile!;
      }
    }

    final token = await AuthService.getToken();
    if (token == null) {
      throw Exception('Vui lòng đăng nhập để tiếp tục');
    }

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/auth/profile'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _currentProfile = Profile.fromJson(data);
        _lastFetch = DateTime.now();
        return _currentProfile!;
      } else {
        throw _handleError(response);
      }
    } catch (e) {
      throw Exception('Không thể tải thông tin hồ sơ: $e');
    }
  }

  // Cập nhật thông tin profile
  static Future<Profile> updateProfile({
    String? fullName,
    String? email,
    String? phoneNumber,
    String? address,
    File? avatar,
  }) async {
    final token = await AuthService.getToken();
    if (token == null) {
      throw Exception('Vui lòng đăng nhập để tiếp tục');
    }

    try {
      final uri = Uri.parse('$_baseUrl/api/auth/profile');
      
      if (avatar == null) {
        // Cập nhật thông tin cơ bản
        final response = await http.put(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: json.encode({
            if (fullName != null) 'full_name': fullName,
            if (email != null) 'email': email,
            if (phoneNumber != null) 'phone_number': phoneNumber,
            if (address != null) 'address': address,
          }),
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          _currentProfile = Profile.fromJson(data);
          _lastFetch = DateTime.now();
          return _currentProfile!;
        } else {
          throw _handleError(response);
        }
      } else {
        // Cập nhật có avatar
        final request = http.MultipartRequest('PUT', uri)
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'application/json';

        // Thêm các trường thông tin
        if (fullName != null) request.fields['full_name'] = fullName;
        if (email != null) request.fields['email'] = email;
        if (phoneNumber != null) request.fields['phone_number'] = phoneNumber;
        if (address != null) request.fields['address'] = address;

        // Thêm file avatar
        request.files.add(await http.MultipartFile.fromPath('avatar', avatar.path));

        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          _currentProfile = Profile.fromJson(data);
          _lastFetch = DateTime.now();
          return _currentProfile!;
        } else {
          throw _handleError(response);
        }
      }
    } catch (e) {
      throw Exception('Không thể cập nhật hồ sơ: $e');
    }
  }

  // Đổi mật khẩu
  static Future<void> changePassword(String currentPassword, String newPassword) async {
    final token = await AuthService.getToken();
    if (token == null) {
      throw Exception('Vui lòng đăng nhập để tiếp tục');
    }

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/auth/change-password'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'current_password': currentPassword,
          'new_password': newPassword,
        }),
      );

      if (response.statusCode != 200) {
        throw _handleError(response);
      }
    } catch (e) {
      throw Exception('Không thể đổi mật khẩu: $e');
    }
  }

  // Xử lý lỗi từ response
  static Exception _handleError(http.Response response) {
    try {
      final error = json.decode(response.body);
      return Exception(error['message'] ?? error['error'] ?? 'Lỗi không xác định');
    } catch (_) {
      return Exception('Lỗi server (${response.statusCode})');
    }
  }

  // Clear cache khi logout
  static void clearCache() {
    _currentProfile = null;
    _lastFetch = null;
  }
}