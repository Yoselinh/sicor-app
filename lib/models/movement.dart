import 'package:cloud_firestore/cloud_firestore.dart';

enum MovementType { entrada, salida, cierreDia }

class StockMovement {
  final String       id;
  final String       userId;
  final String       productId;
  final String       productName;
  final MovementType type;
  final double       quantity;
  final String       unit;
  final DateTime     date;

  const StockMovement({
    required this.id,
    required this.userId,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.unit,
    required this.date,
  });

  String get typeLabel {
    switch (type) {
      case MovementType.entrada:   return 'Entrada';
      case MovementType.salida:    return 'Salida';
      case MovementType.cierreDia: return 'Cierre del día';
    }
  }

  factory StockMovement.fromMap(Map<String, dynamic> map, String id) {
    return StockMovement(
      id:          id,
      userId:      map['userId']      ?? '',
      productId:   map['productId']   ?? '',
      productName: map['productName'] ?? '',
      type: MovementType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => MovementType.entrada,
      ),
      quantity: (map['quantity'] ?? 0).toDouble(),
      unit:     map['unit']     ?? 'und',
      date:    (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'userId':      userId,
    'productId':   productId,
    'productName': productName,
    'type':        type.name,
    'quantity':    quantity,
    'unit':        unit,
    'date':        date,
  };
}