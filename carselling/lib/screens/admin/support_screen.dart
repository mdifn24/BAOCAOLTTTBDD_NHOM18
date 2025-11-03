import 'package:flutter/material.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import 'package:intl/intl.dart';

class AdminSupportScreen extends StatefulWidget {
  const AdminSupportScreen({Key? key}) : super(key: key);

  @override
  _AdminSupportScreenState createState() => _AdminSupportScreenState();
}

class _AdminSupportScreenState extends State<AdminSupportScreen> {
  List<AdminTicket> _tickets = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });
      final tickets = await AdminApiService.getSupportTickets();
      setState(() {
        _tickets = tickets;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý hỗ trợ'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTickets,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Lỗi: $_error'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadTickets,
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    if (_tickets.isEmpty) {
      return const Center(
        child: Text('Không có yêu cầu hỗ trợ nào'),
      );
    }

    return ListView.builder(
      itemCount: _tickets.length,
      itemBuilder: (context, index) {
        final ticket = _tickets[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            title: Text(ticket.subject),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Từ: ${ticket.username} (${ticket.userEmail})'),
                Text(
                  'Thời gian: ${DateFormat('dd/MM/yyyy HH:mm').format(ticket.createdAt)}',
                ),
                // status hidden in list view per request
              ],
            ),
            // trailing status removed
            onTap: () => _showTicketDetail(ticket),
          ),
        );
      },
    );
  }

  void _showTicketDetail(AdminTicket ticket) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => AdminTicketDetailScreen(ticket: ticket),
      ),
    ).then((_) => _loadTickets()); // Reload list after returning from detail screen
  }
}

class AdminTicketDetailScreen extends StatefulWidget {
  final AdminTicket ticket;

  const AdminTicketDetailScreen({Key? key, required this.ticket}) : super(key: key);

  @override
  _AdminTicketDetailScreenState createState() => _AdminTicketDetailScreenState();
}

class _AdminTicketDetailScreenState extends State<AdminTicketDetailScreen> {
  final _replyController = TextEditingController();
  bool _isSending = false;
  AdminTicket? _updatedTicket;

  @override
  void initState() {
    super.initState();
    _loadTicketDetails();
  }

  Future<void> _loadTicketDetails() async {
    try {
      final ticket = await AdminApiService.getSupportTicketById(widget.ticket.id);
      setState(() {
        _updatedTicket = ticket;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi tải chi tiết: $e')),
      );
    }
  }

  Future<void> _sendReply() async {
    final message = _replyController.text.trim();
    if (message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập nội dung trả lời')),
      );
      return;
    }

    setState(() => _isSending = true);
    try {
      await AdminApiService.replySupportTicket(widget.ticket.id, message);
      _replyController.clear();
      await _loadTicketDetails();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi trả lời')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e')),
      );
    } finally {
      setState(() => _isSending = false);
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    // status update removed from UI; API still exists if needed
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _updatedTicket ?? widget.ticket;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết yêu cầu hỗ trợ'),
        // actions removed: status updates are hidden in UI
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildTicketHeader(ticket),
                const Divider(height: 32),
                _buildTicketContent(ticket),
                if (ticket.replies.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Các phản hồi:',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...ticket.replies.map((reply) => _buildReplyItem(reply)),
                ],
              ],
            ),
          ),
          _buildReplyBox(),
        ],
      ),
    );
  }

  Widget _buildTicketHeader(AdminTicket ticket) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ticket.subject,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Từ: ${ticket.username} (${ticket.userEmail})',
          style: const TextStyle(color: Colors.grey),
        ),
        Text(
          'Thời gian: ${DateFormat('dd/MM/yyyy HH:mm').format(ticket.createdAt)}',
          style: const TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 8),
        // status hidden in ticket header per request
      ],
    );
  }

  Widget _buildTicketContent(AdminTicket ticket) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(ticket.message),
    );
  }

  Widget _buildReplyItem(AdminTicketReply reply) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: reply.isAdmin ? Colors.blue[50] : Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: reply.isAdmin ? Colors.blue[100]! : Colors.grey[300]!,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                reply.username,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: reply.isAdmin ? Colors.blue[700] : Colors.black87,
                ),
              ),
              if (reply.isAdmin)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue[700],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Admin',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ),
              const Spacer(),
              Text(
                DateFormat('dd/MM/yyyy HH:mm').format(reply.createdAt),
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(reply.message),
        ],
      ),
    );
  }

  Widget _buildReplyBox() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _replyController,
              decoration: const InputDecoration(
                hintText: 'Nhập câu trả lời...',
                border: OutlineInputBorder(),
              ),
              maxLines: null,
              keyboardType: TextInputType.multiline,
            ),
          ),
          const SizedBox(width: 16),
          _isSending
              ? const CircularProgressIndicator()
              : ElevatedButton(
                  onPressed: _sendReply,
                  child: const Text('Gửi'),
                ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    // kept for compatibility but not used by UI
    switch (status) {
      case 'new':
        return Colors.blue;
      case 'in_progress':
        return Colors.orange;
      case 'resolved':
        return Colors.green;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }
}