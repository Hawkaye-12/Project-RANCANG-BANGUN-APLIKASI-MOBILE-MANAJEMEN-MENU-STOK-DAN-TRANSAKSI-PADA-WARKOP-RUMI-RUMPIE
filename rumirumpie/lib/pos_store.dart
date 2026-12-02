import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/config/api_config.dart';
import 'core/network/dio_client.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/category_repository.dart';
import 'data/repositories/product_repository.dart';
import 'data/repositories/report_repository.dart';
import 'data/repositories/stock_repository.dart';
import 'data/repositories/transaction_repository.dart';
import 'pos_models.dart';

@visibleForTesting
class PosStoreTestActions {
  const PosStoreTestActions({
    this.refresh,
    this.saveProduct,
    this.deleteProduct,
    this.createTransaction,
  });

  final Future<void> Function()? refresh;
  final Future<Map<String, dynamic>> Function(Product product)? saveProduct;
  final Future<String> Function(String id)? deleteProduct;
  final Future<Map<String, dynamic>> Function(Map<String, Object?> body)?
  createTransaction;
}

class PosStore extends ChangeNotifier {
  PosStore._(this.secureStorage, DioClient client, this._refreshOnTabChange)
    : _client = client,
      _auth = AuthRepository(client.dio),
      _categoryApi = CategoryRepository(client.dio),
      _productApi = ProductRepository(client.dio),
      _stockApi = StockRepository(client.dio),
      _transactionApi = TransactionRepository(client.dio),
      _reportApi = ReportRepository(client.dio) {
    _client.onUnauthorized = _onUnauthorized;
  }

  @visibleForTesting
  factory PosStore.forTesting({
    required List<Product> products,
    required Map<String, int> categories,
    PosStoreTestActions actions = const PosStoreTestActions(),
    bool refreshOnTabChange = false,
  }) {
    final testClient = DioClient();
    final store = PosStore._(testClient.storage, testClient, refreshOnTabChange)
      .._testActions = actions;
    store._products = List.unmodifiable(products);
    store._stockProducts = List.unmodifiable(products);
    store._categories = List.unmodifiable(categories.keys);
    store._categoryIds.addAll(categories);
    return store;
  }

  static const usernameKey = 'rumie_rumpi_username';
  static const passwordKey = 'rumie_rumpi_password_hash';
  static const tokenKey = ApiConfig.tokenKey;

  final FlutterSecureStorage secureStorage;
  final DioClient _client;
  final AuthRepository _auth;
  final CategoryRepository _categoryApi;
  final ProductRepository _productApi;
  final StockRepository _stockApi;
  final TransactionRepository _transactionApi;
  final ReportRepository _reportApi;
  final bool _refreshOnTabChange;
  PosStoreTestActions? _testActions;

  List<String> _categories = const [];
  List<String> get categories => _categories;
  List<Product> _products = const [];
  List<Product> get products => _products;
  List<Product> _stockProducts = const [];
  List<Product> get stockProducts => _stockProducts;
  List<Sale> _transactions = const [];
  List<Sale> get transactions => _transactions;
  List<StockMovement> _movements = const [];
  List<StockMovement> get movements => _movements;
  CartState _cartState = CartState();
  final Map<String, int> _categoryIds = {};
  Map<String, dynamic> _dailyReport = const {};
  Map<String, dynamic> get dailyReport => _dailyReport;
  List<Map<String, dynamic>> _salesDays = const [];
  List<Map<String, dynamic>> get salesDays => _salesDays;
  int _idCounter = 0;
  int _pendingRequests = 0;
  String _salesRange = 'weekly';
  bool _isOnline = false;
  bool _sessionExpired = false;
  String? _connectionError;

  static Future<PosStore> load() async {
    final secure = const FlutterSecureStorage();
    return PosStore._(secure, DioClient(storage: secure), true);
  }

  bool get isLoading => _pendingRequests > 0;
  bool get refreshOnTabChange => _refreshOnTabChange;
  bool get isOnline => _isOnline;
  bool get sessionExpired => _sessionExpired;
  String? get connectionError => _connectionError;
  int get dailyRevenue => parseApiInt(dailyReport['revenue']);
  int get dailyTransactionCount =>
      parseApiInt(dailyReport['transaction_count']);

  List<Product> get lowStockProducts => products
      .where((product) => product.stock <= product.lowStockThreshold)
      .toList();

  CartState get cartState => _cartState;
  Map<String, CartLine> get cart => _cartState.items;

  int get subtotal => cart.values.fold<int>(0, (sum, line) {
    final product = productById(line.productId);
    return sum + (product?.price ?? 0) * line.quantity;
  });

  Future<T> _perform<T>(Future<T> Function() action) async {
    _pendingRequests++;
    notifyListeners();
    try {
      final result = await action();
      _isOnline = true;
      _connectionError = null;
      return result;
    } catch (error) {
      _recordFailure(error);
      rethrow;
    } finally {
      _pendingRequests--;
      notifyListeners();
    }
  }

  void _recordFailure(Object error) {
    if (error is ApiException && error.statusCode != null) {
      _isOnline = true;
      _connectionError = null;
    } else {
      _isOnline = false;
      _connectionError = error.toString();
    }
  }

  void _onUnauthorized() {
    _sessionExpired = true;
    notifyListeners();
  }

  void clearSessionExpired() {
    _sessionExpired = false;
  }

  Future<bool> restoreSession() async {
    final token = await secureStorage.read(key: tokenKey);
    if (token == null || token.isEmpty) return false;
    try {
      await _perform(_auth.me);
      await refreshData();
    } catch (error) {
      _recordFailure(error);
    }
    return (await secureStorage.read(key: tokenKey))?.isNotEmpty ?? false;
  }

  Future<void> login(String username, String password) async {
    final response = await _perform(() => _auth.login(username, password));
    await secureStorage.write(
      key: tokenKey,
      value: response['token'] as String,
    );
    _sessionExpired = false;
    await refreshData();
  }

  Future<void> logout() async {
    Object? requestError;
    try {
      await _perform(_auth.logout);
    } catch (error) {
      requestError = error;
    } finally {
      await secureStorage.delete(key: tokenKey);
      _cartState = CartState();
      _transactions = const [];
      _products = const [];
      _stockProducts = const [];
      _categories = const [];
      _movements = const [];
      _dailyReport = const {};
      _salesDays = const [];
      _categoryIds.clear();
      _sessionExpired = false;
      notifyListeners();
    }
    if (requestError != null) throw requestError;
  }

  Future<void> refreshData() async {
    try {
      await _perform(_loadData);
    } catch (error) {
      _recordFailure(error);
      _connectionError = 'Gagal memperbarui data: ${error.toString()}';
      notifyListeners();
    }
  }

  Future<void> _refreshAfterWrite() async {
    try {
      final refresh = _testActions?.refresh;
      await _perform(refresh ?? _loadData);
    } catch (error) {
      _recordFailure(error);
      _connectionError =
          'Perubahan tersimpan, tetapi sinkronisasi gagal: $error';
      notifyListeners();
    }
  }

  Future<void> _loadData() async {
    final categoryRows = await _categoryApi.list();
    final categoryIds = {
      for (final row in categoryRows)
        row['name'] as String: parseApiInt(row['id']),
    };
    final productRows = await _productApi.list();
    final stockRows = await _stockApi.list();
    final transactionRows = await _transactionApi.list();
    final movementRows = await _stockApi.movements();
    final daily = await _reportApi.daily();
    final salesRows = await _reportApi.sales(_salesRange);

    _categoryIds
      ..clear()
      ..addAll(categoryIds);
    _categories = List.unmodifiable(categoryIds.keys);
    _products = List.unmodifiable(
      productRows.map((row) => _productFromJson(row, categoryIds: categoryIds)),
    );
    _stockProducts = List.unmodifiable(
      stockRows.map((row) => _productFromJson(row, categoryIds: categoryIds)),
    );
    _transactions = List.unmodifiable(transactionRows.map(_saleFromJson));
    _movements = List.unmodifiable(movementRows.map(_movementFromJson));
    _dailyReport = Map.unmodifiable({
      ...daily,
      if (daily['top_products'] case final List products)
        'top_products': List.unmodifiable(products),
    });
    _salesDays = List.unmodifiable(salesRows);
  }

  Future<void> refreshSales(bool monthly) async {
    _salesRange = monthly ? 'monthly' : 'weekly';
    await _perform(() => _loadSales(_salesRange));
  }

  Future<void> _loadSales(String range) async {
    _salesDays = List.unmodifiable(await _reportApi.sales(range));
  }

  List<T> _withUpdatedFirst<T>(
    List<T> items,
    T updated,
    bool Function(T item) matches,
  ) => List.unmodifiable([updated, ...items.where((item) => !matches(item))]);

  Product _productFromJson(
    Map<String, dynamic> json, {
    Map<String, int>? categoryIds,
  }) {
    final category = json['category'];
    var categoryName = category is Map
        ? category['name']?.toString() ?? ''
        : '';
    if (categoryName.isEmpty) {
      for (final entry in (categoryIds ?? _categoryIds).entries) {
        if (entry.value.toString() == json['category_id'].toString()) {
          categoryName = entry.key;
          break;
        }
      }
    }
    return Product(
      id: json['id'].toString(),
      name: json['name'] as String,
      category: categoryName,
      price: parseApiInt(json['price']),
      stock: parseApiInt(json['stock']),
      lowStockThreshold: parseApiInt(json['min_stock']),
      unit: 'unit',
      imageData: json['image_url'] as String?,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Sale _saleFromJson(Map<String, dynamic> json) {
    final rawItemRows = json['items'];
    if (rawItemRows is! List<Map<String, dynamic>>) {
      throw const ApiException(
        'Format respons API tidak valid: data transaksi.items harus berupa '
        'daftar objek.',
      );
    }
    final orderType = json['order_type'] as String? ?? 'take_away';
    final tableNumber = json['table_number']?.toString();
    return Sale(
      id: json['id'].toString(),
      code: json['code'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      lines: List.unmodifiable(
        rawItemRows.map((item) {
          return SaleLine(
            productId: item['product_id'].toString(),
            name: item['product_name'] as String,
            price: parseApiInt(item['price']),
            quantity: parseApiInt(item['quantity']),
            note: item['note'] as String? ?? '',
          );
        }),
      ),
      subtotal: parseApiInt(json['subtotal']),
      discount: parseApiInt(json['discount_amount']),
      total: parseApiInt(json['total']),
      paid: parseApiInt(json['amount_paid']),
      change: parseApiInt(json['change_amount']),
      paymentMethod: json['payment_method'] == 'qris' ? 'QRIS' : 'Tunai',
      table: orderType == 'dine_in'
          ? 'Meja ${tableNumber ?? ''}'
          : 'Bawa pulang',
      cancelled: json['status'] == 'cancelled',
    );
  }

  void _replaceProduct(Product product) {
    List<Product> replace(List<Product> products) => List.unmodifiable([
      for (final item in products)
        if (item.id != product.id) item,
      if (product.isActive) product,
    ]);

    _products = replace(_products);
    _stockProducts = replace(_stockProducts);
  }

  void _changeProductStock(String productId, int delta) {
    Product update(Product product) =>
        product.copyWith(stock: product.stock + delta);
    _products = List.unmodifiable(
      _products.map(
        (product) => product.id == productId ? update(product) : product,
      ),
    );
    _stockProducts = List.unmodifiable(
      _stockProducts.map(
        (product) => product.id == productId ? update(product) : product,
      ),
    );
  }

  void _prependMovement(StockMovement movement) {
    _movements = List.unmodifiable([movement, ..._movements]);
  }

  void _updateCategory(String id, String name, {String? oldName}) {
    final categoryId = int.tryParse(id);
    if (categoryId != null) {
      _categoryIds[oldName ?? name] = categoryId;
      if (oldName != null && oldName != name) _categoryIds.remove(oldName);
    }
    _categories = List.unmodifiable([
      for (final category in _categories)
        if (category == oldName) name else category,
      if (oldName == null && !_categories.contains(name)) name,
    ]);

    Product update(Product product) => product.copyWith(category: name);
    _products = List.unmodifiable(
      _products.map(
        (product) => product.category == oldName ? update(product) : product,
      ),
    );
    _stockProducts = List.unmodifiable(
      _stockProducts.map(
        (product) => product.category == oldName ? update(product) : product,
      ),
    );
  }

  void _updateSaleSummaries(Sale sale, {required bool cancelled}) {
    final today = DateTime.now();
    final saleDate = sale.createdAt;
    final isToday =
        saleDate.year == today.year &&
        saleDate.month == today.month &&
        saleDate.day == today.day;
    final sign = cancelled ? -1 : 1;

    if (isToday) {
      final topProducts =
          (_dailyReport['top_products'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .toList() ??
          <Map<String, dynamic>>[];
      for (final line in sale.lines) {
        final index = topProducts.indexWhere(
          (item) => item['product_id'].toString() == line.productId,
        );
        if (index >= 0) {
          final quantity =
              parseApiInt(topProducts[index]['quantity']) +
              sign * line.quantity;
          if (quantity <= 0) {
            topProducts.removeAt(index);
          } else {
            topProducts[index] = {...topProducts[index], 'quantity': quantity};
          }
        } else if (!cancelled) {
          topProducts.add({
            'product_id': int.tryParse(line.productId) ?? line.productId,
            'product_name': line.name,
            'quantity': line.quantity,
          });
        }
      }
      topProducts.sort(
        (a, b) =>
            parseApiInt(b['quantity']).compareTo(parseApiInt(a['quantity'])),
      );
      _dailyReport = Map.unmodifiable({
        ..._dailyReport,
        'revenue': dailyRevenue + sign * sale.total,
        'transaction_count': dailyTransactionCount + sign,
        'top_products': List.unmodifiable(topProducts.take(5)),
      });
    }

    final dateKey =
        '${saleDate.year.toString().padLeft(4, '0')}-${saleDate.month.toString().padLeft(2, '0')}-${saleDate.day.toString().padLeft(2, '0')}';
    _salesDays = List.unmodifiable([
      for (final row in _salesDays)
        if (row['date'] == dateKey)
          {
            ...row,
            'revenue': parseApiInt(row['revenue']) + sign * sale.total,
            'transaction_count': parseApiInt(row['transaction_count']) + sign,
          }
        else
          row,
      if (!cancelled && !_salesDays.any((row) => row['date'] == dateKey))
        {'date': dateKey, 'revenue': sale.total, 'transaction_count': 1},
    ]);
  }

  StockMovement _movementFromJson(Map<String, dynamic> json) {
    final type = switch (json['type']) {
      'in' => 'Masuk',
      'sale' => 'Penjualan',
      'damaged' => 'Rusak/basi',
      'cancel_return' => 'Pembatalan',
      _ => json['type'].toString(),
    };
    return StockMovement(
      id: json['id'].toString(),
      productId: json['product_id'].toString(),
      productName: json['product_name'] as String? ?? '',
      type: type,
      quantity: parseApiInt(json['quantity']).abs(),
      reason: json['reason'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Product? productById(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  String newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${++_idCounter}';

  Future<void> addToCart(String productId) async {
    final product = productById(productId);
    if (product == null || !product.isActive) {
      throw Exception('Produk tidak ditemukan atau tidak aktif.');
    }
    final current = cart[productId]?.quantity ?? 0;
    if (current >= product.stock) {
      throw Exception('Stok ${product.name} tidak mencukupi.');
    }
    final items = Map<String, CartLine>.from(_cartState.items);
    items[productId] =
        (items[productId] ?? CartLine(productId: productId, quantity: 0))
            .copyWith(quantity: current + 1);
    _cartState = _cartState.copyWith(items: items);
    notifyListeners();
  }

  void removeFromCart(String productId) {
    final line = _cartState.items[productId];
    if (line == null) return;
    final items = Map<String, CartLine>.from(_cartState.items);
    if (line.quantity <= 1) {
      items.remove(productId);
    } else {
      items[productId] = line.copyWith(quantity: line.quantity - 1);
    }
    _cartState = _cartState.copyWith(items: items);
    notifyListeners();
  }

  Future<void> updateCartNote(String productId, String note) async {
    final line = _cartState.items[productId];
    if (line == null) return;
    final items = Map<String, CartLine>.from(_cartState.items);
    items[productId] = line.copyWith(note: note);
    _cartState = _cartState.copyWith(items: items);
    notifyListeners();
  }

  void clearCart() {
    _cartState = _cartState.copyWith(items: const {});
    notifyListeners();
  }

  void setCartDiscount(int discount) {
    _cartState = _cartState.copyWith(discount: discount);
    notifyListeners();
  }

  void setCartOrderType(String orderType) {
    _cartState = _cartState.copyWith(orderType: orderType);
    notifyListeners();
  }

  void setCartTable(String table) {
    _cartState = _cartState.copyWith(table: table);
    notifyListeners();
  }

  Future<Sale> checkout({
    required String paymentMethod,
    required int paid,
    required int discount,
    required String table,
    required bool dineIn,
  }) async {
    if (cart.isEmpty) throw Exception('Keranjang masih kosong.');
    final body = <String, Object?>{
      'order_type': dineIn ? 'dine_in' : 'take_away',
      'table_number': dineIn ? table : null,
      'items': cart.values
          .map(
            (line) => {
              'product_id': int.parse(line.productId),
              'quantity': line.quantity,
              if (line.note.isNotEmpty) 'note': line.note,
            },
          )
          .toList(),
      'discount_type': discount > 0 ? 'nominal' : 'none',
      'discount_value': discount,
      'payment_method': paymentMethod == 'Tunai' ? 'cash' : 'qris',
      'amount_paid': paid,
    };
    final response = await _perform(
      () =>
          _testActions?.createTransaction?.call(body) ??
          _transactionApi.create(body),
    );
    final sale = _saleFromJson(response);
    _cartState = _cartState.copyWith(items: const {}, discount: 0);
    _transactions = _withUpdatedFirst(
      _transactions,
      sale,
      (item) => item.id == sale.id,
    );
    for (final line in sale.lines) {
      _changeProductStock(line.productId, -line.quantity);
      _prependMovement(
        StockMovement(
          id: 'local-sale-${sale.id}-${line.productId}',
          productId: line.productId,
          productName: line.name,
          type: 'Penjualan',
          quantity: line.quantity,
          reason: sale.code ?? 'Penjualan',
          createdAt: sale.createdAt,
        ),
      );
    }
    _updateSaleSummaries(sale, cancelled: false);
    notifyListeners();
    await _refreshAfterWrite();
    return sale;
  }

  Future<void> cancelSale(String saleId) async {
    final response = await _perform(
      () => _transactionApi.cancel(int.parse(saleId), 'Dibatalkan oleh kasir.'),
    );
    final cancelledSale = _saleFromJson(response);
    _transactions = _withUpdatedFirst(
      _transactions,
      cancelledSale,
      (item) => item.id == saleId,
    );
    for (final line in cancelledSale.lines) {
      _changeProductStock(line.productId, line.quantity);
      _prependMovement(
        StockMovement(
          id: 'local-cancel-${cancelledSale.id}-${line.productId}',
          productId: line.productId,
          productName: line.name,
          type: 'Pembatalan',
          quantity: line.quantity,
          reason: 'Pembatalan ${cancelledSale.code ?? cancelledSale.id}',
          createdAt: DateTime.now(),
        ),
      );
    }
    _updateSaleSummaries(cancelledSale, cancelled: true);
    notifyListeners();
    await _refreshAfterWrite();
  }

  Future<void> adjustStock(
    String productId,
    int quantity,
    String type,
    String reason,
  ) async {
    final response = await _perform(
      () => _stockApi.adjust(
        productId: int.parse(productId),
        quantity: quantity,
        incoming: type == 'Masuk',
        reason: reason,
      ),
    );
    final product = _productFromJson(response, categoryIds: _categoryIds);
    _replaceProduct(product);
    _prependMovement(
      StockMovement(
        id: 'local-stock-${DateTime.now().microsecondsSinceEpoch}',
        productId: product.id,
        productName: product.name,
        type: type,
        quantity: quantity,
        reason: reason,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    await _refreshAfterWrite();
  }

  Future<void> saveProduct(Product product) async {
    final categoryId = _categoryIds[product.category];
    if (categoryId == null) throw Exception('Kategori produk tidak ditemukan.');
    final existing = products.any((item) => item.id == product.id);
    final response = await _perform(
      () =>
          _testActions?.saveProduct?.call(product) ??
          _productApi.save(
            create: !existing,
            id: existing ? int.parse(product.id) : null,
            fields: {
              'category_id': categoryId,
              'name': product.name,
              'price': product.price,
              'stock': product.stock,
              'min_stock': product.lowStockThreshold,
              'is_active': product.isActive,
            },
            imageData: product.imageData,
          ),
    );
    _replaceProduct(_productFromJson(response, categoryIds: _categoryIds));
    notifyListeners();
    await _refreshAfterWrite();
  }

  Future<String> deleteProduct(String id) async {
    final message = await _perform(
      () =>
          _testActions?.deleteProduct?.call(id) ??
          _productApi.delete(int.parse(id)),
    );
    _products = List.unmodifiable(
      _products.where((product) => product.id != id),
    );
    _stockProducts = List.unmodifiable(
      _stockProducts.where((product) => product.id != id),
    );
    final items = Map<String, CartLine>.from(_cartState.items)..remove(id);
    _cartState = _cartState.copyWith(items: items);
    notifyListeners();
    await _refreshAfterWrite();
    return message;
  }

  Future<void> addCategory(String value) async {
    final name = value.trim();
    if (name.isEmpty) throw Exception('Nama kategori wajib diisi.');
    final category = await _perform(() => _categoryApi.create(name));
    _updateCategory(category['id'].toString(), category['name'] as String);
    notifyListeners();
    await _refreshAfterWrite();
  }

  Future<void> deleteCategory(String category) async {
    final id = _categoryIds[category];
    if (id == null) throw Exception('Kategori tidak ditemukan.');
    await _perform(() => _categoryApi.delete(id));
    _categoryIds.remove(category);
    _categories = List.unmodifiable(
      _categories.where((item) => item != category),
    );
    notifyListeners();
    await _refreshAfterWrite();
  }

  Future<void> renameCategory(String oldName, String newName) async {
    final id = _categoryIds[oldName];
    final name = newName.trim();
    if (id == null) throw Exception('Kategori tidak ditemukan.');
    if (name.isEmpty) throw Exception('Nama kategori wajib diisi.');
    final category = await _perform(() => _categoryApi.update(id, name));
    _updateCategory(
      category['id'].toString(),
      category['name'] as String,
      oldName: oldName,
    );
    notifyListeners();
    await _refreshAfterWrite();
  }
}
