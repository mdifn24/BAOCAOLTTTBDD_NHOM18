import 'package:flutter/material.dart';
import '../models/support.dart';
import '../services/support_service.dart';

class SupportDetailScreen extends StatefulWidget {
  final int ticketId;
  
  const SupportDetailScreen({
    super.key,
    required this.ticketId,
  });

  @override
  State<SupportDetailScreen> createState() => _SupportDetailScreenState();
}

class _SupportDetailScreenState extends State<SupportDetailScreen> {
  late Future<Support> _ticket;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _ticket = SupportService.getTicket(widget.ticketId);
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

  String _formatDate(DateTime date) {
    return '${date.hour}:${date.minute} ${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết yêu cầu'),
      ),
      body: FutureBuilder<Support>(
        future: _ticket,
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

          if (!snapshot.hasData) {
            return const Center(child: Text('Không tìm thấy thông tin yêu cầu.'));
          }

          final ticket = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Status
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _getStatusColor(ticket.status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: _getStatusColor(ticket.status),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _getStatusText(ticket.status),
                        style: TextStyle(
                          color: _getStatusColor(ticket.status),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Subject
                Text(
                  ticket.subject,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tạo lúc: ${_formatDate(ticket.createdAt)}',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),

                // Message
                const Text(
                  'Nội dung yêu cầu:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Text(ticket.message),
                if (ticket.response != null) ...[
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.grey[300]!,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Phản hồi:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(ticket.response!),
                        if (ticket.resolvedAt != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Phản hồi lúc: ${_formatDate(ticket.resolvedAt!)}',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}