import 'package:flutter/material.dart';
import '../models/car.dart';
import '../services/car_api_service.dart';
import 'car_form_screen.dart';

class AdminCarListScreen extends StatefulWidget {
  const AdminCarListScreen({super.key});

  @override
  State<AdminCarListScreen> createState() => _AdminCarListScreenState();
}

class _AdminCarListScreenState extends State<AdminCarListScreen> {
  Future<List<Car>>? _futureCars;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _refreshCars();
  }

  Future<void> _refreshCars() async {
    final future = CarApiService.fetchCars();
    setState(() {
      _futureCars = future;
    });
    try {
      await future;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi tải danh sách xe: $e')),
        );
      }
    }
  }

  Future<void> _deleteCar(int carId) async {
    try {
      await CarApiService.deleteCar(carId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Xóa xe thành công')),
      );
      _hasChanges = true;
      await _refreshCars();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi xóa xe: $e')),
      );
    }
  }

  Widget _buildCarItem(Car car) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: car.thumbnailUrl != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.network(
                  car.thumbnailUrl!,
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Icon(Icons.error, color: Colors.grey),
                  ),
                ),
              )
            : Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(Icons.directions_car, color: Colors.grey),
              ),
        title: Text(car.title),
        subtitle: Text(
          '${car.make} ${car.model} - ${car.year}\n${(car.price / 1000000000).toStringAsFixed(2)} tỷ',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CarFormScreen(car: car),
                  ),
                );
                if (result == true) {
                  _hasChanges = true;
                  await _refreshCars();
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Xác nhận xóa'),
                    content: const Text('Bạn có chắc muốn xóa xe này?'),
                    actions: [
                      TextButton(
                        child: const Text('Hủy'),
                        onPressed: () => Navigator.pop(context),
                      ),
                      TextButton(
                        child: const Text('Xóa'),
                        onPressed: () {
                          Navigator.pop(context);
                          _deleteCar(car.id);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, _hasChanges);
        return false;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Quản lý xe'),
          actions: [
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CarFormScreen(),
                  ),
                );
                if (result == true) {
                  _hasChanges = true;
                  await _refreshCars();
                }
              },
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refreshCars,
          child: _futureCars == null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
                  ],
                )
              : FutureBuilder<List<Car>>(
                  future: _futureCars,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
                        ],
                      );
                    }

                    if (snapshot.hasError) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error_outline, size: 60, color: Colors.red),
                                const SizedBox(height: 16),
                                Text('Lỗi: ${snapshot.error}'),
                                const SizedBox(height: 8),
                                ElevatedButton(onPressed: _refreshCars, child: const Text('Thử lại')),
                              ],
                            ),
                          ),
                        ],
                      );
                    }

                    final cars = snapshot.data;
                    if (cars == null || cars.isEmpty) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 200, child: Center(child: Text('Không có xe nào. Kéo xuống để làm mới.'))),
                        ],
                      );
                    }

                    return ListView.builder(
                      itemCount: cars.length,
                      itemBuilder: (context, index) => _buildCarItem(cars[index]),
                    );
                  },
                ),
        ),
      ),
    );
  }
}