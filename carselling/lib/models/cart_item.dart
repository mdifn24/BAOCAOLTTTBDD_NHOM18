import '../services/car_api_service.dart';

class CartItem {
  final int id;
  final int carId;
  final String carTitle;
  final double price;
  final String thumbnailUrl;

  CartItem({
    required this.id,
    required this.carId,  
    required this.carTitle,
    required this.price,
    required this.thumbnailUrl,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    // Handle various numeric types that could come from API
    double parsePrice(dynamic value) {
      if (value == null) return 0.0;
      if (value is int) return value.toDouble();
      if (value is double) return value;
      if (value is String) return double.parse(value);
      return 0.0;
    }

    // Normalize thumbnail URL: backend may return a relative path or an absolute URL.
    final rawThumb = json['thumbnail_url'];
    final thumb = CarApiService.fullImageUrl(rawThumb is String ? rawThumb : null);

    return CartItem(
      id: json['id'] ?? 0,
      carId: json['car_id'] ?? 0,
      carTitle: json['car_title'] ?? '',
      price: parsePrice(json['price']),
      thumbnailUrl: thumb,
    );
  }
}