import 'package:cloud_firestore/cloud_firestore.dart';

enum EmpresaRubro {
  abarrotes,
  ferreteria,
  limpieza,
  farmacia,
  ropa,
  electronica,
  importadora,
  otra,
}

const Map<EmpresaRubro, List<String>> kCategoriasPorRubro = {
  EmpresaRubro.abarrotes:   ['Bebidas', 'Lácteos', 'Cereales y granos', 'Aceites y grasas', 'Conservas', 'Snacks y dulces', 'Condimentos'],
  EmpresaRubro.ferreteria:  ['Herramientas', 'Materiales de construcción', 'Electricidad', 'Plomería', 'Pinturas', 'Seguridad industrial'],
  EmpresaRubro.limpieza:    ['Limpieza del hogar', 'Higiene personal', 'Desinfectantes', 'Detergentes', 'Ambientadores'],
  EmpresaRubro.farmacia:    ['Medicamentos', 'Suplementos', 'Cuidado personal', 'Equipos médicos'],
  EmpresaRubro.ropa:        ['Ropa hombre', 'Ropa mujer', 'Ropa niños', 'Calzado', 'Accesorios'],
  EmpresaRubro.electronica: ['Celulares', 'Cómputo', 'Electrodomésticos', 'Audio y video', 'Accesorios electrónicos'],
  EmpresaRubro.importadora: ['Bebidas', 'Alimentos', 'Limpieza', 'Ropa', 'Electrónica', 'Juguetes', 'Papelería', 'Otros'],
  EmpresaRubro.otra:        [],
};

extension EmpresaRubroExt on EmpresaRubro {
  String get label {
    switch (this) {
      case EmpresaRubro.abarrotes:   return 'Abarrotes / Bodega';
      case EmpresaRubro.ferreteria:  return 'Ferretería';
      case EmpresaRubro.limpieza:    return 'Limpieza e higiene';
      case EmpresaRubro.farmacia:    return 'Farmacia';
      case EmpresaRubro.ropa:        return 'Ropa y calzado';
      case EmpresaRubro.electronica: return 'Electrónica';
      case EmpresaRubro.importadora: return 'Importadora / Multi-rubro';
      case EmpresaRubro.otra:        return 'Otra';
    }
  }

  String get icon {
    switch (this) {
      case EmpresaRubro.abarrotes:   return '🛒';
      case EmpresaRubro.ferreteria:  return '🔧';
      case EmpresaRubro.limpieza:    return '🧹';
      case EmpresaRubro.farmacia:    return '💊';
      case EmpresaRubro.ropa:        return '👕';
      case EmpresaRubro.electronica: return '📱';
      case EmpresaRubro.importadora: return '📦';
      case EmpresaRubro.otra:        return '🏪';
    }
  }
}

class AppUser {
  final String uid;
  final String email;
  final String nombre;
  final String empresa;
  final EmpresaRubro rubro;
  final String rubroPersonalizado;
  // Map<nombre, activa>
  final Map<String, bool> categorias;
  final DateTime createdAt;

  const AppUser({
    required this.uid,
    required this.email,
    required this.nombre,
    required this.empresa,
    required this.rubro,
    required this.rubroPersonalizado,
    required this.categorias,
    required this.createdAt,
  });

  // Solo categorías activas
  List<String> get categoriasActivas => categorias.entries
      .where((e) => e.value == true)
      .map((e) => e.key)
      .toList();

  // Todas las categorías (activas e inactivas)
  List<String> get todasLasCategorias => categorias.keys.toList();

  String get rubroLabel =>
      rubro == EmpresaRubro.otra && rubroPersonalizado.isNotEmpty
          ? rubroPersonalizado
          : rubro.label;

  factory AppUser.fromMap(Map<String, dynamic> map, String uid) {
    final rubroStr = map['rubro'] ?? 'otra';
    final rubro = EmpresaRubro.values.firstWhere(
      (e) => e.name == rubroStr,
      orElse: () => EmpresaRubro.otra,
    );

    // Compatibilidad con formato anterior (List<String>)
    Map<String, bool> categorias = {};
    final rawCats = map['categorias'];
    if (rawCats is Map) {
      categorias = Map<String, bool>.from(
          rawCats.map((k, v) => MapEntry(k.toString(), v == true)));
    } else if (rawCats is List) {
      for (final cat in rawCats) {
        categorias[cat.toString()] = true;
      }
    }

    return AppUser(
      uid:                uid,
      email:              map['email']              ?? '',
      nombre:             map['nombre']             ?? '',
      empresa:            map['empresa']            ?? '',
      rubro:              rubro,
      rubroPersonalizado: map['rubroPersonalizado'] ?? '',
      categorias:         categorias,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'email':              email,
    'nombre':             nombre,
    'empresa':            empresa,
    'rubro':              rubro.name,
    'rubroPersonalizado': rubroPersonalizado,
    'categorias':         categorias,
    'createdAt':          createdAt,
  };

  AppUser copyWith({
    String? nombre, String? empresa,
    EmpresaRubro? rubro, String? rubroPersonalizado,
    Map<String, bool>? categorias,
  }) {
    return AppUser(
      uid:                uid,
      email:              email,
      nombre:             nombre             ?? this.nombre,
      empresa:            empresa            ?? this.empresa,
      rubro:              rubro              ?? this.rubro,
      rubroPersonalizado: rubroPersonalizado ?? this.rubroPersonalizado,
      categorias:         categorias         ?? this.categorias,
      createdAt:          createdAt,
    );
  }
}