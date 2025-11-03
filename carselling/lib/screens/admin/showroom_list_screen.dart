import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import 'showroom_form_screen.dart';

class ShowroomListScreen extends StatefulWidget {
  const ShowroomListScreen({super.key});

  @override
  State<ShowroomListScreen> createState() => _ShowroomListScreenState();
}

class _ShowroomListScreenState extends State<ShowroomListScreen> {
  late Future<List<AdminShowroom>> _showroomsFuture;

  @override
  void initState() {
    super.initState();
    _refreshShowrooms();
  }

  void _refreshShowrooms() {
    setState(() {
      _showroomsFuture = AdminApiService.getShowrooms();
    });
  }

  Future<void> _deleteShowroom(AdminShowroom showroom) async {
    try {
      await AdminApiService.deleteShowroom(showroom.id);
      _refreshShowrooms();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa showroom')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    }
  }

  Future<void> _editShowroom(AdminShowroom? showroom) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ShowroomFormScreen(showroom: showroom),
      ),
    );

    if (result == true) {
      _refreshShowrooms();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý Showroom'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _editShowroom(null),
          ),
        ],
      ),
      body: FutureBuilder<List<AdminShowroom>>(
        future: _showroomsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('Lỗi: ${snapshot.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _refreshShowrooms,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }

          final showrooms = snapshot.data ?? [];
          if (showrooms.isEmpty) {
            return const Center(
              child: Text('Chưa có showroom nào'),
            );
          }

          return ListView.builder(
            itemCount: showrooms.length,
            padding: const EdgeInsets.all(8),
            itemBuilder: (context, index) {
              final showroom = showrooms[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(showroom.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(showroom.address),
                      Text('SĐT: ${showroom.phone}'),
                      if (showroom.latitude != null && showroom.longitude != null)
                        Text(
                          'Vị trí: ${showroom.latitude!.toStringAsFixed(6)}, ${showroom.longitude!.toStringAsFixed(6)}',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  trailing: PopupMenuButton(
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit),
                            SizedBox(width: 8),
                            Text('Sửa'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Xóa', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          _editShowroom(showroom);
                          break;
                        case 'delete':
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Xác nhận xóa'),
                              content: const Text('Bạn có chắc muốn xóa showroom này?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Hủy'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    _deleteShowroom(showroom);
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.red,
                                  ),
                                  child: const Text('Xóa'),
                                ),
                              ],
                            ),
                          );
                          break;
                      }
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}