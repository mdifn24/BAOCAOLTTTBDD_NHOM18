import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import 'location_picker_screen.dart';

class ShowroomFormScreen extends StatefulWidget {
  final AdminShowroom? showroom;

  const ShowroomFormScreen({super.key, this.showroom});

  @override
  State<ShowroomFormScreen> createState() => _ShowroomFormScreenState();
}

class _ShowroomFormScreenState extends State<ShowroomFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _addressController;
  late TextEditingController _phoneController;
  LatLng? _selectedLocation;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.showroom?.name ?? '');
    _addressController = TextEditingController(text: widget.showroom?.address ?? '');
    _phoneController = TextEditingController(text: widget.showroom?.phone ?? '');
    if (widget.showroom?.latitude != null && widget.showroom?.longitude != null) {
      _selectedLocation = LatLng(
        widget.showroom!.latitude!,
        widget.showroom!.longitude!,
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _selectLocation() async {
    final LatLng? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerScreen(
          initialLocation: _selectedLocation,
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _selectedLocation = result;
      });
    }
  }

  Future<void> _saveShowroom() async {
    if (!_formKey.currentState!.validate()) return;

    final showroomData = AdminShowroom(
      id: widget.showroom?.id ?? -1,
      name: _nameController.text,
      address: _addressController.text,
      phone: _phoneController.text,
      latitude: _selectedLocation?.latitude,
      longitude: _selectedLocation?.longitude,
    );

    try {
      if (widget.showroom == null) {
        await AdminApiService.createShowroom(showroomData);
      } else {
        await AdminApiService.updateShowroom(showroomData);
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.showroom == null ? 'Thêm Showroom' : 'Sửa Showroom'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Tên showroom',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Vui lòng nhập tên showroom';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Vui lòng nhập địa chỉ';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Số điện thoại',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Vui lòng nhập số điện thoại';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            ListTile(
              title: const Text('Vị trí trên bản đồ'),
              subtitle: Text(
                _selectedLocation != null
                    ? 'Vĩ độ: ${_selectedLocation!.latitude.toStringAsFixed(6)}\n'
                        'Kinh độ: ${_selectedLocation!.longitude.toStringAsFixed(6)}'
                    : 'Chưa chọn vị trí',
              ),
              trailing: const Icon(Icons.map),
              onTap: _selectLocation,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _saveShowroom,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text(
                widget.showroom == null ? 'Thêm Showroom' : 'Cập nhật Showroom',
              ),
            ),
          ],
        ),
      ),
    );
  }
}