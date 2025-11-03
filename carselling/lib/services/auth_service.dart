import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/admin_models.dart';
import 'car_api_service.dart';
import 'user_service.dart';

class AuthService {
  static String get _baseUrl => CarApiService.baseUrl;
  static const String _tokenKey = 'user_token';
  static User? _currentUser;
  static final _storage = const FlutterSecureStorage();
  
  // Add stream controller for user changes
  static final _userStreamController = StreamController<User?>.broadcast();
  static Stream<User?> get userStream => _userStreamController.stream;

  static User? get currentUser => _currentUser;

  static Future<void> init() async {
    final token = await getToken();
    if (token != null) {
      try {
        final userData = await UserService.getProfile();
        _currentUser = User.fromJson(userData);
      } catch (e) {
        print('Error initializing user: $e');
        // Don't throw - just continue without user data
      }
    }
  }

  static Future<void> login(String username, String password) async {
    final url = Uri.parse('$_baseUrl/api/auth/login');
    print('Login URL: $url'); // Debug log
    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json'
        },
        body: json.encode({
          'username': username,
          'password': password,
        }),
      );

      // Diagnostic: log response status and body for debugging token issues
      print('Login response status: ${response.statusCode}');
      try {
        print('Login response body: ${response.body}');
      } catch (_) {}

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // try to parse user if structure matches
        try {
          _currentUser = User.fromJson(data['user']);
        } catch (_) {
          _currentUser = null;
        }
        await _storage.write(key: _tokenKey, value: data['token']);
        // verify token was written
        try {
          final check = await _storage.read(key: _tokenKey);
          print('After login, stored token present: ${check != null}');
        } catch (e) {
          print('Error reading back token after write: $e');
        }
        // store is_admin flag if present from server response
        try {
          final isAdminFlag = (data['user'] != null && data['user']['is_admin'] == 1) || (data['is_admin'] == true);
          await _storage.write(key: 'is_admin', value: isAdminFlag ? '1' : '0');
        } catch (_) {}
        // (restored original behavior) do not auto-refresh avatar/store here
      } else {
        // Try to parse server-provided error message for better UX
        String errMsg = 'Đăng nhập thất bại';
        try {
          final data = json.decode(response.body);
          if (data != null && data is Map && data['message'] != null) {
            errMsg = data['message'];
          }
        } catch (_) {}

        throw Exception(errMsg);
      }
    } catch (e) {
      throw Exception('Lỗi khi đăng nhập: $e');
    }
  }

  static Future<void> logout() async {
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: 'is_admin');
      _currentUser = null;
    } catch (e) {
      throw Exception('Lỗi khi đăng xuất: $e');
    }
  }

  static Future<bool> isAdmin() async {
    if (_currentUser == null) {
      // Thử lấy token và kiểm tra
      final token = await getToken();
      if (token != null) {
        // Try to decode token payload and check roles claim
        try {
          final parts = token.split('.');
          if (parts.length == 3) {
            final payload = parts[1];
            String normalized = base64Normalize(payload);
            final decoded = utf8.decode(base64Url.decode(normalized));
            final map = json.decode(decoded);
            // If roles claim present, use it
            if (map['roles'] != null) {
              final roles = List.from(map['roles']);
              if (roles.any((r) => (r as String).toLowerCase() == 'admin')) return true;
            }
            // Fallback: if token contains username 'admin', consider admin
            if (map['username'] != null && (map['username'] as String).toLowerCase() == 'admin') return true;
          }
        } catch (_) {}
        // Final fallback: check stored is_admin flag
        try {
          final flag = await _storage.read(key: 'is_admin');
          if (flag == '1') return true;
        } catch (_) {}
        return false;
      }
      return false;
    }
    return _currentUser!.roles.any((role) => role.name.toLowerCase() == 'admin');
  }

  static String base64Normalize(String input) {
    // Make base64 string length multiple of 4
    final pad = input.length % 4;
    if (pad == 0) return input;
    return input + ('=' * (4 - pad));
  }

  static Future<String?> getUsername() async {
    // Always try to get the latest username from profile first
    try {
      final profile = await UserService.getProfile();
      if (profile['full_name'] != null && profile['full_name'].isNotEmpty) {
        // Update storage with latest name
        await _storage.write(key: 'username', value: profile['full_name']);
        return profile['full_name'];
      }
    } catch (_) {
      // If profile fetch fails, continue to try other methods
    }

    // Then try to get stored username
    try {
      final storedUsername = await _storage.read(key: 'username');
      if (storedUsername != null && storedUsername.isNotEmpty) {
        return storedUsername;
      }
    } catch (_) {}

    // Finally fall back to token if no other source available
    if (_currentUser != null) return _currentUser!.username;
    
    final token = await getToken();
    if (token != null) {
      try {
        final parts = token.split('.');
        if (parts.length == 3) {
          final payload = parts[1];
          String normalized = base64Normalize(payload);
          final decoded = utf8.decode(base64Url.decode(normalized));
          final map = json.decode(decoded);
          return map['username'] ?? map['sub'] ?? null;
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<String?> getToken() async {
    try {
      String? token = await _storage.read(key: _tokenKey);
      if (token != null) {
        token = token.trim();
        // Remove surrounding quotes if present
        if ((token.startsWith('"') && token.endsWith('"')) || (token.startsWith("'") && token.endsWith("'"))) {
          token = token.substring(1, token.length - 1);
        }
        // If the stored token already contains the "Bearer " prefix, strip it so
        // callers can consistently use `Bearer $token` when building headers.
        try {
          if (token.toLowerCase().startsWith('bearer ')) {
            token = token.substring(7).trim();
          }
        } catch (_) {}
      }
      try {
        if (token != null && token.length > 0) {
          final preview = token.length > 20 ? token.substring(0, 20) + '...' : token;
          print('Retrieved token: $preview');
        } else {
          print('Retrieved token: null');
        }
      } catch (_) {
        print('Retrieved token (could not preview)');
      }
      return token;
    } catch (e) {
      print('Error getting token: $e');
      return null;
    }
  }

  // Add method to update current user
  static Future<void> updateCurrentUser() async {
    try {
      final profile = await UserService.getProfile();
      _currentUser = User.fromJson(profile);
      _userStreamController.add(_currentUser);
      
      // Update storage
      if (_currentUser?.username != null) {
        await _storage.write(key: 'username', value: _currentUser!.username);
      }
      // Keep avatar handling unchanged (do not write/delete avatar_url here)
    } catch (e) {
      print('Error updating current user: $e');
    }
  }

  static Future<void> register(String username, String password, {String? email, String? fullName}) async {
    final url = Uri.parse('$_baseUrl/api/auth/register');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'username': username,
          'password': password,
          'email': email,
          'full_name': fullName,
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        try {
          _currentUser = User.fromJson(data['user']);
        } catch (_) {
          _currentUser = null;
        }
        await _storage.write(key: _tokenKey, value: data['token']);
      } else {
        final data = json.decode(response.body);
        throw Exception(data['message'] ?? 'Đăng ký thất bại');
      }
    } catch (e) {
      throw Exception('Lỗi khi đăng ký: $e');
    }
  }

  static Future<bool> hasValidToken() async {
    final token = await getToken();
    return token != null;
  }
}