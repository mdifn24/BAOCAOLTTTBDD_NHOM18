// Lightweight user/profile service implementation

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'car_api_service.dart';

class UserService {
  static final _storage = const FlutterSecureStorage();

  // Check whether the backend is reachable
  static Future<bool> checkServerConnection() async {
    return await CarApiService.checkConnection();
  }

  // Retrieve the current user's profile from the API.
  // Returns a Map<String, dynamic> representing the user data.
  static Future<Map<String, dynamic>> getProfile() async {
    final token = await _storage.read(key: 'user_token');
    if (token == null) throw Exception('Chưa đăng nhập');

    try {
      final url = Uri.parse('${CarApiService.baseUrl}/api/user/profile');
      final resp = await http.get(url, headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = json.decode(resp.body);
        if (data is Map<String, dynamic>) return data;
        throw Exception('Dữ liệu profile không đúng định dạng');
      }
      if (resp.statusCode == 401) throw Exception('Unauthorized');
      throw Exception('Failed to load profile: ${resp.statusCode}');
    } catch (e) {
      throw Exception('Error getting profile: $e');
    }
  }

  // Update profile with provided fields. If avatar is provided, performs a
  // multipart upload, otherwise sends JSON.
  static Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data, {File? avatar}) async {
    final uri = Uri.parse('${CarApiService.baseUrl}/api/user/profile');
    final token = await _storage.read(key: 'user_token');
    if (token == null) throw Exception('Chưa đăng nhập');

    try {
      if (avatar == null) {
        final resp = await http.put(uri,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token'
            },
            body: json.encode(data)).timeout(const Duration(seconds: 10));

        if (resp.statusCode == 200) {
          final responseData = json.decode(resp.body);
          if (responseData is Map<String, dynamic>) {
            return responseData; // Return the response data
          }
          throw Exception('Invalid response format');
        }
        throw Exception('Failed to update profile: ${resp.statusCode}');
      }

      print('Uploading avatar from path: ${avatar.path}');
      
      final request = http.MultipartRequest('PUT', uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.fields.addAll(data.map((k, v) => MapEntry(k, v.toString())));
      request.files.add(await http.MultipartFile.fromPath('avatar', avatar.path));

      print('Sending multipart request with fields: ${request.fields}');
      
      final streamed = await request.send();
      final resp = await http.Response.fromStream(streamed);
      print('Profile update response status: ${resp.statusCode}');
      print('Response body: ${resp.body}');
      
      if (resp.statusCode == 200) {
        final responseData = json.decode(resp.body);
        print('Parsed response data: $responseData');
        if (responseData is Map<String, dynamic>) {
          // Store the avatar URL immediately after successful upload
          if (responseData['avatar_url'] != null) {
            await _storage.write(key: 'avatar_url', value: responseData['avatar_url']);
            print('Stored avatar_url: ${responseData['avatar_url']}');
          }
          return responseData;
        }
        throw Exception('Invalid response format');
      }
      throw Exception('Failed to update profile (multipart): ${resp.statusCode}');
    } catch (e) {
      throw Exception('Error updating profile: $e');
    }
  }

  // Change password endpoint
  static Future<void> changePassword(String oldPassword, String newPassword) async {
    final uri = Uri.parse('${CarApiService.baseUrl}/api/auth/change-password');
    final token = await _storage.read(key: 'user_token');
    if (token == null) throw Exception('Chưa đăng nhập');
    try {
      final resp = await http.post(uri,
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token'
          },
          body: json.encode({'current_password': oldPassword, 'new_password': newPassword})).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) return;
      if (resp.statusCode == 400) {
        try {
          final j = json.decode(resp.body);
          throw Exception(j['message'] ?? 'Invalid request');
        } catch (_) {
          throw Exception('Invalid request');
        }
      }
      throw Exception('Failed to change password: ${resp.statusCode}');
    } catch (e) {
      // Re-throw original exception where possible so caller can present
      // a clean message (avoid double-wrapping into 'Error changing password: ...').
      if (e is Exception) rethrow;
      throw Exception(e.toString());
    }
  }
}
