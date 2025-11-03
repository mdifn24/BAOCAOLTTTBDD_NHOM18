import 'dart:convert';

// Hàm helper để chuyển đổi chuỗi JSON thành danh sách các đối tượng Car
List<Car> carFromJson(String str) => List<Car>.from(json.decode(str).map((x) => Car.fromJson(x)));

class Car {
    final int id;
    final String title;
    final double price;
    final int year;
    final int mileage;
    final String make;
    final String model;
    final int showroomId;
    final String? thumbnailUrl; // Có thể là null

    Car({
        required this.id,
        required this.title,
        required this.price,
        required this.year,
        required this.mileage,
        required this.make,
        required this.model,
        required this.showroomId,
        this.thumbnailUrl,
    });

    // Factory constructor để tạo một đối tượng Car từ một map (JSON)
    factory Car.fromJson(Map<String, dynamic> json) => Car(
        id: json["id"],
        title: json["title"],
        price: double.tryParse(json["price"].toString()) ?? 0.0, // Chuyển đổi an toàn
        year: json["year"],
        mileage: json["mileage"],
        make: json["make"],
        model: json["model"],
        showroomId: json["showroom_id"] ?? json["showroomId"] ?? 1, // Handle both formats with fallback
        thumbnailUrl: json["thumbnail_url"],
    );

    // Chuyển đổi đối tượng Car thành Map để gửi lên server
    Map<String, dynamic> toJson() => {
        "id": id,
        "title": title,
        "price": price,
        "year": year,
        "mileage": mileage,
        "make": make,
        "model": model,
        "showroom_id": showroomId,
        "thumbnail_url": thumbnailUrl,
    };
}
