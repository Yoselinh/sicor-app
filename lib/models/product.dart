import 'package:cloud_firestore/cloud_firestore.dart';

enum ProductUnit { und, kg, litros, sacos, cajas }

class Product {
  final String      userId;
  final String      id;
  final String      name;
  final String      sku;
  final String      barcode;
  final String      category;
  final String      providerName;
  final String      providerPhone;
  final String      providerRuc;
  final double      stock;
  final double      minStock;
  final ProductUnit unit;
  final double      costPrice;
  final double      salePrice;
  final bool        isBulk;
  final DateTime    createdAt;
  final DateTime    updatedAt;

  const Product({
    required this.userId,
    required this.id,
    required this.name,
    required this.sku,
    required this.barcode,
    required this.category,
    required this.providerName,
    required this.providerPhone,
    required this.providerRuc,
    required this.stock,
    required this.minStock,
    required this.unit,
    required this.costPrice,
    required this.salePrice,
    required this.isBulk,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isLowStock => stock <= minStock;
  double get stockValue => stock * costPrice;

  String get unitLabel {
    switch (unit) {
      case ProductUnit.und:    return 'und';
      case ProductUnit.kg:     return 'kg';
      case ProductUnit.litros: return 'L';
      case ProductUnit.sacos:  return 'sacos';
      case ProductUnit.cajas:  return 'cajas';
    }
  }

  factory Product.fromMap(Map<String, dynamic> map, String id) {
    return Product(
      userId:        map['userId']        ?? '',
      id:            id,
      name:          map['name']          ?? '',
      sku:           map['sku']           ?? '',
      barcode:       map['barcode']       ?? '',
      category:      map['category']      ?? 'Otros',
      providerName:  map['providerName']  ?? '',
      providerPhone: map['providerPhone'] ?? '',
      providerRuc:   map['providerRuc']   ?? '',
      stock:         (map['stock']        ?? 0).toDouble(),
      minStock:      (map['minStock']     ?? 5).toDouble(),
      unit: ProductUnit.values.firstWhere(
        (e) => e.name == map['unit'],
        orElse: () => ProductUnit.und,
      ),
      costPrice: (map['costPrice'] ?? 0).toDouble(),
      salePrice: (map['salePrice'] ?? 0).toDouble(),
      isBulk:    map['isBulk']    ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'userId':        userId,
    'name':          name,
    'sku':           sku,
    'barcode':       barcode,
    'category':      category,
    'providerName':  providerName,
    'providerPhone': providerPhone,
    'providerRuc':   providerRuc,
    'stock':         stock,
    'minStock':      minStock,
    'unit':          unit.name,
    'costPrice':     costPrice,
    'salePrice':     salePrice,
    'isBulk':        isBulk,
    'createdAt':     createdAt,
    'updatedAt':     updatedAt,
  };

  Product copyWith({
    String? userId,
    String? id,
    String? name,
    String? sku,
    String? barcode,
    String? category,
    String? providerName,
    String? providerPhone,
    String? providerRuc,
    double? stock,
    double? minStock,
    ProductUnit? unit,
    double? costPrice,
    double? salePrice,
    bool? isBulk,
  }) {
    return Product(
      userId:        userId        ?? this.userId,
      id:            id            ?? this.id,
      name:          name          ?? this.name,
      sku:           sku           ?? this.sku,
      barcode:       barcode       ?? this.barcode,
      category:      category      ?? this.category,
      providerName:  providerName  ?? this.providerName,
      providerPhone: providerPhone ?? this.providerPhone,
      providerRuc:   providerRuc   ?? this.providerRuc,
      stock:         stock         ?? this.stock,
      minStock:      minStock      ?? this.minStock,
      unit:          unit          ?? this.unit,
      costPrice:     costPrice     ?? this.costPrice,
      salePrice:     salePrice     ?? this.salePrice,
      isBulk:        isBulk        ?? this.isBulk,
      createdAt:     createdAt,
      updatedAt:     DateTime.now(),
    );
  }
}