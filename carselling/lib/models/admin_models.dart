class AdminStats {
  final String label;
  final int value;

  AdminStats({required this.label, required this.value});

  factory AdminStats.fromJson(Map<String, dynamic> json) {
    return AdminStats(
      label: json['make'] ?? json['month'] ?? '',
      value: json['total'] ?? json['revenue'] ?? 0,
    );
  }
}

class Role {
  final int id;
  final String name;
  final String? description;

  Role({required this.id, required this.name, this.description});

  factory Role.fromJson(Map<String, dynamic> json) {
    return Role(
      id: json['id'],
      name: json['name'],
      description: json['description'],
    );
  }
}

class AdminShowroom {
  final int id;
  final String name;
  final String address;
  final String phone;
  final double? latitude;
  final double? longitude;

  AdminShowroom({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    this.latitude,
    this.longitude,
  });

  factory AdminShowroom.fromJson(Map<String, dynamic> json) {
    return AdminShowroom(
      id: json['id'],
      name: json['name'],
      address: json['address'],
      phone: json['phone'],
      latitude: json['latitude'] != null ? double.parse(json['latitude'].toString()) : null,
      longitude: json['longitude'] != null ? double.parse(json['longitude'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'phone': phone,
    'latitude': latitude,
    'longitude': longitude,
  };
}

class User {
  final int id;
  final String username;
  final String fullName;
  final String email;
  final bool isBlocked;
  final List<Role> roles;

  User({
    required this.id,
    required this.username,
    required this.fullName,
    required this.email,
    this.isBlocked = false,
    this.roles = const [],
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      username: json['username'] != null ? json['username'].toString() : '',
      fullName: (json['full_name'] ?? json['fullName'] ?? '')?.toString() ?? '',
      email: json['email'] != null ? json['email'].toString() : '',
      isBlocked: (json['is_blocked'] == 1) || (json['is_blocked'] == true),
      roles: (json['roles'] as List?)?.map((r) {
        try {
          return Role.fromJson(r);
        } catch (_) {
          // if role is already a plain object with id/name
          return Role(id: r['id'] ?? 0, name: r['name'] ?? '', description: r['description']);
        }
      }).toList() ?? [],
    );
  }
}

class MakeModel {
  final int id;
  final String name;

  MakeModel({required this.id, required this.name});

  factory MakeModel.fromJson(Map<String, dynamic> json) {
    return MakeModel(
      id: json['id'],
      name: json['name'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
  };
}

class AdminSale {
  final int id;
  final int carId;
  final int buyerId;
  final double amount;
  final String soldAt;
  final String? carTitle;

  AdminSale({required this.id, required this.carId, required this.buyerId, required this.amount, required this.soldAt, this.carTitle});

  factory AdminSale.fromJson(Map<String, dynamic> json) {
    return AdminSale(
      id: json['id'] ?? 0,
      carId: json['car_id'] ?? 0,
      buyerId: json['buyer_id'] ?? 0,
      amount: json['amount'] != null ? double.parse(json['amount'].toString()) : 0.0,
      soldAt: json['sold_at']?.toString() ?? '',
      carTitle: json['car_title']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'car_id': carId,
    'buyer_id': buyerId,
    'amount': amount,
    'sold_at': soldAt,
    'car_title': carTitle,
  };
}

class AdminTicket {
  final int id;
  final int userId;
  final String username;
  final String userEmail;
  final String subject;
  final String message;
  final String status;
  final DateTime createdAt;
  final List<AdminTicketReply> replies;

  AdminTicket({
    required this.id,
    required this.userId,
    required this.username,
    required this.userEmail,
    required this.subject,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.replies,
  });

  factory AdminTicket.fromJson(Map<String, dynamic> json) {
    return AdminTicket(
      id: json['id'],
      userId: json['user_id'],
      username: json['username'] ?? '',
      userEmail: json['email'] ?? '',
      subject: json['subject'],
      message: json['message'],
      status: json['status'] ?? '',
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
      replies: (json['replies'] as List<dynamic>?)?.map((r) => AdminTicketReply.fromJson(r)).toList() ?? [],
    );
  }

  String get statusText {
    switch (status) {
      case 'new':
        return 'Mới';
      case 'in_progress':
        return 'Đang xử lý';
      case 'resolved':
        return 'Đã giải quyết';
      case 'closed':
        return 'Đã đóng';
      default:
        return 'Không xác định';
    }
  }
}

class AdminTicketReply {
  final int id;
  final int ticketId;
  final int userId;
  final String username;
  final String? userEmail;
  final List<String> userRoles;
  final String message;
  final DateTime createdAt;

  AdminTicketReply({
    required this.id,
    required this.ticketId,
    required this.userId,
    required this.username,
    this.userEmail,
    required this.userRoles,
    required this.message,
    required this.createdAt,
  });

  factory AdminTicketReply.fromJson(Map<String, dynamic> json) {
    return AdminTicketReply(
      id: json['id'],
      ticketId: json['ticket_id'],
      userId: json['user_id'],
      username: json['username'] ?? '',
      userEmail: json['email'],
      userRoles: (json['roles'] is String) ? (json['roles'] as String).split(',').map((r) => r.trim()).toList() : [],
      message: json['message'] ?? '',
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
  }

  bool get isAdmin => userRoles.contains('admin');
}