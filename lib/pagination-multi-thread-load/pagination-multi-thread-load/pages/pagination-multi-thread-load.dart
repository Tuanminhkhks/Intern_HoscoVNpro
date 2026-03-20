import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class PaginationMultiThreadLoad extends StatelessWidget {
  const PaginationMultiThreadLoad({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Quản lý kho',
      theme: ThemeData(
        fontFamily: 'Public Sans', // Font tùy chỉnh (cần có trong pubspec.yaml)
        primaryColor: const Color(0xFF0284c7),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0284c7),
          background: const Color(0xFFF8FAFC),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFF0F172A)),
          bodyMedium: TextStyle(color: Color(0xFF334155)),
        ),
      ),
      home: const ProductListScreen(),
    );
  }
}

// ==========================================
// 1. MODEL & SERVICE (BACKEND GIẢ LẬP)
// ==========================================

class Product {
  final String id;
  final String name;
  final String unit;
  final String price;
  
  // Dữ liệu load sau (có thể null)
  int? stock; 
  String? imageUrl;

  Product({
    required this.id,
    required this.name,
    required this.unit,
    required this.price,
    this.stock,
    this.imageUrl,
  });
}

class ProductService {
  // Singleton để giữ dữ liệu 100k không bị tạo lại
  static final ProductService _instance = ProductService._internal();
  factory ProductService() => _instance;
  ProductService._internal();

  final Random _random = Random();
  final int _totalItems = 100000; // 100k dữ liệu
  List<Product>? _database;

  // Khởi tạo dữ liệu giả lập
  Future<void> initDatabase() async {
    if (_database != null) return;
    
    // Giả lập độ trễ tạo DB ban đầu
    await Future.delayed(const Duration(milliseconds: 500));
    
    _database = List.generate(_totalItems, (index) {
      return Product(
        id: 'SP-${(index + 1).toString().padLeft(5, '0')}',
        name: 'Sản phẩm mẫu #${index + 1}',
        unit: ['Cái', 'Hộp', 'Đôi', 'Bộ', 'Kg'][_random.nextInt(5)],
        price: '${(_random.nextInt(50000) + 10)}.000đ',
      );
    });
  }

  int get totalPages => (_totalItems / 10).ceil();

  // --- LUỒNG 1: LOAD THÔNG TIN CƠ BẢN ---
  Future<List<Product>> fetchBasicInfo(int page) async {
    await initDatabase();
    await Future.delayed(const Duration(milliseconds: 300)); // Giả lập network

    int start = (page - 1) * 10;
    int end = start + 10;
    if (start >= _database!.length) return [];
    if (end > _database!.length) end = _database!.length;

    // Trả về bản sao chỉ chứa thông tin cơ bản
    return _database!.sublist(start, end).map((p) => Product(
      id: p.id,
      name: p.name,
      unit: p.unit,
      price: p.price,
    )).toList();
  }

  // --- LUỒNG 2: LOAD TỒN KHO (CHẬM) ---
  // Yêu cầu: Sleep 1 phút. Đang để 1 giây để demo.
  Stream<Map<String, int>> getStockStream(List<String> ids) async* {
    for (String id in ids) {
      // ĐỔI THÀNH: Duration(minutes: 1) NẾU MUỐN ĐÚNG YÊU CẦU
      await Future.delayed(const Duration(seconds: 1)); 
      yield {id: 10}; // Trả về tồn kho 10
    }
  }

  // --- LUỒNG 3: LOAD ẢNH (CHỈ ẢNH) ---
  Stream<Map<String, String>> getImageStream(List<String> ids) async* {
    for (String id in ids) {
      await Future.delayed(const Duration(milliseconds: 400));
      // Random ảnh từ picsum
      final url = 'https://picsum.photos/seed/$id/400/400'; 
      yield {id: url};
    }
  }
}

// ==========================================
// 2. GIAO DIỆN (UI)
// ==========================================

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final ProductService _service = ProductService();
  
  List<Product> _products = [];
  int _currentPage = 1;
  bool _isLoadingPage = true;

  // Quản lý luồng tải nền
  StreamSubscription? _stockSub;
  StreamSubscription? _imageSub;

  @override
  void initState() {
    super.initState();
    _loadPage(1);
  }

  @override
  void dispose() {
    _cancelStreams();
    super.dispose();
  }

  void _cancelStreams() {
    _stockSub?.cancel();
    _imageSub?.cancel();
  }

  Future<void> _loadPage(int page) async {
    _cancelStreams(); // Hủy luồng cũ khi chuyển trang
    
    setState(() {
      _isLoadingPage = true;
      _currentPage = page;
    });

    // LUỒNG 1: Tải cơ bản
    final data = await _service.fetchBasicInfo(page);
    
    if (!mounted) return;
    
    setState(() {
      _products = data;
      _isLoadingPage = false;
    });

    // Bắt đầu tải nền cho Luồng 2 & 3
    _startBackgroundLoading();
  }

  void _startBackgroundLoading() {
    final ids = _products.map((p) => p.id).toList();

    // LUỒNG 2: Tồn kho
    _stockSub = _service.getStockStream(ids).listen((data) {
      final id = data.keys.first;
      final stock = data.values.first;
      _updateProduct(id, stock: stock);
    });

    // LUỒNG 3: Ảnh
    _imageSub = _service.getImageStream(ids).listen((data) {
      final id = data.keys.first;
      final url = data.values.first;
      _updateProduct(id, imageUrl: url);
    });
  }

  void _updateProduct(String id, {int? stock, String? imageUrl}) {
    if (!mounted) return;
    setState(() {
      final index = _products.indexWhere((p) => p.id == id);
      if (index != -1) {
        if (stock != null) _products[index].stock = stock;
        if (imageUrl != null) _products[index].imageUrl = imageUrl;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: _isLoadingPage
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                    itemCount: _products.length,
                    itemBuilder: (context, index) {
                      return _buildProductCard(_products[index]);
                    },
                  ),
          ),
          _buildFooter(context),
        ],
      ),
    );
  }

  // --- HEADER SECTION ---
  Widget _buildHeader(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Danh sách sản phẩm',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => _loadPage(_currentPage),
                  icon: const Icon(Icons.refresh),
                  style: IconButton.styleFrom(foregroundColor: Colors.grey.shade600),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: InputDecoration(
                hintText: 'Tìm kiếm',
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 15),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                prefixIcon: Icon(Icons.search, color: Colors.grey.shade400, size: 22),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF0284c7), width: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- PRODUCT CARD ---
  Widget _buildProductCard(Product product) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4, offset: const Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // PHẦN HÌNH ẢNH (LUỒNG 3)
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: product.imageUrl == null
                    ? const ShimmerEffect() // Shimmer khi chưa có ảnh
                    : Image.network(
                        product.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (c, o, s) => const Icon(Icons.error, color: Colors.red), // Xử lý lỗi ảnh
                      ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ID Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284c7).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      product.id,
                      style: const TextStyle(
                        color: Color(0xFF0284c7),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1, color: Color(0xFFF8FAFC)),
                  const SizedBox(height: 8),
                  
                  // Footer Info
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("Đơn vị: ${product.unit}", style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            const SizedBox(height: 4),
                            // HIỂN THỊ TỒN KHO (LUỒNG 2)
                            if (product.stock == null)
                               Container(width: 60, height: 12, decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(4)))
                            else
                              Text(
                                "Tồn kho: ${product.stock}",
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('ĐƠN GIÁ', style: TextStyle(fontSize: 10, color: Colors.grey.shade400, fontWeight: FontWeight.w500)),
                          Text(product.price, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0284c7))),
                        ],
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
  }

  // --- FOOTER PAGINATION ---
  Widget _buildFooter(BuildContext context) {
    bool canNext = _currentPage < _service.totalPages;
    bool canPrev = _currentPage > 1;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, -4)),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          OutlinedButton.icon(
            onPressed: canPrev ? () => _loadPage(_currentPage - 1) : null,
            icon: const Icon(Icons.chevron_left, size: 18),
            label: const Text('Trước'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.grey.shade600,
              side: BorderSide(color: Colors.grey.shade300),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Trang '),
                TextSpan(text: '$_currentPage', style: const TextStyle(fontWeight: FontWeight.bold)),
                const TextSpan(text: ' của '),
                TextSpan(text: '${_service.totalPages}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w500),
            ),
          ),
          ElevatedButton.icon(
            onPressed: canNext ? () => _loadPage(_currentPage + 1) : null,
            icon: const Icon(Icons.chevron_right, size: 18),
            label: const Text('Tiếp'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284c7),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 3. SHIMMER EFFECT
// ==========================================
class ShimmerEffect extends StatefulWidget {
  const ShimmerEffect({super.key});

  @override
  State<ShimmerEffect> createState() => _ShimmerEffectState();
}

class _ShimmerEffectState extends State<ShimmerEffect> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
    _animation = Tween<double>(begin: -1.0, end: 2.0).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return ShaderMask(
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.centerRight,
              colors: const [Color(0xFFE2E8F0), Color(0xFFF1F5F9), Color(0xFFE2E8F0)],
              stops: const [0.0, 0.5, 1.0],
              transform: _SlideGradientTransform(_animation.value),
            ).createShader(bounds);
          },
          blendMode: BlendMode.srcATop,
          child: Container(color: Colors.white),
        );
      },
    );
  }
}

class _SlideGradientTransform extends GradientTransform {
  final double slidePercent;
  const _SlideGradientTransform(this.slidePercent);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * slidePercent, 0.0, 0.0);
  }
}