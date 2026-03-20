import 'dart:async';
import 'dart:math';

class ProductService {
  static const int pageSize = 10;

  // ====== LUỒNG 1: LOAD DANH SÁCH ======
  Future<List<Map<String, dynamic>>> fetchProducts(int page) async {
    await Future.delayed(const Duration(milliseconds: 500));

    final start = (page - 1) * pageSize;

    return List.generate(pageSize, (index) {
      final id = start + index + 1;

      return {
        'id': 'SP-${id.toString().padLeft(5, '0')}',
        'name': 'Sản phẩm số $id',
        'unit': 'Cái',
        'price': (Random().nextInt(5000000) + 100000).toString(),
      };
    });
  }

  // ====== LUỒNG 2: LOAD TỒN KHO (CỰC CHẬM) ======
  Future<int> fetchStock(String productId) async {
    await Future.delayed(const Duration(seconds: 60)); // giả lập 1 phút
    return 10;
  }

  // ====== LUỒNG 3: LOAD MEDIA ======
  Future<Map<String, dynamic>> fetchMedia(String productId) async {
    await Future.delayed(const Duration(milliseconds: 300));

    return {
      'image': 'https://picsum.photos/200?random=$productId',
      'video': 'https://samplelib.com/lib/preview/mp4/sample-5s.mp4',
    };
  }

  // ====== COMBINE 3 LUỒNG ======
  Future<List<Map<String, dynamic>>> fetchFullProducts(int page) async {
    final products = await fetchProducts(page);

    // chạy song song cho từng product
    final futures = products.map((product) async {
      final id = product['id'];

      final results = await Future.wait([fetchStock(id), fetchMedia(id)]);

      return {...product, 'stock': results[0], 'media': results[1]};
    }).toList();

    return await Future.wait(futures);
  }
}
