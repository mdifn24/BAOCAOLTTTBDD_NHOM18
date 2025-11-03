import 'dart:convert';

CarDetail carDetailFromJson(String str) => CarDetail.fromJson(json.decode(str));

class CarImage {
    final int id;
    final String imageUrl;
    final bool isThumbnail;

    CarImage({required this.id, required this.imageUrl, required this.isThumbnail});

    factory CarImage.fromJson(Map<String, dynamic> json) => CarImage(
        id: json['id'],
        imageUrl: json['image_url'],
        isThumbnail: json['is_thumbnail'] == 1 || json['is_thumbnail'] == true,
    );
}

class CarDetail {
    final int id;
    final String title;
    final String? description;
    final int year;
    final int mileage;
    final double price;
    final String make;
    final String model;
    final String showroomName;
    final String showroomAddress;
    final String showroomPhone;
    final List<CarImage> images;

    CarDetail({
        required this.id,
        required this.title,
        this.description,
        required this.year,
        required this.mileage,
        required this.price,
        required this.make,
        required this.model,
        required this.showroomName,
        required this.showroomAddress,
        required this.showroomPhone,
        required this.images,
    });

    factory CarDetail.fromJson(Map<String, dynamic> json) => CarDetail(
        id: json["id"],
        title: json["title"],
        description: json["description"],
        year: json["year"],
        mileage: json["mileage"],
        price: double.tryParse(json["price"].toString()) ?? 0.0,
        make: json["make"],
        model: json["model"],
        showroomName: json["showroom_name"],
        showroomAddress: json["showroom_address"],
        showroomPhone: json["showroom_phone"],
        images: json["images"] == null ? [] : List<CarImage>.from(json["images"].map((x) => CarImage.fromJson(x))),
    );
}
