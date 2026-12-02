import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_user.dart';

class Product {
  final String id, name, category, imageUrl, description;
  final int retailPrice, wholesalePrice, stock;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.imageUrl,
    required this.description,
    required this.retailPrice,
    required this.wholesalePrice,
    required this.stock,
  });

  // Approved dealers see wholesale price, everyone else sees retail
  int priceFor(AppUser? u) =>
      (u?.isApprovedDealer ?? false) ? wholesalePrice : retailPrice;

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return Product(
      id: d.id,
      name: m['name'] ?? '',
      category: m['category'] ?? '',
      imageUrl: m['imageUrl'] ?? '',
      description: m['description'] ?? '',
      retailPrice: (m['retailPrice'] ?? 0).toInt(),
      wholesalePrice: (m['wholesalePrice'] ?? 0).toInt(),
      stock: (m['stock'] ?? 0).toInt(),
    );
  }
}
