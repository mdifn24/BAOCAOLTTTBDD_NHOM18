import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';

class MakeFormScreen extends StatefulWidget {
  final MakeModel? make;
  const MakeFormScreen({super.key, this.make});

  @override
  State<MakeFormScreen> createState() => _MakeFormScreenState();
}

class _MakeFormScreenState extends State<MakeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  final TextEditingController _modelController = TextEditingController();
  bool _isLoading = false;
  List<String> _models = [];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.make?.name ?? '');
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      if (widget.make == null) {
        // Create new make
        final m = MakeModel(id: 0, name: _nameController.text.trim());
        final createdMake = await AdminApiService.createMake(m);
        
        // Add models if any
        if (_models.isNotEmpty) {
          for (final modelName in _models) {
            await AdminApiService.createModel(createdMake.id, modelName.trim());
          }
        }
      } else {
        // Update existing make
        final m = MakeModel(id: widget.make!.id, name: _nameController.text.trim());
        await AdminApiService.updateMake(m);
        
        // Add new models if any
        if (_models.isNotEmpty) {
          for (final modelName in _models) {
            await AdminApiService.createModel(widget.make!.id, modelName.trim());
          }
        }
      }
      
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.make == null ? 'Thêm hãng' : 'Sửa hãng')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(labelText: 'Tên hãng', border: OutlineInputBorder()),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên hãng' : null,
                    ),
                    const SizedBox(height: 24),
                    // Model List Section
                    const Text(
                      'Danh sách dòng xe',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    // List of added models
                    if (_models.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: _models.map((model) => ListTile(
                            title: Text(model),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () {
                                setState(() {
                                  _models.remove(model);
                                });
                              },
                            ),
                          )).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Add new model
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _modelController,
                            decoration: const InputDecoration(
                              labelText: 'Thêm dòng xe mới',
                              border: OutlineInputBorder(),
                              hintText: 'Nhập tên dòng xe',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.add_circle),
                          onPressed: () {
                            final modelName = _modelController.text.trim();
                            if (modelName.isNotEmpty) {
                              setState(() {
                                _models.add(modelName);
                                _modelController.clear();
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: _submit,
                      child: const Text('Lưu'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
