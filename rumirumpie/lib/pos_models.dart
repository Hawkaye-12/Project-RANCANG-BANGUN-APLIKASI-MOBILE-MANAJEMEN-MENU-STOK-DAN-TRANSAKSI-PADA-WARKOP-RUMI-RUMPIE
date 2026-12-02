int parseApiInt(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return num.tryParse(value.trim())?.toInt() ?? 0;
  return 0;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    required this.lowStockThreshold,
    required this.unit,
    this.imageData,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String category;
  final int price;
  final int stock;
  final int lowStockThreshold;
  final String unit;
  final String? imageData;
  final bool isActive;

  Product copyWith({
    String? name,
    String? category,
    int? price,
    int? stock,
    int? lowStockThreshold,
    String? unit,
    String? imageData,
    bool? isActive,
  }) => Product(
    id: id,
    name: name ?? this.name,
    category: category ?? this.category,
    price: price ?? this.price,
    stock: stock ?? this.stock,
    lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
    unit: unit ?? this.unit,
    imageData: imageData ?? this.imageData,
    isActive: isActive ?? this.isActive,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'price': price,
    'stock': stock,
    'lowStockThreshold': lowStockThreshold,
    'unit': unit,
    'imageData': imageData,
    'isActive': isActive,
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'].toString(),
    name: json['name'] as String,
    category: json['category'] as String,
    price: parseApiInt(json['price']),
    stock: parseApiInt(json['stock']),
    lowStockThreshold: parseApiInt(json['lowStockThreshold']),
    unit: json['unit'] as String,
    imageData: (json['image_url'] ?? json['imageData']) is String
        ? (json['image_url'] ?? json['imageData']) as String
        : null,
    isActive: json['isActive'] as bool? ?? true,
  );
}

class CartLine {
  const CartLine({
    required this.productId,
    required this.quantity,
    this.note = '',
  });

  final String productId;
  final int quantity;
  final String note;

  CartLine copyWith({int? quantity, String? note}) => CartLine(
    productId: productId,
    quantity: quantity ?? this.quantity,
    note: note ?? this.note,
  );
}

class CartState {
  CartState({
    Map<String, CartLine> items = const {},
    this.discount = 0,
    this.orderType = 'Meja',
    this.table = '1',
  }) : items = Map.unmodifiable(items);

  final Map<String, CartLine> items;
  final int discount;
  final String orderType;
  final String table;

  CartState copyWith({
    Map<String, CartLine>? items,
    int? discount,
    String? orderType,
    String? table,
  }) => CartState(
    items: items ?? this.items,
    discount: discount ?? this.discount,
    orderType: orderType ?? this.orderType,
    table: table ?? this.table,
  );
}

class SaleLine {
  const SaleLine({
    required this.productId,
    required this.name,
    required this.price,
    required this.quantity,
    this.note = '',
  });

  final String productId;
  final String name;
  final int price;
  final int quantity;
  final String note;

  Map<String, Object?> toJson() => {
    'productId': productId,
    'name': name,
    'price': price,
    'quantity': quantity,
    'note': note,
  };

  factory SaleLine.fromJson(Map<String, dynamic> json) => SaleLine(
    productId: json['productId'] as String,
    name: json['name'] as String,
    price: parseApiInt(json['price']),
    quantity: parseApiInt(json['quantity']),
    note: json['note'] as String? ?? '',
  );
}

class Sale {
  const Sale({
    required this.id,
    required this.createdAt,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.paid,
    required this.change,
    required this.paymentMethod,
    required this.table,
    this.cancelled = false,
    this.code,
  });

  final String id;
  final DateTime createdAt;
  final List<SaleLine> lines;
  final int subtotal;
  final int discount;
  final int total;
  final int paid;
  final int change;
  final String paymentMethod;
  final String table;
  final bool cancelled;
  final String? code;

  Sale copyWith({bool? cancelled}) => Sale(
    id: id,
    createdAt: createdAt,
    lines: lines,
    subtotal: subtotal,
    discount: discount,
    total: total,
    paid: paid,
    change: change,
    paymentMethod: paymentMethod,
    table: table,
    cancelled: cancelled ?? this.cancelled,
    code: code,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'lines': lines.map((line) => line.toJson()).toList(),
    'subtotal': subtotal,
    'discount': discount,
    'total': total,
    'paid': paid,
    'change': change,
    'paymentMethod': paymentMethod,
    'table': table,
    'cancelled': cancelled,
    'code': code,
  };

  factory Sale.fromJson(Map<String, dynamic> json) => Sale(
    id: json['id'].toString(),
    createdAt: DateTime.parse(json['createdAt'] as String),
    lines: (json['lines'] as List<dynamic>)
        .map(
          (line) => SaleLine.fromJson(Map<String, dynamic>.from(line as Map)),
        )
        .toList(),
    subtotal: parseApiInt(json['subtotal']),
    discount: parseApiInt(json['discount']),
    total: parseApiInt(json['total']),
    paid: parseApiInt(json['paid']),
    change: parseApiInt(json['change']),
    paymentMethod: json['paymentMethod'] as String,
    table: json['table'] as String,
    cancelled: json['cancelled'] as bool? ?? false,
    code: json['code'] as String?,
  );
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String productId;
  final String productName;
  final String type;
  final int quantity;
  final String reason;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'productId': productId,
    'productName': productName,
    'type': type,
    'quantity': quantity,
    'reason': reason,
    'createdAt': createdAt.toIso8601String(),
  };

  factory StockMovement.fromJson(Map<String, dynamic> json) => StockMovement(
    id: json['id'] as String,
    productId: json['productId'] as String,
    productName: json['productName'] as String,
    type: json['type'] as String,
    quantity: parseApiInt(json['quantity']),
    reason: json['reason'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
