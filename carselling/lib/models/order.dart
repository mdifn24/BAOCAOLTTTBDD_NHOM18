class Order {
  final int id;
  final int userId;
  final int carId;
  final String carTitle;
  final double amount;
  final String status;
  final String paymentMethod;
  final String? qrCode;
  final String? buyerName;
  final String? buyerPhone;
  final String? buyerAddress;
  final DateTime createdAt;

  Order({
    required this.id,
    required this.userId,
    required this.carId,
    required this.carTitle,
    required this.amount,
    required this.status,
    required this.paymentMethod,
    this.qrCode,
    this.buyerName,
    this.buyerPhone,
    this.buyerAddress,
    required this.createdAt,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'],
      userId: json['user_id'],
      carId: json['car_id'],
      carTitle: json['car_title'],
  amount: double.tryParse(json['amount'].toString()) ?? 0.0,
      status: json['status'],
      paymentMethod: json['payment_method'],
      qrCode: json['qr_code'],
      buyerName: json['buyer_name'],
      buyerPhone: json['buyer_phone'],
      buyerAddress: json['buyer_address'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}