import 'package:http/http.dart' as http;
import '../models/car.dart';
import '../models/car_detail.dart';
import 'dart:io';
import 'dart:convert';

class CarApiService {
    static Function? _onDataChange;
    // --- Cải thiện: Tách phần base URL ra để dễ quản lý ---
    // Callback để thông báo khi dữ liệu thay đổi
    static void setOnDataChangeListener(Function callback) {
        _onDataChange = callback;
    }

    // Hàm để gọi callback khi dữ liệu thay đổi
    static void notifyDataChanged() {
        if (_onDataChange != null) {
            _onDataChange!();
        }
    }

    static String get baseUrl {
        // Android emulator needs special IP to reach host machine
        if (Platform.isAndroid) {
            return 'http://10.0.2.2:3000';
        } else if (Platform.isIOS) {
            return 'http://127.0.0.1:3000';
        } else {
            return 'http://localhost:3000';
        }
    }

    // Check if server is reachable
    static Future<bool> checkConnection() async {
        try {
            final response = await http.get(
                Uri.parse(baseUrl),
                headers: {
                    'Accept': 'application/json',
                    'User-Agent': 'Flutter/1.0',
                }
            ).timeout(const Duration(seconds: 5));
            print('Server connection test: ${response.statusCode}');
            return response.statusCode == 200;
        } catch (e) {
            print('Server connection error: $e');
            return false;
        }
    }

    // Thêm xe mới
    // Thêm xe mới (hỗ trợ upload ảnh)
    static Future<Car> createCar(Map<String, dynamic> carData, {File? thumbnail, List<File>? images}) async {
        final uri = Uri.parse('$baseUrl/api/cars');

        try {
            if (thumbnail == null && (images == null || images.isEmpty)) {
                // Gửi JSON như trước
                // Ensure showroom_id is properly formatted
                final formattedData = Map<String, dynamic>.from(carData);
                if (formattedData.containsKey('showroomId')) {
                    formattedData['showroom_id'] = formattedData.remove('showroomId');
                }

                final response = await http.post(
                    uri,
                    headers: {'Content-Type': 'application/json'},
                    body: json.encode(formattedData),
                );

                if (response.statusCode == 201) {
                    return Car.fromJson(json.decode(response.body));
                } else {
                    throw Exception('Không thể tạo xe mới. Mã lỗi: ${response.statusCode}');
                }
            }

            // Multipart request
            final request = http.MultipartRequest('POST', uri);
            request.fields.addAll(carData.map((k, v) => MapEntry(k, v.toString())));

            if (thumbnail != null) {
                request.files.add(await http.MultipartFile.fromPath('thumbnail', thumbnail.path));
            }

            if (images != null) {
                for (final f in images) {
                    request.files.add(await http.MultipartFile.fromPath('images', f.path));
                }
            }

            final streamed = await request.send();
            final response = await http.Response.fromStream(streamed);

            if (response.statusCode == 201) {
                final car = Car.fromJson(json.decode(response.body));
                notifyDataChanged(); // Thông báo dữ liệu đã thay đổi
                return car;
            } else {
                throw Exception('Không thể tạo xe mới. Mã lỗi: ${response.statusCode}. Body: ${response.body}');
            }
        } catch (e) {
            throw Exception('Lỗi khi tạo xe mới: $e');
        }
    }

    // Cập nhật thông tin xe
    // Cập nhật thông tin xe (hỗ trợ upload ảnh)
    static Future<Car> updateCar(int carId, Map<String, dynamic> carData, {File? thumbnail, List<File>? images}) async {
        final uri = Uri.parse('$baseUrl/api/cars/$carId');

        try {
            if (thumbnail == null && (images == null || images.isEmpty)) {
                // Ensure showroom_id is properly formatted
                final formattedData = Map<String, dynamic>.from(carData);
                if (formattedData.containsKey('showroomId')) {
                    formattedData['showroom_id'] = formattedData.remove('showroomId');
                }

                final response = await http.put(
                    uri,
                    headers: {'Content-Type': 'application/json'},
                    body: json.encode(formattedData),
                );

                if (response.statusCode == 200) {
                    final car = Car.fromJson(json.decode(response.body));
                    notifyDataChanged();
                    return car;
                } else {
                    throw Exception('Không thể cập nhật xe. Mã lỗi: ${response.statusCode}');
                }
            }

            final request = http.MultipartRequest('PUT', uri);
            request.fields.addAll(carData.map((k, v) => MapEntry(k, v.toString())));

            if (thumbnail != null) {
                request.files.add(await http.MultipartFile.fromPath('thumbnail', thumbnail.path));
            }

            if (images != null) {
                for (final f in images) {
                    request.files.add(await http.MultipartFile.fromPath('images', f.path));
                }
            }

            final streamed = await request.send();
            final response = await http.Response.fromStream(streamed);

            if (response.statusCode == 200) {
                final car = Car.fromJson(json.decode(response.body));
                notifyDataChanged();
                return car;
            } else {
                throw Exception('Không thể cập nhật xe. Mã lỗi: ${response.statusCode}. Body: ${response.body}');
            }
        } catch (e) {
            throw Exception('Lỗi khi cập nhật xe: $e');
        }
    }

    // Xóa xe
    static Future<void> deleteCar(int carId) async {
        final url = Uri.parse('$baseUrl/api/cars/$carId');
        
        try {
            final response = await http.delete(url);

            if (response.statusCode != 200 && response.statusCode != 204) {
                throw Exception('Không thể xóa xe. Mã lỗi: ${response.statusCode}');
            }
            // notify listeners so UI lists refresh
            notifyDataChanged();
        } catch (e) {
            throw Exception('Lỗi khi xóa xe: $e');
        }
    }

    // Xóa image by id
    static Future<void> deleteImage(int imageId) async {
        final url = Uri.parse('$baseUrl/api/car_images/$imageId');
        try {
            final response = await http.delete(url);
            if (response.statusCode != 200 && response.statusCode != 204) {
                throw Exception('Không thể xóa ảnh. Mã lỗi: ${response.statusCode}');
            }
        } catch (e) {
            throw Exception('Lỗi khi xóa ảnh: $e');
        }
    }

    // Helper to build a full URL for images returned by the API
    static String fullImageUrl(String? path) {
        if (path == null || path.isEmpty) return '';
        if (path.startsWith('http')) return path;
        return '$baseUrl$path';
    }

        // Lấy danh sách xe (hỗ trợ tìm kiếm và lọc)
        static Future<List<Car>> fetchCars({
          String? make,
          String? model,
          int? minPrice,
          int? maxPrice,
          int? minYear,
          int? maxYear,
          int? maxMileage,
          String? sortBy,
          bool? sortDesc,
        }) async {
          final queryParams = <String, String>{};
          
          if (make != null && make.isNotEmpty) queryParams['make'] = make;
          if (model != null && model.isNotEmpty) queryParams['model'] = model;
          if (minPrice != null) queryParams['minPrice'] = minPrice.toString();
          if (maxPrice != null) queryParams['maxPrice'] = maxPrice.toString();
          if (minYear != null) queryParams['minYear'] = minYear.toString();
          if (maxYear != null) queryParams['maxYear'] = maxYear.toString();
          if (maxMileage != null) queryParams['maxMileage'] = maxMileage.toString();
          if (sortBy != null) queryParams['sortBy'] = sortBy;
          if (sortDesc != null) queryParams['sortDesc'] = sortDesc.toString();
          
          final uri = Uri.parse('$baseUrl/api/cars').replace(
            queryParameters: queryParams.isEmpty ? null : queryParams,
          );

        print('Đang gọi đến URL: $uri');

        try {
            final response = await http.get(uri);
            print('Status Code: ${response.statusCode}');

            if (response.statusCode == 200) {
                final parsed = carFromJson(response.body);
                // Map to new Car instances with full thumbnail URLs when present
                final result = parsed.map((c) {
                    final thumb = c.thumbnailUrl != null && c.thumbnailUrl!.isNotEmpty
                        ? fullImageUrl(c.thumbnailUrl)
                        : c.thumbnailUrl;
                    return Car(
                        id: c.id,
                        title: c.title,
                        price: c.price,
                        year: c.year,
                        mileage: c.mileage,
                        make: c.make,
                        model: c.model,
                        showroomId: c.showroomId,
                        thumbnailUrl: thumb,
                    );
                }).toList();
                return result;
            } else {
                throw Exception('Không thể tải danh sách xe. Mã lỗi: ${response.statusCode}');
            }
        } catch (e) {
            throw Exception('Lỗi kết nối đến server: $e');
        }
    }

    static Future<CarDetail> fetchCarDetails(int carId) async {
        final url = Uri.parse('$baseUrl/api/cars/$carId');
        print('Đang gọi đến URL: $url'); // Dòng này giúp debug
        
        try {
            print('Bắt đầu request đến API...');
            final response = await http.get(url);
            print('Status Code: ${response.statusCode}'); // Dòng này giúp debug
            print('Response Body: ${response.body}'); // In ra response body để debug

            if (response.statusCode == 200) {
                return carDetailFromJson(response.body);
            } else {
                throw Exception('Không thể tải chi tiết xe. Mã lỗi: ${response.statusCode}');
            }
        } catch (e) {
            throw Exception('Lỗi kết nối đến server: $e');
        }
    }
}

