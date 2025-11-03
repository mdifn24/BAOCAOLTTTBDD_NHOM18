import 'dart:convert';

List<Support> supportFromJson(String str) => 
  List<Support>.from(json.decode(str).map((x) => Support.fromJson(x)));

String supportToJson(List<Support> data) => 
  json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

class Support {
  final int? id;
  final int userId;
  final String subject;
  final String message;
  final String status;
  final DateTime createdAt;
  final DateTime? resolvedAt;
  final String? response;
  final List<SupportReply> replies;

  Support({
    this.id,
    required this.userId,
    required this.subject,
    required this.message,
    required this.status,
    required this.createdAt,
    this.resolvedAt,
    this.response,
    this.replies = const [],
  });

  factory Support.fromJson(Map<String, dynamic> json) => Support(
    id: json["id"],
    userId: json["user_id"],
    subject: json["subject"],
    message: json["message"],
    status: json["status"] ?? '',
    createdAt: (() {
      try {
        final v = json["created_at"];
        if (v == null) return DateTime.now();
        if (v is String) return DateTime.parse(v);
        if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
        if (v is double) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
        // fallback to now
        return DateTime.now();
      } catch (_) {
        return DateTime.now();
      }
    })(),
    resolvedAt: json["resolved_at"] == null ? null : DateTime.parse(json["resolved_at"]),
    response: json["response"],
    replies: (json['replies'] as List<dynamic>?)?.map((r) => SupportReply.fromJson(r)).toList() ?? [],
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "user_id": userId,
    "subject": subject,
    "message": message,
    "status": status,
    "created_at": createdAt.toIso8601String(),
    "resolved_at": resolvedAt?.toIso8601String(),
    "response": response,
    "replies": replies.map((r) => r.toJson()).toList(),
  };

  static const String STATUS_NEW = 'new';
  static const String STATUS_IN_PROGRESS = 'in_progress';
  static const String STATUS_RESOLVED = 'resolved';
  static const String STATUS_CLOSED = 'closed';
}

class SupportReply {
  final int id;
  final int ticketId;
  final int userId;
  final String? username;
  final String? userEmail;
  final String? roles;
  final String message;
  final DateTime createdAt;

  SupportReply({
    required this.id,
    required this.ticketId,
    required this.userId,
    this.username,
    this.userEmail,
    this.roles,
    required this.message,
    required this.createdAt,
  });

  factory SupportReply.fromJson(Map<String, dynamic> json) => SupportReply(
    id: json['id'] ?? 0,
    ticketId: json['ticket_id'] ?? json['ticketId'] ?? 0,
    userId: json['user_id'] ?? json['userId'] ?? 0,
    username: json['username']?.toString(),
    userEmail: json['email']?.toString(),
    roles: json['roles']?.toString(),
    message: json['message']?.toString() ?? '',
    createdAt: (() {
      try {
        final v = json['created_at'];
        if (v == null) return DateTime.now();
        if (v is String) return DateTime.parse(v);
        if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
        if (v is double) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
        return DateTime.now();
      } catch (_) {
        return DateTime.now();
      }
    })(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'ticket_id': ticketId,
    'user_id': userId,
    'username': username,
    'email': userEmail,
    'roles': roles,
    'message': message,
    'created_at': createdAt.toIso8601String(),
  };

  bool get isAdmin => (roles ?? '').split(',').map((r) => r.trim()).contains('admin');
}