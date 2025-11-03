import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/user_service.dart';
import '../services/car_api_service.dart';
import '../services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtl = TextEditingController();
  final _emailCtl = TextEditingController();
  final _phoneCtl = TextEditingController();
  File? _avatarFile;
  String? _avatarUrl;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      setState(() => _loading = true);
      final profile = await UserService.getProfile();
      _nameCtl.text = profile['full_name'] ?? profile['name'] ?? '';
      _emailCtl.text = profile['email'] ?? '';
      _phoneCtl.text = profile['phone_number'] ?? profile['phone'] ?? '';
      _avatarUrl = profile['avatar_url'] != null ? CarApiService.fullImageUrl(profile['avatar_url']) : null;
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      setState(() => _loading = true);
      
      // Prepare update data
      final updateData = {
        'full_name': _nameCtl.text,
        'email': _emailCtl.text,
        'phone_number': _phoneCtl.text,
      };
      
      print('Starting profile update with avatar: ${_avatarFile?.path}');
      
      // Update profile and get response
      final response = await UserService.updateProfile(updateData, avatar: _avatarFile);
      print('Profile update response: $response');
      
      // Get the updated avatar URL from response
      if (response['avatar_url'] != null) {
        final fullUrl = CarApiService.fullImageUrl(response['avatar_url']);
        print('New avatar URL: $fullUrl');
        setState(() {
          _avatarUrl = fullUrl;
        });
      }
      
      // Update current user in AuthService
      await AuthService.updateCurrentUser();
      
      if (!mounted) return;
      
      // Show success message and navigate back to main screen
      Navigator.of(context).pop(true);  // Return true to indicate changes were made
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lưu thông tin thành công'))
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: ${e.toString()}')));
      setState(() => _loading = false);
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1024, imageQuality: 85);
      if (xfile == null) return;
      setState(() {
        _avatarFile = File(xfile.path);
        // show preview immediately
        _avatarUrl = null;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi chọn ảnh: $e')));
    }
  }

  @override
  void dispose() {
    _nameCtl.dispose();
    _emailCtl.dispose();
    _phoneCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chỉnh sửa hồ sơ'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Lỗi: $_error'))
              : Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      children: [
                        Center(
                          child: Hero(
                            tag: 'user-avatar',
                            child: GestureDetector(
                              onTap: _pickAvatar,
                              child: Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.grey[200],
                                  border: Border.all(
                                    color: Colors.grey[300]!,
                                    width: 2,
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    ClipOval(
                                      child: _avatarFile != null
                                        ? Image.file(
                                            _avatarFile!,
                                            width: 96,
                                            height: 96,
                                            fit: BoxFit.cover,
                                          )
                                        : _avatarUrl != null
                                          ? Image.network(
                                              _avatarUrl!,
                                              width: 96,
                                              height: 96,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) {
                                                return const Icon(Icons.person, size: 48, color: Colors.grey);
                                              },
                                              loadingBuilder: (context, child, loadingProgress) {
                                                if (loadingProgress == null) return child;
                                                return const Center(
                                                  child: CircularProgressIndicator(strokeWidth: 2),
                                                );
                                              },
                                            )
                                          : const Icon(Icons.person, size: 48, color: Colors.grey),
                                    ),
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.blue,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2),
                                        ),
                                        child: const Icon(
                                          Icons.camera_alt,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _nameCtl,
                          decoration: const InputDecoration(labelText: 'Họ và tên'),
                          validator: (v) => v == null || v.isEmpty ? 'Vui lòng nhập họ tên' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _emailCtl,
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: (v) => v == null || v.isEmpty || !v.contains('@') ? 'Email không hợp lệ' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneCtl,
                          decoration: const InputDecoration(labelText: 'Số điện thoại'),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(onPressed: _save, child: const Text('Lưu')),
                        const SizedBox(height: 12),
                         // The logout button has been removed as per user request.
                      ],
                    ),
                  ),
                ),
    );
  }
}
