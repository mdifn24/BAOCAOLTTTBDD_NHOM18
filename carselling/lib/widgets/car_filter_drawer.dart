import 'package:flutter/material.dart';

class CarFilterDrawer extends StatefulWidget {
  final String? make;
  final String? model;
  final RangeValues? priceRange;
  final RangeValues? yearRange;
  final int? maxMileage;
  final String? sortBy;
  final bool? sortDesc;
  final Function(Map<String, dynamic>) onApplyFilters;
  final VoidCallback onResetFilters;

  const CarFilterDrawer({
    super.key,
    this.make,
    this.model,
    this.priceRange,
    this.yearRange,
    this.maxMileage,
    this.sortBy,
    this.sortDesc,
    required this.onApplyFilters,
    required this.onResetFilters,
  });

  @override
  State<CarFilterDrawer> createState() => _CarFilterDrawerState();
}

class _CarFilterDrawerState extends State<CarFilterDrawer> {
  final _makeController = TextEditingController();
  final _modelController = TextEditingController();
  late RangeValues _priceRange;
  late RangeValues _yearRange;
  late double _maxMileage;
  String _sortBy = 'price';
  bool _sortDesc = true;

  static const double minPrice = 0;
  static const double maxPrice = 10000000000; // 10 tỷ
  static final int currentYear = DateTime.now().year;
  static const int minYear = 1990;

  @override
  void initState() {
    super.initState();
    _makeController.text = widget.make ?? '';
    _modelController.text = widget.model ?? '';
    _priceRange = widget.priceRange ?? const RangeValues(minPrice, maxPrice);
    _yearRange = widget.yearRange ?? RangeValues(minYear.toDouble(), currentYear.toDouble());
    _maxMileage = widget.maxMileage?.toDouble() ?? 200000;
    _sortBy = widget.sortBy ?? 'price';
    _sortDesc = widget.sortDesc ?? true;
  }

  String _formatPrice(double value) {
    if (value >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(1)} tỷ';
    } else if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(0)} triệu';
    }
    return value.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  const Text(
                    'Bộ lọc tìm kiếm',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Hãng xe
                  TextField(
                    controller: _makeController,
                    decoration: const InputDecoration(
                      labelText: 'Hãng xe',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Model xe
                  TextField(
                    controller: _modelController,
                    decoration: const InputDecoration(
                      labelText: 'Model xe',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Khoảng giá
                  const Text(
                    'Khoảng giá',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  RangeSlider(
                    values: _priceRange,
                    min: minPrice,
                    max: maxPrice,
                    divisions: 100,
                    labels: RangeLabels(
                      _formatPrice(_priceRange.start),
                      _formatPrice(_priceRange.end),
                    ),
                    onChanged: (RangeValues values) {
                      setState(() {
                        _priceRange = values;
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  
                  // Năm sản xuất
                  const Text(
                    'Năm sản xuất',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  RangeSlider(
                    values: _yearRange,
                    min: minYear.toDouble(),
                    max: currentYear.toDouble(),
                    divisions: currentYear - minYear,
                    labels: RangeLabels(
                      _yearRange.start.toInt().toString(),
                      _yearRange.end.toInt().toString(),
                    ),
                    onChanged: (RangeValues values) {
                      setState(() {
                        _yearRange = values;
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  
                  // Số km đã đi tối đa
                  const Text(
                    'Số km đã đi tối đa',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Slider(
                    value: _maxMileage,
                    min: 0,
                    max: 200000,
                    divisions: 20,
                    label: '${_maxMileage.toInt()} km',
                    onChanged: (double value) {
                      setState(() {
                        _maxMileage = value;
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  
                  // Sắp xếp theo
                  const Text(
                    'Sắp xếp theo',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _sortBy,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'price',
                        child: Text('Giá'),
                      ),
                      DropdownMenuItem(
                        value: 'year',
                        child: Text('Năm sản xuất'),
                      ),
                      DropdownMenuItem(
                        value: 'mileage',
                        child: Text('Số km đã đi'),
                      ),
                    ],
                    onChanged: (String? value) {
                      if (value != null) {
                        setState(() {
                          _sortBy = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  
                  // Thứ tự sắp xếp
                  Row(
                    children: [
                      const Text('Thứ tự:'),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Tăng dần'),
                        selected: !_sortDesc,
                        onSelected: (bool selected) {
                          if (selected) {
                            setState(() {
                              _sortDesc = false;
                            });
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Giảm dần'),
                        selected: _sortDesc,
                        onSelected: (bool selected) {
                          if (selected) {
                            setState(() {
                              _sortDesc = true;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
            // Action buttons
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        widget.onResetFilters();
                        Navigator.pop(context);
                      },
                      child: const Text('Đặt lại'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        widget.onApplyFilters({
                          'make': _makeController.text,
                          'model': _modelController.text,
                          'minPrice': _priceRange.start.toInt(),
                          'maxPrice': _priceRange.end.toInt(),
                          'minYear': _yearRange.start.toInt(),
                          'maxYear': _yearRange.end.toInt(),
                          'maxMileage': _maxMileage.toInt(),
                          'sortBy': _sortBy,
                          'sortDesc': _sortDesc,
                        });
                        Navigator.pop(context);
                      },
                      child: const Text('Áp dụng'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _makeController.dispose();
    _modelController.dispose();
    super.dispose();
  }
}