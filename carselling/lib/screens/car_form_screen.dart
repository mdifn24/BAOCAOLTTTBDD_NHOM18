import 'package:flutter/material.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../models/car.dart';
import '../models/admin_models.dart';
import '../services/car_api_service.dart';
import '../services/admin_api_service.dart';

class CarFormScreen extends StatefulWidget {
  final Car? car;
  const CarFormScreen({super.key, this.car});

  @override
  State<CarFormScreen> createState() => _CarFormScreenState();
}

class _CarFormScreenState extends State<CarFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _priceController = TextEditingController();
  final _yearController = TextEditingController();
  final _mileageController = TextEditingController();
  final _descriptionController = TextEditingController();
  String? _selectedMake;
  String? _selectedModel;
  String? _selectedShowroom;

  bool _isLoading = false;
  List<MakeModel> _makes = [];
  List<MakeModel> _models = [];
  List<AdminShowroom> _showrooms = [];

  @override
  void initState() {
    super.initState();
    _loadMakes();
    _loadShowrooms();
    if (widget.car != null) {
      // Điền thông tin xe cần sửa
      _titleController.text = widget.car!.title;
      _priceController.text = widget.car!.price.toString();
      _yearController.text = widget.car!.year.toString();
      _mileageController.text = widget.car!.mileage.toString();
      _selectedMake = widget.car!.make;
      _selectedModel = widget.car!.model;
      _selectedShowroom = widget.car!.showroomId.toString();
      // Load existing images for edit
      _loadExistingImages(widget.car!.id);
    }
  }

  Future<void> _loadShowrooms() async {
    try {
      final showrooms = await AdminApiService.getShowrooms();
      setState(() {
        _showrooms = showrooms;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi tải danh sách showroom: $e')),
      );
    }
  }

  Future<void> _loadMakes() async {
    try {
      final makes = await AdminApiService.getMakes();
      setState(() {
        _makes = makes;
        if (widget.car != null && _selectedMake != null) {
          // If editing an existing car, load its models
          final selectedMakeModel = makes.firstWhere(
            (m) => m.name == _selectedMake,
            orElse: () => makes.first,
          );
          _loadModelsForMake(selectedMakeModel.id);
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi tải danh sách hãng xe: $e')),
      );
    }
  }

  Future<void> _loadModelsForMake(int makeId) async {
    try {
      final models = await AdminApiService.getModels(makeId);
      setState(() {
        _models = models;
        if (!_models.any((m) => m.name == _selectedModel)) {
          _selectedModel = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi tải danh sách dòng xe: $e')),
      );
    }
  }

  List<dynamic> _existingImages = []; // will hold CarImage objects parsed as dynamic maps

  Future<void> _loadExistingImages(int carId) async {
    try {
      final details = await CarApiService.fetchCarDetails(carId);
      setState(() {
        _existingImages = details.images;
      });
    } catch (e) {
      // ignore errors for now
    }
  }

  Future<void> _deleteExistingImage(int imageId) async {
    try {
      await CarApiService.deleteImage(imageId);
      setState(() {
        _existingImages.removeWhere((img) => img.id == imageId || img['id'] == imageId);
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Xóa ảnh thành công')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi khi xóa ảnh: $e')));
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _priceController.dispose();
    _yearController.dispose();
    _mileageController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // Image picker state
  File? _thumbnailFile;
  List<File> _detailImages = [];
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickThumbnail() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null) {
      setState(() {
        _thumbnailFile = File(picked.path);
      });
    }
  }

  Future<void> _pickDetailImages() async {
    final List<XFile>? pickedList = await _picker.pickMultiImage(imageQuality: 80);
    if (pickedList != null && pickedList.isNotEmpty) {
      setState(() {
        _detailImages = pickedList.map((x) => File(x.path)).toList();
      });
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final data = {
        'title': _titleController.text,
        'price': double.parse(_priceController.text),
        'year': int.parse(_yearController.text),
        'mileage': int.parse(_mileageController.text),
        'make': _selectedMake,
        'model': _selectedModel,
        'showroom_id': _selectedShowroom,
        'description': _descriptionController.text,
      };

      if (widget.car == null) {
        await CarApiService.createCar(data, thumbnail: _thumbnailFile, images: _detailImages);
      } else {
        await CarApiService.updateCar(widget.car!.id, data, thumbnail: _thumbnailFile, images: _detailImages);
      }

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.car == null ? 'Thêm xe thành công' : 'Cập nhật xe thành công'),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.car == null ? 'Thêm xe mới' : 'Sửa thông tin xe'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Tiêu đề',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Vui lòng nhập tiêu đề';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _priceController,
                      decoration: const InputDecoration(
                        labelText: 'Giá (VNĐ)',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Vui lòng nhập giá';
                        }
                        if (double.tryParse(value) == null) {
                          return 'Giá không hợp lệ';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _yearController,
                            decoration: const InputDecoration(
                              labelText: 'Năm sản xuất',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Vui lòng nhập năm';
                              }
                              final year = int.tryParse(value);
                              if (year == null || year < 1900 || year > 2100) {
                                return 'Năm không hợp lệ';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _mileageController,
                            decoration: const InputDecoration(
                              labelText: 'Số km đã đi',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Vui lòng nhập số km';
                              }
                              if (int.tryParse(value) == null) {
                                return 'Số km không hợp lệ';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedMake,
                      decoration: const InputDecoration(
                        labelText: 'Hãng xe',
                        border: OutlineInputBorder(),
                      ),
                      items: _makes.map((make) => DropdownMenuItem(
                        value: make.name,
                        child: Text(make.name),
                      )).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedMake = value;
                          _selectedModel = null; // Reset model when make changes
                          if (value != null) {
                            final selectedMake = _makes.firstWhere((m) => m.name == value);
                            _loadModelsForMake(selectedMake.id);
                          }
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Vui lòng chọn hãng xe';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedModel,
                      decoration: const InputDecoration(
                        labelText: 'Dòng xe',
                        border: OutlineInputBorder(),
                      ),
                      items: _models.map((model) => DropdownMenuItem(
                        value: model.name,
                        child: Text(model.name),
                      )).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedModel = value;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Vui lòng chọn dòng xe';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedShowroom,
                      decoration: const InputDecoration(
                        labelText: 'Showroom',
                        border: OutlineInputBorder(),
                      ),
                      items: _showrooms.map((showroom) => DropdownMenuItem(
                        value: showroom.id.toString(),
                        child: Text(showroom.name),
                      )).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedShowroom = value;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Vui lòng chọn showroom';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Image pickers
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Ảnh đại diện'),
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: _pickThumbnail,
                                child: _thumbnailFile == null
                                    ? Container(
                                        height: 120,
                                        color: Colors.grey[200],
                                        child: const Center(child: Text('Chọn ảnh')),
                                      )
                                    : Image.file(_thumbnailFile!, height: 120, fit: BoxFit.cover),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Ảnh chi tiết'),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: _pickDetailImages,
                                child: const Text('Chọn nhiều ảnh'),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 120,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    // existing images (from server)
                                    ..._existingImages.map((img) {
                                      final url = img is Map ? img['image_url'] : img.imageUrl;
                                      final id = img is Map ? img['id'] : img.id;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 8),
                                        child: Stack(
                                          children: [
                                            Image.network('http://localhost:3000${url}', height: 120, width: 120, fit: BoxFit.cover),
                                            Positioned(
                                              right: 0,
                                              top: 0,
                                              child: GestureDetector(
                                                onTap: () => _deleteExistingImage(id),
                                                child: Container(
                                                  color: Colors.black54,
                                                  child: const Icon(Icons.delete, color: Colors.white),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                    // newly picked images
                                    ..._detailImages.map((f) => Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Image.file(f, height: 120, width: 120, fit: BoxFit.cover),
                                    )),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Mô tả',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 5,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _submitForm,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                      child: Text(
                        widget.car == null ? 'Thêm xe' : 'Cập nhật',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}