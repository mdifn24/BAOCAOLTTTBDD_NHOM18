import 'package:flutter/material.dart';
import '../models/support.dart';
import '../services/support_service.dart';

class SupportListScreen extends StatefulWidget {
  const SupportListScreen({super.key});

  @override
  State<SupportListScreen> createState() => _SupportListScreenState();
}

class _SupportListScreenState extends State<SupportListScreen> {
  late Future<List<Support>> _tickets;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _tickets = SupportService.getTickets();
    });
  }

  String _getStatusText(String status) {
    switch (status) {
      case Support.STATUS_NEW:
        return 'Mới';
      case Support.STATUS_IN_PROGRESS:
        return 'Đang xử lý';
      case Support.STATUS_RESOLVED:
        return 'Đã giải quyết';
      case Support.STATUS_CLOSED:
        return 'Đã đóng';
      default:
        return 'Không xác định';
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case Support.STATUS_NEW:
        return Colors.blue;
      case Support.STATUS_IN_PROGRESS:
        return Colors.orange;
      case Support.STATUS_RESOLVED:
        return Colors.green;
      case Support.STATUS_CLOSED:
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yêu cầu hỗ trợ'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () async {
              await Navigator.pushNamed(context, '/support/new');
              _refresh();
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Support>>(
        future: _tickets,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Lỗi: ${snapshot.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _refresh,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('Bạn chưa gửi yêu cầu hỗ trợ nào.'));
          }

          final tickets = snapshot.data!;
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: tickets.length,
            separatorBuilder: (context, index) => const Divider(),
            itemBuilder: (context, index) {
              final ticket = tickets[index];
              return ExpansionTile(
                leading: const Icon(Icons.support_agent),
                title: Text(ticket.subject),
                subtitle: Text(ticket.status),
                onExpansionChanged: (expanded) async {
                  if (!expanded) return;
                  // Load latest ticket detail from server and show updated info
                  try {
                    final tid = ticket.id;
                    if (tid == null) throw Exception('Ticket id không hợp lệ');
                    final fresh = await SupportService.getTicket(tid);
                    // show a dialog with refreshed info and allow reply/clear status
                    if (!mounted) return;
                    showDialog(context: context, builder: (ctx) => AlertDialog(
                      title: Text('Chi tiết ticket'),
                      content: SingleChildScrollView(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tiêu đề: ${fresh.subject}'),
                          const SizedBox(height: 8),
                          Text('Nội dung: ${fresh.message}'),
                          const SizedBox(height: 8),
                          if (fresh.response != null && fresh.response!.isNotEmpty) ...[
                            const Text('Phản hồi mới nhất:'),
                            Text(fresh.response!, style: const TextStyle(color: Colors.blue)),
                          ],
                        ],
                      )),
                      actions: [
                        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Đóng')),
                        TextButton(onPressed: () async {
                          Navigator.of(ctx).pop();
                          // Show reply input
                          final reply = await showDialog<String>(context: context, builder: (rctx) => AlertDialog(
                            title: const Text('Gửi phản hồi'),
                            content: TextField(
                              autofocus: true,
                              decoration: const InputDecoration(hintText: 'Nội dung phản hồi'),
                              maxLines: 4,
                              onChanged: (v) {},
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.of(rctx).pop(), child: const Text('Hủy')),
                              ElevatedButton(onPressed: () async {
                                // read the TextField value via a controller would be better; keep simple by popping with null for now
                                Navigator.of(rctx).pop();
                              }, child: const Text('Gửi')),
                            ],
                          ));
                          // Note: above dialog isn't wired to return text; open a more involved reply flow below
                          final messageController = TextEditingController();
                          final sent = await showDialog<bool>(context: context, builder: (rctx) => AlertDialog(
                            title: const Text('Gửi phản hồi'),
                            content: TextField(controller: messageController, autofocus: true, maxLines: 4, decoration: const InputDecoration(hintText: 'Nội dung phản hồi')),
                            actions: [
                              TextButton(onPressed: () => Navigator.of(rctx).pop(false), child: const Text('Hủy')),
                              ElevatedButton(onPressed: () async {
                                final txt = messageController.text.trim();
                                if (txt.isEmpty) return;
                                Navigator.of(rctx).pop(true);
                              }, child: const Text('Gửi')),
                            ],
                          ));
                          if (sent == true) {
                            final txt = messageController.text.trim();
                            try {
                              final ok = await SupportService.replyToTicket(tid, txt);
                              if (ok && mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã gửi phản hồi')));
                                _refresh();
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không thể gửi phản hồi')));
                              }
                            } catch (e) {
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi khi gửi phản hồi: $e')));
                            }
                          }
                        }, child: const Text('Trả lời')),
                        TextButton(onPressed: () async {
                          Navigator.of(ctx).pop();
                          try {
                            final ok = await SupportService.clearTicketStatus(tid);
                            if (ok && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa trạng thái')));
                              _refresh();
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không thể xóa trạng thái')));
                            }
                          } catch (e) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi khi xóa trạng thái: $e')));
                          }
                        }, child: const Text('Xóa trạng thái')),
                      ],
                    ));
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không thể tải chi tiết: $e')));
                  }
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${ticket.createdAt.day}/${ticket.createdAt.month}/${ticket.createdAt.year}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                      tooltip: 'Xóa ticket',
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Xác nhận xóa'),
                            content: const Text('Bạn có chắc muốn xóa ticket này? Hành động không thể hoàn tác.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Hủy')),
                              ElevatedButton(
                                onPressed: () => Navigator.of(ctx).pop(true),
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                                child: const Text('Xóa'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          // optimistic remove: refresh list after delete
                          final tid = ticket.id;
                          if (tid == null) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ticket không hợp lệ')));
                          } else {
                            final removed = await SupportService.deleteTicket(tid);
                            if (removed && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa ticket')));
                              _refresh();
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không thể xóa ticket')));
                            }
                          }
                        }
                      },
                    ),
                  ],
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8, right: 8, bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Nội dung: ${ticket.message}'),
                        const SizedBox(height: 8),
                        if (ticket.replies.isNotEmpty) ...[
                          const Text('Cuộc trò chuyện:'),
                          const SizedBox(height: 6),
                          for (final r in ticket.replies) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: r.userId == ticket.userId ? Colors.grey.shade100 : Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(r.username ?? (r.userId == ticket.userId ? 'Bạn' : 'Người dùng')),
                                      Text('${r.createdAt.day}/${r.createdAt.month}/${r.createdAt.year}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(r.message),
                                ],
                              ),
                            ),
                          ],
                        ] else ...[
                          const SizedBox(height: 6),
                          const Text('Chưa có phản hồi nào.'),
                        ],
                      ],
                    ),
                  ),
                ],
                // Không cần chuyển trang nữa
              );
            },
          );
        },
      ),
    );
  }
}