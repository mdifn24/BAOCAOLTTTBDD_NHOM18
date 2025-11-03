import 'package:flutter/material.dart';
import 'dart:async';

import '../models/car.dart';
import '../services/car_api_service.dart';
import '../screens/car_detail_screen.dart';
import '../screens/checkout_info_screen.dart';
import '../services/auth_service.dart';
import '../services/cart_service.dart';
import '../services/user_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'admin/admin_dashboard_screen.dart';
import '../widgets/car_filter_drawer.dart';
import '../widgets/app_drawer.dart';

class CarListScreen extends StatefulWidget {
  const CarListScreen({super.key});
  @override
  State<CarListScreen> createState() => CarListScreenState();
}

class CarListScreenState extends State<CarListScreen> {
  late Future<List<Car>> futureCars;
  final TextEditingController _searchController = TextEditingController();
  bool _isAdmin = false;
  String? _username;
  String? _avatarUrl;
  int _cartCount = 0;
  StreamSubscription? _userSubscription;
  
  // Filter state
  String? _make;
  String? _model;
  RangeValues? _priceRange;
  RangeValues? _yearRange;
  int? _maxMileage;
  String? _sortBy;
  bool? _sortDesc;

  @override
  void initState() {
    super.initState();
    _refresh(); // Sử dụng _refresh thay vì gán trực tiếp
    initUserRole();
    
    // Đăng ký lắng nghe sự thay đổi dữ liệu
    CarApiService.setOnDataChangeListener(() {
      if (mounted) {
        _refresh();
      }
    });

    // Listen to user changes
    _userSubscription = AuthService.userStream.listen((user) {
      if (mounted) {
        setState(() {
          _username = user?.username;
        });
        // Also refresh the profile to get latest avatar
        initUserRole();
      }
    });
  }

  Future<bool> _checkAuthAndShowLogin() async {
    final token = await AuthService.getToken();
    if (token != null) return true;

    if (!mounted) return false;
    
    // Show login prompt
    final result = await Navigator.pushNamed(context, '/');
    if (result == true) {
      // Login successful, refresh user state
      final isAdmin = await AuthService.isAdmin();
      final username = await AuthService.getUsername();
      if (mounted) {
        setState(() {
          _isAdmin = isAdmin;
          _username = username;
        });
      }
      return true;
    }
    return false;
  }

  Future<void> initUserRole() async {
    print('Initializing user role...'); // Debug log
    final isAdmin = await AuthService.isAdmin();
    final storage = const FlutterSecureStorage();
    
    try {
      // First try to get from storage for immediate update
      final storedAvatarUrl = await storage.read(key: 'avatar_url');
      final storedUsername = await storage.read(key: 'username');
      print('From storage - username: $storedUsername, avatar: $storedAvatarUrl');
      
      if (mounted && storedAvatarUrl != null && storedUsername != null) {
        setState(() {
          _isAdmin = isAdmin;
          _username = storedUsername;
          _avatarUrl = CarApiService.fullImageUrl(storedAvatarUrl);
        });
      }
      
      // Then fetch fresh profile data
      final profile = await UserService.getProfile();
      print('From API - profile: $profile');
      
      // Get avatar URL from profile
      String? avatarUrl;
      if (profile['avatar_url'] != null) {
        avatarUrl = profile['avatar_url'];
        avatarUrl = CarApiService.fullImageUrl(avatarUrl);
        print('Using avatar URL: $avatarUrl');
      }
      
      if (mounted) {
        final fullName = profile['full_name'];
        
        setState(() { 
          _isAdmin = isAdmin;
          _username = fullName;
          if (avatarUrl != null) {
            _avatarUrl = avatarUrl;
          }
        });
        
        // Store the updated values
        await storage.write(key: 'username', value: fullName);
        if (avatarUrl != null) {
          await storage.write(key: 'avatar_url', value: profile['avatar_url']); // Store relative URL
        }
        
        if (!isAdmin) {
          _loadCartCount();
        }
      }
    } catch (e) {
      print('Error loading profile: $e');
      
      // If API call fails, use stored values
      final storedUsername = await storage.read(key: 'username');
      final storedAvatarUrl = await storage.read(key: 'avatar_url');
      print('Fallback to storage - username: $storedUsername, avatar: $storedAvatarUrl');
      
      if (mounted) {
        setState(() { 
          _isAdmin = isAdmin;
          _username = storedUsername;
          _avatarUrl = storedAvatarUrl != null ? CarApiService.fullImageUrl(storedAvatarUrl) : null;
        });
        
        if (!isAdmin) {
          _loadCartCount();
        }
      }
    }
  }

  // Add a method to refresh profile data
  Future<void> refreshProfile() async {
    print('Refreshing profile data...'); // Debug log
    await initUserRole();
  }

  Future<void> _loadCartCount() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        if (!mounted) return;
        setState(() => _cartCount = 0);
        return;
      }
      
      final items = await CartService.getCartItems();
      if (!mounted) return;
      setState(() => _cartCount = items.length);
    } catch (e) {
      // show user-friendly error so it's clear why cart is empty
      if (!mounted) return;
      setState(() => _cartCount = 0);
      
      final msg = e.toString();
      if (!msg.contains('Chưa đăng nhập')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể tải giỏ hàng: $msg')),
        );
      }
    }
  }

  void _refresh() {
    setState(() {
      futureCars = CarApiService.fetchCars(
        make: _make,
        model: _model,
        minPrice: _priceRange?.start.toInt(),
        maxPrice: _priceRange?.end.toInt(),
        minYear: _yearRange?.start.toInt(),
        maxYear: _yearRange?.end.toInt(),
        maxMileage: _maxMileage,
        sortBy: _sortBy,
        sortDesc: _sortDesc,
      );
    });
  }

  void _resetFilters() {
    setState(() {
      _make = null;
      _model = null;
      _priceRange = null;
      _yearRange = null;
      _maxMileage = null;
      _sortBy = null;
      _sortDesc = null;
      _searchController.clear();
      _refresh();
    });
  }

  void _applyFilters(Map<String, dynamic> filters) {
    setState(() {
      _make = filters['make'];
      _model = filters['model'];
      _priceRange = RangeValues(
        filters['minPrice'].toDouble(),
        filters['maxPrice'].toDouble(),
      );
      _yearRange = RangeValues(
        filters['minYear'].toDouble(),
        filters['maxYear'].toDouble(),
      );
      _maxMileage = filters['maxMileage'];
      _sortBy = filters['sortBy'];
      _sortDesc = filters['sortDesc'];
      _searchController.text = _make ?? '';
      _refresh();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _userSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: _isAdmin 
          ? const Text('Danh sách xe') 
          : Row(
              children: [
                Hero(
                  tag: 'user-avatar',
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pushNamed(context, '/profile/edit');
                    },
                    child: Container(
                      width: 32,
                      height: 32,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.grey[200],
                      ),
                      child: ClipOval(
                        child: _avatarUrl != null
                          ? Image.network(
                              _avatarUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return const Icon(Icons.person, size: 20, color: Colors.grey);
                              },
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return const Center(
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                );
                              },
                            )
                          : const Icon(Icons.person, size: 20, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    'Xin chào${_username != null ? ' ' + _username! : ''}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
        actions: _isAdmin
            ? [
                IconButton(
                  tooltip: 'Quản lý (Admin)',
                  icon: const Icon(Icons.admin_panel_settings),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AdminDashboardScreen()),
                    );
                    // Luôn refresh sau khi quay về từ màn hình admin, kể cả khi không có thay đổi
                    setState(() {
                      futureCars = CarApiService.fetchCars(
                        make: _make,
                        model: _model,
                        minPrice: _priceRange?.start.toInt(),
                        maxPrice: _priceRange?.end.toInt(),
                        minYear: _yearRange?.start.toInt(),
                        maxYear: _yearRange?.end.toInt(),
                        maxMileage: _maxMileage,
                        sortBy: _sortBy,
                        sortDesc: _sortDesc,
                      );
                    });
                  },
                ),
                IconButton(
                  tooltip: 'Đăng xuất',
                  icon: const Icon(Icons.logout),
                  onPressed: () async {
                    await AuthService.logout();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã đăng xuất')));
                    Navigator.pushReplacementNamed(context, '/');
                  },
                ),
              ]
            : [
                // Cart icon with badge
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Giỏ hàng',
                        icon: const Icon(Icons.shopping_cart),
                        onPressed: () async {
                          await Navigator.pushNamed(context, '/cart');
                          // refresh count after returning from cart
                          _loadCartCount();
                        },
                      ),
                      if (_cartCount > 0)
                        Positioned(
                          right: 6,
                          top: 8,
                          child: CircleAvatar(
                            radius: 9,
                            backgroundColor: Colors.red,
                            child: Text(
                              '$_cartCount',
                              style: const TextStyle(color: Colors.white, fontSize: 10),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
      ),
      body: Column(
        children: [
          // Search bar & Filter button
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Tìm theo hãng xe...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.grey[100],
                    ),
                    onChanged: (value) {
                      setState(() {
                        _make = value;
                        _refresh();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (context) => SizedBox(
                        height: MediaQuery.of(context).size.height * 0.9,
                        child: CarFilterDrawer(
                          make: _make,
                          model: _model,
                          priceRange: _priceRange,
                          yearRange: _yearRange,
                          maxMileage: _maxMileage,
                          sortBy: _sortBy,
                          sortDesc: _sortDesc,
                          onApplyFilters: _applyFilters,
                          onResetFilters: _resetFilters,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.filter_alt),
                ),
              ],
            ),
          ),
          // Car list
          Expanded(
            child: FutureBuilder<List<Car>>(
              future: futureCars,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(child: Text('Lỗi: ${snapshot.error}'));
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('Không có xe nào để hiển thị.'));
                }

                List<Car> cars = snapshot.data!;
                // make layout so each car occupies about half the screen height (one per row)
                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 1,
                    childAspectRatio: MediaQuery.of(context).size.width / (MediaQuery.of(context).size.height * 0.5),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: cars.length,
                  itemBuilder: (context, index) {
                    final car = cars[index];
                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CarDetailScreen(carId: car.id),
                          ),
                        );
                      },
                      child: Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Car Image
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(12),
                                  ),
                                  image: car.thumbnailUrl != null
                                      ? DecorationImage(
                                          image: NetworkImage(car.thumbnailUrl!),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                ),
                                child: car.thumbnailUrl == null
                                    ? const Center(
                                        child: Icon(
                                          Icons.directions_car,
                                          size: 70,
                                          color: Colors.grey,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            // Car Info
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    car.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${car.make} ${car.model} - ${car.year}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${(car.price / 1000000000).toStringAsFixed(2)} tỷ',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  // Action buttons: Buy Now and Add to Cart
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () async {
                                            try {
                                              final isAuthed = await _checkAuthAndShowLogin();
                                              if (!isAuthed) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(content: Text('Vui lòng đăng nhập để tiếp tục')),
                                                );
                                                return;
                                              }
                                              
                                              Navigator.push(
                                                context, 
                                                MaterialPageRoute(
                                                  builder: (context) => CheckoutInfoScreen(car: car),
                                                ),
                                              );
                                            } catch (e) {
                                              if (!mounted) return;
                                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
                                            }
                                          },
                                          child: const Text('Mua ngay'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () async {
                                            try {
                                              final insertedId = await CartService.addToCart(car.id);
                                              // refresh cart count
                                              await _loadCartCount();
                                              if (!mounted) return;
                                              if (insertedId != null) {
                                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã thêm vào giỏ hàng')));
                                              } else {
                                                // still success but no id returned
                                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã thêm vào giỏ hàng')));
                                              }
                                            } catch (e) {
                                              if (!mounted) return;
                                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi thêm giỏ hàng: $e')));
                                            }
                                          },
                                          child: const Text('Thêm vào giỏ'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}