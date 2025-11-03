import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';

class MakeModelsScreen extends StatefulWidget {
  final MakeModel make;
  const MakeModelsScreen({Key? key, required this.make}) : super(key: key);

  @override
  _MakeModelsScreenState createState() => _MakeModelsScreenState();
}

class _MakeModelsScreenState extends State<MakeModelsScreen> {
  late Future<List<MakeModel>> _futureModels;

  @override
  void initState() {
    super.initState();
    _loadModels();
  }

  void _loadModels() {
    setState(() {
      _futureModels = AdminApiService.getModels(widget.make.id);
    });
  }

  Future<void> _deleteModel(int id) async {
    try {
      await AdminApiService.deleteModel(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa dòng xe')));
      _loadModels();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    }
  }

  void _showModelForm({MakeModel? model}) async {
    final res = await showDialog<bool>(context: context, builder: (context) {
      final _controller = TextEditingController(text: model?.name ?? '');
      return AlertDialog(
        title: Text(model == null ? 'Thêm dòng xe' : 'Sửa dòng xe'),
        content: TextField(
          controller: _controller,
          decoration: const InputDecoration(labelText: 'Tên dòng xe'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () async {
            final name = _controller.text.trim();
            if (name.isEmpty) return;
            try {
              if (model == null) {
                await AdminApiService.createModel(widget.make.id, name);
              } else {
                await AdminApiService.updateModel(model.id, name);
              }
              Navigator.pop(context, true);
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
            }
          }, child: const Text('Lưu')),
        ],
      );
    });

    if (res == true) _loadModels();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Dòng xe của ${widget.make.name}'),
        actions: [
          IconButton(icon: const Icon(Icons.add), onPressed: () => _showModelForm()),
        ],
      ),
      body: FutureBuilder<List<MakeModel>>(
        future: _futureModels,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Lỗi: ${snapshot.error}'));
          final models = snapshot.data ?? [];
          if (models.isEmpty) return const Center(child: Text('Chưa có dòng xe nào'));
          return ListView.builder(
            itemCount: models.length,
            itemBuilder: (context, index) {
              final m = models[index];
              return ListTile(
                title: Text(m.name),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.edit), onPressed: () => _showModelForm(model: m)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () {
                    showDialog(context: context, builder: (_) => AlertDialog(
                      title: const Text('Xác nhận'),
                      content: const Text('Bạn có muốn xóa dòng xe này?'),
                      actions: [
                        TextButton(child: const Text('Hủy'), onPressed: () => Navigator.pop(context)),
                        TextButton(child: const Text('Xóa'), onPressed: () { Navigator.pop(context); _deleteModel(m.id); }),
                      ],
                    ));
                  }),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}
