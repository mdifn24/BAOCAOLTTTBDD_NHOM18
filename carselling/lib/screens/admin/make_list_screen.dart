import 'dart:convert';
import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import 'make_form_screen.dart';

class MakeListScreen extends StatefulWidget {
  const MakeListScreen({super.key});

  @override
  State<MakeListScreen> createState() => _MakeListScreenState();
}

class _MakeListScreenState extends State<MakeListScreen> {
  late Future<List<MakeModel>> _futureMakes;

  @override
  void initState() {
    super.initState();
    _loadMakes();
  }

  void _loadMakes() {
    setState(() {
      _futureMakes = AdminApiService.getMakes();
    });
  }

  Future<void> _deleteMake(int id) async {
    try {
      final resp = await AdminApiService.deleteMake(id);
      if (resp.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa hãng')));
        _loadMakes();
        return;
      }

      // If conflict (dependent rows), show details and offer force delete
      if (resp.statusCode == 409) {
        String body = resp.body ?? '';
        String message = 'Không thể xóa hãng: có bản ghi tham chiếu.';
        try {
          final json = body.isNotEmpty ? jsonDecode(body) : null;
          if (json is Map && json['message'] != null) message = json['message'];
        } catch (_) {}

        final doForce = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Không thể xóa'),
          content: Text('$message\nBạn muốn xóa kèm (force) các bản ghi liên quan không?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Hủy')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Xóa kèm')),
          ],
        ));

        if (doForce == true) {
          final resp2 = await AdminApiService.deleteMake(id, force: true);
          if (resp2.statusCode == 200) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa hãng (force)')));
            _loadMakes();
            return;
          } else {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xóa kèm thất bại: ${resp2.statusCode} ${resp2.body}')));
            return;
          }
        }
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi khi xóa hãng: ${resp.statusCode} ${resp.body}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý hãng xe'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () async {
              final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => const MakeFormScreen()));
              if (result == true) _loadMakes();
            },
          ),
        ],
      ),
      body: FutureBuilder<List<MakeModel>>(
        future: _futureMakes,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Lỗi: ${snapshot.error}'));
          final makes = snapshot.data ?? [];
          if (makes.isEmpty) return const Center(child: Text('Chưa có hãng nào'));
          return ListView.builder(
            itemCount: makes.length,
            itemBuilder: (context, index) {
              final m = makes[index];
              return ListTile(
                title: Text(m.name),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.edit), onPressed: () async {
                    final res = await Navigator.push(context, MaterialPageRoute(builder: (_) => MakeFormScreen(make: m)));
                    if (res == true) _loadMakes();
                  }),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () {
                    showDialog(context: context, builder: (_) => AlertDialog(
                      title: const Text('Xác nhận'),
                      content: const Text('Bạn có muốn xóa hãng này?'),
                      actions: [
                        TextButton(child: const Text('Hủy'), onPressed: () => Navigator.pop(context)),
                        TextButton(child: const Text('Xóa'), onPressed: () { Navigator.pop(context); _deleteMake(m.id); }),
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
