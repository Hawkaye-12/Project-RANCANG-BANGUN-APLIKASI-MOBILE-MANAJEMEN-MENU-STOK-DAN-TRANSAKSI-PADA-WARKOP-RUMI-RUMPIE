import 'dart:async';
import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'pos_models.dart';
import 'pos_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RumieRumpiApp());
}

class RumieRumpiApp extends StatelessWidget {
  const RumieRumpiApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF386641);
    return MaterialApp(
      title: 'Rumie Rumpi POS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          surface: const Color(0xFFF7F8F4),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F8F4),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F8F4),
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE7EAE3)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: seed, width: 1.5),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE9ECE6)),
          ),
        ),
      ),
      home: const AppBootstrap(),
    );
  }
}

class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  late final Future<PosStore> _store = PosStore.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PosStore>(
      future: _store,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _StartupError(error: snapshot.error.toString());
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return AuthGate(store: snapshot.data!);
      },
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});
  final String error;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            const Text('Aplikasi gagal memuat data.'),
            const SizedBox(height: 8),
            SelectableText(error, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.store});
  final PosStore store;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _checking = true;
  bool _signedIn = false;
  String? _sessionError;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_checkExpiredSession);
    _checkSession();
  }

  @override
  void dispose() {
    widget.store.removeListener(_checkExpiredSession);
    super.dispose();
  }

  void _checkExpiredSession() {
    if (!widget.store.sessionExpired) return;
    widget.store.clearSessionExpired();
    if (mounted) setState(() => _signedIn = false);
  }

  Future<void> _checkSession() async {
    try {
      final signedIn = await widget.store.restoreSession();
      if (!mounted) return;
      setState(() {
        _signedIn = signedIn;
        _checking = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sessionError = error.toString();
        _checking = false;
      });
    }
  }

  void _onAuthenticated() {
    setState(() => _signedIn = true);
  }

  void _onLoggedOut() {
    setState(() => _signedIn = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_sessionError != null) {
      return _StartupError(error: _sessionError!);
    }
    if (!_signedIn) {
      return LoginPage(store: widget.store, onAuthenticated: _onAuthenticated);
    }
    return PosHome(store: widget.store, onLogout: _onLoggedOut);
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.store,
    required this.onAuthenticated,
  });
  final PosStore store;
  final VoidCallback onAuthenticated;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.login(_name.text.trim(), _password.text);
      widget.onAuthenticated();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(
                            Icons.storefront_rounded,
                            size: 38,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Selamat datang',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Masuk ke Rumie Rumpi POS untuk melanjutkan.',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _name,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Nama pengguna',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Nama pengguna wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Kata sandi',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Kata sandi wajib diisi';
                          }
                          return null;
                        },
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text('Masuk'),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Gunakan akun admin yang dibuat oleh backend.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PosHome extends StatefulWidget {
  const PosHome({super.key, required this.store, required this.onLogout});
  final PosStore store;
  final VoidCallback onLogout;

  @override
  State<PosHome> createState() => _PosHomeState();
}

class _PosHomeState extends State<PosHome> {
  int _index = 0;

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    if (widget.store.refreshOnTabChange) {
      unawaited(widget.store.refreshData());
    }
  }

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.space_dashboard_outlined),
      selectedIcon: Icon(Icons.space_dashboard),
      label: 'Ringkasan',
    ),
    NavigationDestination(
      icon: Icon(Icons.point_of_sale_outlined),
      selectedIcon: Icon(Icons.point_of_sale),
      label: 'Kasir',
    ),
    NavigationDestination(
      icon: Icon(Icons.receipt_long_outlined),
      selectedIcon: Icon(Icons.receipt_long),
      label: 'Transaksi',
    ),
    NavigationDestination(
      icon: Icon(Icons.inventory_2_outlined),
      selectedIcon: Icon(Icons.inventory_2),
      label: 'Stok',
    ),
    NavigationDestination(
      icon: Icon(Icons.restaurant_menu_outlined),
      selectedIcon: Icon(Icons.restaurant_menu),
      label: 'Menu',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final pages = [
          DashboardPage(store: widget.store, onNavigate: _selectTab),
          CashierPage(store: widget.store),
          TransactionsPage(store: widget.store),
          StockPage(store: widget.store),
          ProductsPage(store: widget.store),
        ];
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                const Icon(Icons.storefront_rounded, size: 25),
                const SizedBox(width: 10),
                const Text('Rumie Rumpi'),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: widget.store.isOnline
                        ? const Color(0xFFEAF2E6)
                        : const Color(0xFFFFF3D8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    widget.store.isOnline ? 'ONLINE' : 'OFFLINE',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              if (widget.store.lowStockProducts.isNotEmpty)
                IconButton(
                  tooltip: 'Stok menipis',
                  onPressed: () => _selectTab(3),
                  icon: Badge(
                    label: Text('${widget.store.lowStockProducts.length}'),
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: 'Akun',
                onSelected: (value) async {
                  if (value != 'logout') return;
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Keluar dari akun?'),
                      content: const Text(
                        'Data lokal tetap tersimpan di perangkat ini.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Batal'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Keluar'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    try {
                      await widget.store.logout();
                      widget.onLogout();
                    } catch (error) {
                      widget.onLogout();
                      if (context.mounted) {
                        _showSnack(context, error.toString(), isError: true);
                      }
                    }
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'logout',
                    child: ListTile(
                      leading: Icon(Icons.logout),
                      title: Text('Keluar akun'),
                    ),
                  ),
                ],
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: CircleAvatar(
                    radius: 17,
                    child: Icon(Icons.person, size: 19),
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              if (widget.store.isLoading)
                const LinearProgressIndicator(minHeight: 2),
              if (widget.store.connectionError case final error?)
                Material(
                  color: const Color(0xFFFFF3D8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.wifi_off, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tidak terhubung ke API: $error',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        TextButton(
                          onPressed: widget.store.refreshData,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: IndexedStack(index: _index, children: pages),
                ),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _selectTab,
            destinations: _destinations,
          ),
        );
      },
    );
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.store,
    required this.onNavigate,
  });
  final PosStore store;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final rawTopProducts = store.dailyReport['top_products'];
    final topProducts = rawTopProducts is List<Map<String, dynamic>>
        ? rawTopProducts
        : const <Map<String, dynamic>>[];
    final bestSeller = topProducts.isEmpty
        ? 'Belum ada penjualan'
        : topProducts.first['product_name']?.toString() ??
              'Belum ada penjualan';

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > 900;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _PageHeading(
              title: 'Ringkasan hari ini',
              subtitle: _dateLabel(today),
              trailing: FilledButton.tonalIcon(
                onPressed: () => onNavigate(1),
                icon: const Icon(Icons.add),
                label: const Text('Transaksi baru'),
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _MetricCard(
                  label: 'Pendapatan',
                  value: _money(store.dailyRevenue),
                  icon: Icons.payments_outlined,
                  tint: const Color(0xFFE5F0E2),
                  width: wide ? 250 : 160,
                ),
                _MetricCard(
                  label: 'Transaksi',
                  value: '${store.dailyTransactionCount}',
                  icon: Icons.receipt_long_outlined,
                  tint: const Color(0xFFE9ECF8),
                  width: wide ? 250 : 160,
                ),
                _MetricCard(
                  label: 'Produk terlaris',
                  value: bestSeller,
                  icon: Icons.local_fire_department_outlined,
                  tint: const Color(0xFFFFEFE3),
                  width: wide ? 250 : 160,
                ),
                _MetricCard(
                  label: 'Stok menipis',
                  value: '${store.lowStockProducts.length} produk',
                  icon: Icons.warning_amber_rounded,
                  tint: const Color(0xFFFFF3D8),
                  width: wide ? 250 : 160,
                ),
              ],
            ),
            const SizedBox(height: 22),
            _SalesChart(store: store),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Transaksi terbaru',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => onNavigate(2),
                  child: const Text('Lihat semua'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (store.transactions.isEmpty)
              const _EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'Belum ada transaksi',
                message: 'Transaksi yang selesai akan tampil di sini.',
              )
            else
              ...store.transactions
                  .take(4)
                  .map(
                    (sale) => _SaleTile(
                      sale: sale,
                      onTap: () => showSaleDetail(context, sale),
                    ),
                  ),
          ],
        );
      },
    );
  }
}

class _SalesChart extends StatefulWidget {
  const _SalesChart({required this.store});
  final PosStore store;

  @override
  State<_SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<_SalesChart> {
  bool _monthly = false;

  @override
  Widget build(BuildContext context) {
    final count = _monthly ? 30 : 7;
    final values = List<int>.generate(count, (index) {
      final date = DateTime.now().subtract(Duration(days: count - index - 1));
      final key =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      for (final row in widget.store.salesDays) {
        if (row['date'] == key) return parseApiInt(row['revenue']);
      }
      return 0;
    });
    final maxValue = values.fold<int>(
      0,
      (max, value) => value > max ? value : max,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Grafik penjualan',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _monthly ? '30 hari terakhir' : '7 hari terakhir',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Minggu')),
                    ButtonSegment(value: true, label: Text('Bulan')),
                  ],
                  selected: {_monthly},
                  onSelectionChanged: (value) {
                    setState(() => _monthly = value.first);
                    widget.store.refreshSales(_monthly);
                  },
                  showSelectedIcon: false,
                ),
              ],
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 205,
              child: BarChart(
                BarChartData(
                  maxY: (maxValue * 1.25).toDouble().clamp(
                    1000,
                    double.infinity,
                  ),
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: const Color(0xFFE9ECE6), strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 52,
                        getTitlesWidget: (value, _) => Text(
                          _shortMoney(value.toInt()),
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, _) {
                          final index = value.toInt();
                          if (index < 0 || index >= count) {
                            return const SizedBox.shrink();
                          }
                          final date = DateTime(
                            DateTime.now().year,
                            DateTime.now().month,
                            DateTime.now().day,
                          ).subtract(Duration(days: count - index - 1));
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _monthly ? '${date.day}' : _weekday(date.weekday),
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List<BarChartGroupData>.generate(
                    count,
                    (index) => BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: values[index].toDouble(),
                          width: _monthly ? 5 : 20,
                          color: const Color(0xFF386641),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CashierPage extends StatefulWidget {
  const CashierPage({super.key, required this.store});
  final PosStore store;

  @override
  State<CashierPage> createState() => _CashierPageState();
}

class _CashierPageState extends State<CashierPage> {
  String _category = 'Semua';
  String _search = '';
  late final TextEditingController _table;
  late final TextEditingController _discount;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _table = TextEditingController(text: widget.store.cartState.table);
    _discount = TextEditingController(
      text: widget.store.cartState.discount.toString(),
    );
  }

  @override
  void dispose() {
    _table.dispose();
    _discount.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Product> get _filteredProducts {
    final query = _search.trim().toLowerCase();
    return widget.store.products.where((product) {
      if (!product.isActive) return false;
      final categoryMatch =
          _category == 'Semua' || product.category == _category;
      final searchMatch =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query);
      return categoryMatch && searchMatch;
    }).toList();
  }

  int get _discountValue {
    return widget.store.cartState.discount.clamp(0, widget.store.subtotal);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > 900;
          final menu = _buildMenu(context);
          final cart = _buildCart(context);
          return Padding(
            padding: const EdgeInsets.all(16),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 7, child: menu),
                      const SizedBox(width: 16),
                      SizedBox(width: 350, child: cart),
                    ],
                  )
                : Column(
                    children: [
                      Expanded(child: menu),
                      const SizedBox(height: 12),
                      SizedBox(height: 330, child: cart),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final categories = ['Semua', ...widget.store.categories];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PageHeading(
          title: 'Kasir',
          subtitle: 'Pilih menu untuk mulai membuat pesanan.',
          trailing: Text(
            '${widget.store.cart.values.fold<int>(0, (count, line) => count + line.quantity)} item',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _search = value),
          decoration: const InputDecoration(
            hintText: 'Cari nama menu...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = categories[index];
              return ChoiceChip(
                label: Text(category),
                selected: category == _category,
                onSelected: (_) => setState(() => _category = category),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _filteredProducts.isEmpty
              ? const _EmptyState(
                  icon: Icons.search_off,
                  title: 'Menu tidak ditemukan',
                  message: 'Coba kata kunci atau kategori lain.',
                )
              : GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.sizeOf(context).width > 1150
                        ? 4
                        : 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.94,
                  ),
                  itemCount: _filteredProducts.length,
                  itemBuilder: (context, index) {
                    final product = _filteredProducts[index];
                    return _ProductCard(
                      product: product,
                      onTap: product.stock > 0
                          ? () async {
                              try {
                                await widget.store.addToCart(product.id);
                                if (!context.mounted) return;
                                _showSnack(
                                  context,
                                  '${product.name} ditambahkan',
                                );
                              } catch (error) {
                                if (context.mounted) {
                                  _showSnack(
                                    context,
                                    error.toString(),
                                    isError: true,
                                  );
                                }
                              }
                            }
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCart(BuildContext context) {
    final subtotal = widget.store.subtotal;
    final total = (subtotal - _discountValue).clamp(0, subtotal);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pesanan',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: widget.store.clearCart,
                  child: const Text('Kosongkan'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: widget.store.cart.isEmpty
                  ? const Center(
                      child: Text(
                        'Keranjang masih kosong',
                        style: TextStyle(color: Colors.black54),
                      ),
                    )
                  : ListView(
                      children: widget.store.cart.values.map((line) {
                        final product = widget.store.productById(
                          line.productId,
                        );
                        if (product == null) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: _ProductAvatar(
                                  product: product,
                                  size: 44,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${_money(product.price)} × ${line.quantity}',
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (line.note.isNotEmpty)
                                      Text(
                                        'Catatan: ${line.note}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    TextButton(
                                      onPressed: () => _editNote(context, line),
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: const Size(10, 25),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        line.note.isEmpty
                                            ? '+ Catatan'
                                            : 'Ubah catatan',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    widget.store.removeFromCart(line.productId),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text(
                                '${line.quantity}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    widget.store.addToCart(line.productId),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
            ),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: widget.store.cartState.orderType,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Pesanan'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Meja',
                        child: Text('Makan di tempat'),
                      ),
                      DropdownMenuItem(
                        value: 'Bawa pulang',
                        child: Text('Bawa pulang'),
                      ),
                    ],
                    onChanged: (value) =>
                        widget.store.setCartOrderType(value ?? 'Meja'),
                  ),
                ),
                if (widget.store.cartState.orderType == 'Meja') ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 78,
                    child: TextField(
                      controller: _table,
                      keyboardType: TextInputType.number,
                      onChanged: widget.store.setCartTable,
                      decoration: const InputDecoration(labelText: 'Meja'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _discount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) =>
                  widget.store.setCartDiscount(int.tryParse(value) ?? 0),
              decoration: const InputDecoration(
                labelText: 'Diskon (Rp)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),
            _SummaryRow(label: 'Subtotal', value: _money(subtotal)),
            _SummaryRow(label: 'Diskon', value: '- ${_money(_discountValue)}'),
            const Divider(height: 18),
            _SummaryRow(label: 'Total', value: _money(total), bold: true),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.store.isLoading || widget.store.cart.isEmpty
                    ? null
                    : () => _checkout(context, total),
                icon: widget.store.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.payments_outlined),
                label: Text(
                  widget.store.isLoading ? 'Memproses...' : 'Pilih pembayaran',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editNote(BuildContext context, CartLine line) async {
    final controller = TextEditingController(text: line.note);
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Catatan pesanan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          maxLength: 120,
          decoration: const InputDecoration(hintText: 'Contoh: less sugar'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note != null) await widget.store.updateCartNote(line.productId, note);
  }

  Future<void> _checkout(BuildContext context, int total) async {
    final payment = await showDialog<_PaymentResult>(
      context: context,
      builder: (context) => PaymentDialog(total: total),
    );
    if (payment == null || !context.mounted) return;
    try {
      final sale = await widget.store.checkout(
        paymentMethod: payment.method,
        paid: payment.paid,
        discount: _discountValue,
        table: widget.store.cartState.orderType == 'Meja'
            ? widget.store.cartState.table
            : 'Bawa pulang',
        dineIn: widget.store.cartState.orderType == 'Meja',
      );
      _discount.text = '0';
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => ReceiptDialog(sale: sale),
      );
    } catch (error) {
      if (!context.mounted) return;
      _showSnack(
        context,
        error.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }
}

class _PaymentResult {
  const _PaymentResult(this.method, this.paid);
  final String method;
  final int paid;
}

class PaymentDialog extends StatefulWidget {
  const PaymentDialog({super.key, required this.total});
  final int total;

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  String _method = 'Tunai';
  final _cash = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _cash.text = widget.total.toString();
  }

  @override
  void dispose() {
    _cash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cash = int.tryParse(_cash.text) ?? 0;
    return AlertDialog(
      title: const Text('Pembayaran'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SummaryRow(
              label: 'Total tagihan',
              value: _money(widget.total),
              bold: true,
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'Tunai',
                  label: Text('Tunai'),
                  icon: Icon(Icons.payments_outlined),
                ),
                ButtonSegment(
                  value: 'QRIS',
                  label: Text('QRIS manual'),
                  icon: Icon(Icons.qr_code_2),
                ),
              ],
              selected: {_method},
              onSelectionChanged: (values) =>
                  setState(() => _method = values.first),
            ),
            if (_method == 'Tunai') ...[
              const SizedBox(height: 16),
              TextField(
                controller: _cash,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Uang diterima',
                  prefixText: 'Rp ',
                ),
              ),
              const SizedBox(height: 8),
              _SummaryRow(
                label: 'Kembalian',
                value: _money(cash - widget.total),
              ),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 18),
                child: Text(
                  'Konfirmasi pembayaran QRIS secara manual sebelum menyelesaikan transaksi.',
                  style: TextStyle(color: Colors.black54),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_method == 'Tunai' && cash < widget.total) {
              setState(
                () => _error = 'Uang diterima kurang dari total tagihan.',
              );
              return;
            }
            Navigator.pop(
              context,
              _PaymentResult(_method, _method == 'Tunai' ? cash : widget.total),
            );
          },
          child: const Text('Selesaikan'),
        ),
      ],
    );
  }
}

class ReceiptDialog extends StatelessWidget {
  const ReceiptDialog({super.key, required this.sale});
  final Sale sale;

  Future<Uint8List> _pdfBytes() async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(16),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                'RUMIE RUMPI',
                style: pw.TextStyle(
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Center(child: pw.Text('Struk pembayaran')),
            pw.SizedBox(height: 10),
            pw.Text('No: ${sale.code ?? sale.id}'),
            pw.Text('Waktu: ${_dateTimeLabel(sale.createdAt)}'),
            pw.Text('Pesanan: ${sale.table}'),
            pw.Text('Pembayaran: ${sale.paymentMethod}'),
            pw.Divider(),
            ...sale.lines.map(
              (line) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 5),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text('${line.name} x${line.quantity}'),
                    ),
                    pw.Text(_money(line.price * line.quantity)),
                  ],
                ),
              ),
            ),
            pw.Divider(),
            _pdfRow('Subtotal', sale.subtotal),
            _pdfRow('Diskon', -sale.discount),
            _pdfRow('Total', sale.total, bold: true),
            _pdfRow('Dibayar', sale.paid),
            _pdfRow('Kembalian', sale.change),
            pw.SizedBox(height: 14),
            pw.Center(child: pw.Text('Terima kasih, sampai jumpa!')),
          ],
        ),
      ),
    );
    return document.save();
  }

  pw.Widget _pdfRow(String label, int amount, {bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              _money(amount),
              style: pw.TextStyle(
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Row(
      children: [
        Icon(Icons.check_circle, color: Color(0xFF386641)),
        SizedBox(width: 10),
        Text('Transaksi berhasil'),
      ],
    ),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No. ${sale.code ?? sale.id}',
            style: const TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 12),
          ...sale.lines.map(
            (line) => _SummaryRow(
              label: '${line.name} × ${line.quantity}',
              value: _money(line.price * line.quantity),
            ),
          ),
          const Divider(height: 20),
          _SummaryRow(label: 'Total', value: _money(sale.total), bold: true),
          _SummaryRow(label: 'Kembalian', value: _money(sale.change)),
        ],
      ),
    ),
    actions: [
      TextButton.icon(
        onPressed: () async {
          final bytes = await _pdfBytes();
          await Printing.sharePdf(
            bytes: bytes,
            filename: 'struk-${sale.code ?? sale.id}.pdf',
          );
        },
        icon: const Icon(Icons.share_outlined),
        label: const Text('Bagikan PDF'),
      ),
      FilledButton.icon(
        onPressed: () async {
          final bytes = await _pdfBytes();
          await Printing.layoutPdf(onLayout: (_) async => bytes);
        },
        icon: const Icon(Icons.print_outlined),
        label: const Text('Cetak'),
      ),
    ],
  );
}

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key, required this.store});
  final PosStore store;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    final sales = widget.store.transactions.where((sale) {
      if (_range == null) return true;
      final start = DateTime(
        _range!.start.year,
        _range!.start.month,
        _range!.start.day,
      );
      final end = DateTime(
        _range!.end.year,
        _range!.end.month,
        _range!.end.day,
        23,
        59,
        59,
      );
      return !sale.createdAt.isBefore(start) && !sale.createdAt.isAfter(end);
    }).toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _PageHeading(
          title: 'Riwayat transaksi',
          subtitle: '${sales.length} transaksi',
          trailing: OutlinedButton.icon(
            onPressed: () async {
              final selected = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
                initialDateRange: _range,
                helpText: 'Pilih rentang tanggal',
              );
              if (selected != null) setState(() => _range = selected);
            },
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(
              _range == null
                  ? 'Filter tanggal'
                  : '${_dateOnly(_range!.start)} – ${_dateOnly(_range!.end)}',
            ),
          ),
        ),
        if (_range != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() => _range = null),
              child: const Text('Hapus filter'),
            ),
          ),
        const SizedBox(height: 14),
        if (sales.isEmpty)
          const _EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Transaksi tidak ditemukan',
            message: 'Coba ubah filter tanggal atau selesaikan transaksi baru.',
          )
        else
          ...sales.map(
            (sale) => _SaleTile(
              sale: sale,
              onTap: () => showSaleDetail(
                context,
                sale,
                onCancel: sale.cancelled
                    ? null
                    : () => _cancelSale(context, sale),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _cancelSale(BuildContext context, Sale sale) async {
    var saving = false;
    String? errorMessage;
    final cancelled = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Batalkan transaksi?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Transaksi ${sale.code ?? sale.id} akan ditandai batal dan stok akan dikembalikan.',
              ),
              if (errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(errorMessage!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context, false),
              child: const Text('Kembali'),
            ),
            FilledButton.tonal(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        await widget.store.cancelSale(sale.id);
                        if (context.mounted) Navigator.pop(context, true);
                      } catch (error) {
                        if (context.mounted) {
                          setDialogState(() {
                            saving = false;
                            errorMessage = error.toString();
                          });
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Ya, batalkan'),
            ),
          ],
        ),
      ),
    );
    if (cancelled == true && context.mounted) {
      _showSnack(context, 'Transaksi dibatalkan dan stok dikembalikan.');
    }
  }
}

void showSaleDetail(
  BuildContext context,
  Sale sale, {
  Future<void> Function()? onCancel,
}) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Detail transaksi')),
          if (sale.cancelled) const Chip(label: Text('DIBATALKAN')),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              sale.code ?? sale.id,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              _dateTimeLabel(sale.createdAt),
              style: const TextStyle(color: Colors.black54),
            ),
            Text(
              '${sale.table} • ${sale.paymentMethod}',
              style: const TextStyle(color: Colors.black54),
            ),
            const Divider(height: 22),
            ...sale.lines.map((line) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SummaryRow(
                      label: '${line.name} × ${line.quantity}',
                      value: _money(line.price * line.quantity),
                    ),
                    if (line.note.isNotEmpty)
                      Text(
                        'Catatan: ${line.note}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                  ],
                ),
              );
            }),
            const Divider(height: 20),
            _SummaryRow(label: 'Subtotal', value: _money(sale.subtotal)),
            _SummaryRow(label: 'Diskon', value: '- ${_money(sale.discount)}'),
            _SummaryRow(label: 'Total', value: _money(sale.total), bold: true),
            _SummaryRow(label: 'Dibayar', value: _money(sale.paid)),
            _SummaryRow(label: 'Kembalian', value: _money(sale.change)),
          ],
        ),
      ),
      actions: [
        if (onCancel != null)
          TextButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              await onCancel();
            },
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Batalkan transaksi'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}

class StockPage extends StatefulWidget {
  const StockPage({super.key, required this.store});
  final PosStore store;

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  String _filter = 'Semua';

  @override
  Widget build(BuildContext context) {
    final products = widget.store.stockProducts.where((product) {
      if (_filter == 'Menipis') {
        return product.stock > 0 && product.stock <= product.lowStockThreshold;
      }
      if (_filter == 'Habis') return product.stock == 0;
      return true;
    }).toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _PageHeading(
          title: 'Manajemen stok',
          subtitle:
              '${widget.store.lowStockProducts.length} produk menipis atau habis',
          trailing: FilledButton.tonalIcon(
            onPressed: widget.store.isLoading
                ? null
                : () => _showMovementForm(context),
            icon: widget.store.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add),
            label: Text(
              widget.store.isLoading ? 'Menyimpan...' : 'Catat pergerakan',
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: ['Semua', 'Menipis', 'Habis'].map((filter) {
            return ChoiceChip(
              label: Text(filter),
              selected: _filter == filter,
              onSelected: (_) => setState(() => _filter = filter),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        if (products.isEmpty)
          const _EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Tidak ada produk',
            message: 'Tambahkan menu terlebih dahulu dari halaman Menu.',
          )
        else
          ...products.map((product) {
            final level = _stockLevel(product);
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: level.$2.withValues(alpha: 0.13),
                  child: Icon(Icons.inventory_2_outlined, color: level.$2),
                ),
                title: Text(
                  product.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${product.category} • batas menipis ${product.lowStockThreshold}',
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${product.stock} ${product.unit}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: level.$2,
                      ),
                    ),
                    Text(
                      level.$1,
                      style: TextStyle(fontSize: 11, color: level.$2),
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 20),
        Text(
          'Riwayat pergerakan stok',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (widget.store.movements.isEmpty)
          const _EmptyState(
            icon: Icons.history,
            title: 'Belum ada pergerakan stok',
            message: 'Penyesuaian stok akan dicatat di sini.',
          )
        else
          ...widget.store.movements.take(30).map((movement) {
            final incoming =
                movement.type == 'Masuk' || movement.type == 'Pembatalan';
            return Card(
              child: ListTile(
                leading: Icon(
                  incoming ? Icons.south_west : Icons.north_east,
                  color: incoming ? Colors.green : Colors.orange,
                ),
                title: Text(movement.productName),
                subtitle: Text(
                  '${movement.type} • ${movement.reason} • ${_dateTimeLabel(movement.createdAt)}',
                ),
                trailing: Text(
                  '${incoming ? '+' : '-'}${movement.quantity}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _showMovementForm(BuildContext context) async {
    final store = widget.store;
    if (store.products.isEmpty) {
      _showSnack(
        context,
        'Tambahkan produk sebelum mencatat stok.',
        isError: true,
      );
      return;
    }
    var productId = store.products.first.id;
    var type = 'Masuk';
    var saving = false;
    final quantity = TextEditingController();
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Catat pergerakan stok'),
          content: SizedBox(
            width: 400,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: productId,
                    decoration: const InputDecoration(labelText: 'Produk'),
                    items: store.products
                        .map(
                          (product) => DropdownMenuItem(
                            value: product.id,
                            child: Text(product.name),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => productId = value!),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(
                      labelText: 'Jenis pergerakan',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Masuk',
                        child: Text('Stok masuk'),
                      ),
                      DropdownMenuItem(
                        value: 'Rusak/basi',
                        child: Text('Rusak / basi'),
                      ),
                    ],
                    onChanged: (value) => setDialogState(() => type = value!),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: quantity,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Jumlah'),
                    validator: (value) => (int.tryParse(value ?? '') ?? 0) <= 0
                        ? 'Jumlah harus lebih dari 0'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: reason,
                    decoration: InputDecoration(
                      labelText: type == 'Masuk'
                          ? 'Catatan (opsional)'
                          : 'Alasan barang rusak/basi',
                    ),
                    maxLength: 80,
                    validator: (value) =>
                        type != 'Masuk' &&
                            (value == null || value.trim().isEmpty)
                        ? 'Alasan wajib diisi untuk stok rusak/basi'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => saving = true);
                      try {
                        await store.adjustStock(
                          productId,
                          int.parse(quantity.text),
                          type,
                          reason.text.trim(),
                        );
                        if (context.mounted) {
                          Navigator.pop(context, true);
                        }
                      } catch (error) {
                        if (context.mounted) {
                          setDialogState(() => saving = false);
                          _showSnack(context, error.toString(), isError: true);
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      if (context.mounted) {
        _showSnack(context, 'Pergerakan stok berhasil disimpan.');
      }
    }
    quantity.dispose();
    reason.dispose();
  }
}

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key, required this.store});
  final PosStore store;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final products = widget.store.products
        .where(
          (product) =>
              product.name.toLowerCase().contains(_search.toLowerCase()),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _PageHeading(
          title: 'Menu & produk',
          subtitle:
              '${widget.store.products.length} produk • ${widget.store.categories.length} kategori',
          trailing: Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: widget.store.isLoading
                    ? null
                    : () => _manageCategories(context),
                icon: widget.store.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.category_outlined),
                label: Text(
                  widget.store.isLoading ? 'Menyimpan...' : 'Kategori',
                ),
              ),
              FilledButton.icon(
                onPressed: widget.store.isLoading
                    ? null
                    : () => _editProduct(context),
                icon: widget.store.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: Text(
                  widget.store.isLoading ? 'Menyimpan...' : 'Tambah menu',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (value) => setState(() => _search = value),
          decoration: const InputDecoration(
            hintText: 'Cari produk...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        if (products.isEmpty)
          const _EmptyState(
            icon: Icons.restaurant_menu,
            title: 'Menu belum tersedia',
            message: 'Buat menu pertama untuk mulai menerima pesanan.',
          )
        else
          ...products.map(
            (product) => Card(
              child: ListTile(
                leading: _ProductAvatar(product: product, size: 50),
                title: Text(
                  product.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${product.category} • Stok ${product.stock} ${product.unit}'
                  '${product.isActive ? '' : ' • Nonaktif'}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _money(product.price),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          _editProduct(context, product: product);
                        }
                        if (value == 'delete') _deleteProduct(context, product);
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('Ubah')),
                        PopupMenuItem(value: 'delete', child: Text('Hapus')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _manageCategories(BuildContext context) async {
    final controller = TextEditingController();
    var categoryBusy = false;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Kelola kategori'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        decoration: const InputDecoration(
                          hintText: 'Nama kategori',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tambah kategori',
                      onPressed: categoryBusy
                          ? null
                          : () async {
                              setDialogState(() => categoryBusy = true);
                              try {
                                await widget.store.addCategory(controller.text);
                                controller.clear();
                              } catch (error) {
                                if (context.mounted) {
                                  _showSnack(
                                    context,
                                    error.toString(),
                                    isError: true,
                                  );
                                }
                              } finally {
                                if (context.mounted) {
                                  setDialogState(() => categoryBusy = false);
                                }
                              }
                            },
                      icon: categoryBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...widget.store.categories.map(
                  (category) => ListTile(
                    dense: true,
                    title: Text(category),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: 'Ubah kategori',
                          icon: categoryBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.edit_outlined),
                          onPressed: categoryBusy
                              ? null
                              : () async {
                                  final name = TextEditingController(
                                    text: category,
                                  );
                                  final value = await showDialog<String>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text('Ubah kategori'),
                                      content: TextField(
                                        controller: name,
                                        autofocus: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Nama kategori',
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: const Text('Batal'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(context, name.text),
                                          child: const Text('Simpan'),
                                        ),
                                      ],
                                    ),
                                  );
                                  name.dispose();
                                  if (value == null) return;
                                  setDialogState(() => categoryBusy = true);
                                  try {
                                    await widget.store.renameCategory(
                                      category,
                                      value,
                                    );
                                  } catch (error) {
                                    if (context.mounted) {
                                      _showSnack(
                                        context,
                                        error.toString(),
                                        isError: true,
                                      );
                                    }
                                  } finally {
                                    if (context.mounted) {
                                      setDialogState(
                                        () => categoryBusy = false,
                                      );
                                    }
                                  }
                                },
                        ),
                        IconButton(
                          tooltip: 'Hapus kategori',
                          icon: categoryBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.delete_outline),
                          onPressed: categoryBusy
                              ? null
                              : () async {
                                  setDialogState(() => categoryBusy = true);
                                  try {
                                    await widget.store.deleteCategory(category);
                                  } catch (error) {
                                    if (context.mounted) {
                                      _showSnack(
                                        context,
                                        error.toString(),
                                        isError: true,
                                      );
                                    }
                                  } finally {
                                    if (context.mounted) {
                                      setDialogState(
                                        () => categoryBusy = false,
                                      );
                                    }
                                  }
                                },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Selesai'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _editProduct(BuildContext context, {Product? product}) async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: product?.name ?? '');
    final price = TextEditingController(text: product?.price.toString() ?? '');
    final stock = TextEditingController(text: product?.stock.toString() ?? '0');
    final threshold = TextEditingController(
      text: product?.lowStockThreshold.toString() ?? '5',
    );
    final unit = TextEditingController(text: product?.unit ?? 'pcs');
    var category =
        product?.category ??
        (widget.store.categories.isEmpty ? '' : widget.store.categories.first);
    String? imageData = product?.imageData;
    var saving = false;
    final picker = ImagePicker();
    Product productFromForm() => Product(
      id: product?.id ?? widget.store.newId('PRD'),
      name: name.text.trim(),
      category: category,
      price: int.parse(price.text),
      stock: product?.stock ?? int.parse(stock.text),
      lowStockThreshold: int.parse(threshold.text),
      unit: unit.text.trim(),
      imageData: imageData,
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(product == null ? 'Tambah menu' : 'Ubah menu'),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.store.categories.isEmpty)
                      const Text('Buat kategori terlebih dahulu.')
                    else
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: const InputDecoration(
                          labelText: 'Kategori',
                        ),
                        items: widget.store.categories
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setDialogState(() => category = value ?? ''),
                      ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Nama menu'),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Nama wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Harga',
                        prefixText: 'Rp ',
                      ),
                      validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0
                          ? 'Harga harus lebih dari 0'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: stock,
                            keyboardType: TextInputType.number,
                            readOnly: product != null,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: 'Stok awal',
                              helperText: product == null
                                  ? null
                                  : 'Ubah stok di halaman Stok',
                            ),
                            validator: (v) => int.tryParse(v ?? '') == null
                                ? 'Stok wajib diisi'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: threshold,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Batas menipis',
                            ),
                            validator: (v) => int.tryParse(v ?? '') == null
                                ? 'Batas wajib diisi'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: unit,
                      decoration: const InputDecoration(labelText: 'Satuan'),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Satuan wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (imageData != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: imageData!.startsWith('http')
                                ? Image.network(
                                    imageData!,
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                    loadingBuilder:
                                        (
                                          context,
                                          child,
                                          progress,
                                        ) => progress == null
                                        ? child
                                        : const SizedBox(
                                            width: 60,
                                            height: 60,
                                            child: Center(
                                              child:
                                                  CircularProgressIndicator(),
                                            ),
                                          ),
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.local_cafe_outlined,
                                      size: 45,
                                    ),
                                  )
                                : Image.memory(
                                    base64Decode(imageData!),
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.local_cafe_outlined,
                                      size: 45,
                                    ),
                                  ),
                          )
                        else
                          const Icon(Icons.image_outlined, size: 45),
                        const SizedBox(width: 10),
                        TextButton.icon(
                          onPressed: () async {
                            final source =
                                await showModalBottomSheet<ImageSource>(
                                  context: context,
                                  builder: (context) => SafeArea(
                                    child: Wrap(
                                      children: [
                                        ListTile(
                                          leading: const Icon(
                                            Icons.photo_camera_outlined,
                                          ),
                                          title: const Text('Ambil foto'),
                                          onTap: () => Navigator.pop(
                                            context,
                                            ImageSource.camera,
                                          ),
                                        ),
                                        ListTile(
                                          leading: const Icon(
                                            Icons.photo_library_outlined,
                                          ),
                                          title: const Text(
                                            'Pilih dari galeri',
                                          ),
                                          onTap: () => Navigator.pop(
                                            context,
                                            ImageSource.gallery,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                            if (source == null) return;
                            try {
                              final image = await picker.pickImage(
                                source: source,
                                imageQuality: 70,
                                maxWidth: 1200,
                                maxHeight: 1200,
                              );
                              if (image != null) {
                                final originalBytes = await image.readAsBytes();
                                final decoded = img.decodeImage(originalBytes);
                                if (decoded == null) {
                                  throw const FormatException(
                                    'Format foto tidak didukung.',
                                  );
                                }
                                final longestSide =
                                    decoded.width > decoded.height
                                    ? decoded.width
                                    : decoded.height;
                                final scale = longestSide > 1200
                                    ? 1200 / longestSide
                                    : 1.0;
                                final targetWidth = (decoded.width * scale)
                                    .round();
                                final targetHeight = (decoded.height * scale)
                                    .round();
                                final compressed = img.encodeJpg(
                                  img.copyResize(
                                    decoded,
                                    width: targetWidth,
                                    height: targetHeight,
                                  ),
                                  quality: 75,
                                );
                                if (compressed.length > 2 * 1024 * 1024) {
                                  throw const FormatException(
                                    'Ukuran foto setelah kompresi melebihi 2 MB.',
                                  );
                                }
                                imageData = base64Encode(compressed);
                                setDialogState(() {});
                              }
                            } catch (error) {
                              if (context.mounted) {
                                _showSnack(
                                  context,
                                  'Foto gagal dipilih: $error',
                                  isError: true,
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: const Text('Kamera / galeri'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving || widget.store.categories.isEmpty
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => saving = true);
                      try {
                        await widget.store.saveProduct(productFromForm());
                        if (context.mounted) {
                          Navigator.pop(context, true);
                        }
                      } catch (error) {
                        if (context.mounted) {
                          setDialogState(() => saving = false);
                          _showSnack(context, error.toString(), isError: true);
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      if (context.mounted) {
        _showSnack(
          context,
          product == null
              ? 'Menu berhasil ditambahkan.'
              : 'Menu berhasil diperbarui.',
        );
      }
    }
    name.dispose();
    price.dispose();
    stock.dispose();
    threshold.dispose();
    unit.dispose();
  }

  Future<void> _deleteProduct(BuildContext context, Product product) async {
    var deleting = false;
    String? errorMessage;
    final message = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Hapus menu?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Menu "${product.name}" akan dihapus dari daftar.'),
              if (errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(errorMessage!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: deleting ? null : () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton.tonal(
              onPressed: deleting
                  ? null
                  : () async {
                      setDialogState(() => deleting = true);
                      try {
                        final result = await widget.store.deleteProduct(
                          product.id,
                        );
                        if (context.mounted) {
                          Navigator.pop(context, result);
                        }
                      } catch (error) {
                        if (context.mounted) {
                          setDialogState(() {
                            deleting = false;
                            errorMessage = error.toString();
                          });
                        }
                      }
                    },
              child: deleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Hapus'),
            ),
          ],
        ),
      ),
    );
    if (message != null && context.mounted) {
      _showSnack(context, message);
    }
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});
  final Product product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _ProductAvatar(product: product, size: 90, expanded: true),
                if (product.stock == 0)
                  Container(
                    color: Colors.black54,
                    alignment: Alignment.center,
                    child: const Text(
                      'HABIS',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 8, 11, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _money(product.price),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'Stok ${product.stock}',
                      style: TextStyle(
                        fontSize: 11,
                        color: product.stock <= product.lowStockThreshold
                            ? Colors.orange.shade800
                            : Colors.black54,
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
}

class _ProductAvatar extends StatelessWidget {
  const _ProductAvatar({
    required this.product,
    required this.size,
    this.expanded = false,
  });
  final Product product;
  final double size;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final data = product.imageData;
    if (data != null && data.isNotEmpty) {
      if (data.startsWith('http')) {
        return Image.network(
          data,
          width: expanded ? null : size,
          height: expanded ? null : size,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : _placeholder(context),
          errorBuilder: (_, _, _) => _placeholder(context),
        );
      }
      try {
        return Image.memory(
          base64Decode(data),
          width: expanded ? null : size,
          height: expanded ? null : size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _placeholder(context),
        );
      } on FormatException {
        return _placeholder(context);
      }
    }
    return _placeholder(context);
  }

  Widget _placeholder(BuildContext context) => Container(
    width: expanded ? null : size,
    height: expanded ? null : size,
    color: Theme.of(context).colorScheme.primaryContainer
        .withValues(alpha: 0.65),
    alignment: Alignment.center,
    child: Icon(
      Icons.local_cafe_outlined,
      size: size * 0.42,
      color: Theme.of(context).colorScheme.primary,
    ),
  );
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({
    required this.title,
    required this.subtitle,
    this.trailing,
  });
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final heading = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: Colors.grey.shade700)),
        ],
      );
      if (trailing == null) return heading;
      if (constraints.maxWidth < 600) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: trailing!),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: heading),
          trailing!,
        ],
      );
    },
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.width,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: const Color(0xFF386641)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _SaleTile extends StatelessWidget {
  const _SaleTile({required this.sale, required this.onTap});
  final Sale sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: sale.cancelled
            ? Colors.red.shade50
            : const Color(0xFFEAF2E6),
        child: Icon(
          sale.cancelled ? Icons.cancel_outlined : Icons.receipt_long_outlined,
          color: sale.cancelled ? Colors.red : const Color(0xFF386641),
        ),
      ),
      title: Text(
        sale.code ?? sale.id,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${_dateTimeLabel(sale.createdAt)} • ${sale.table} • ${sale.paymentMethod}${sale.cancelled ? ' • DIBATALKAN' : ''}',
      ),
      trailing: Text(
        _money(sale.total),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: sale.cancelled ? Colors.grey : null,
        ),
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
    child: Column(
      children: [
        Icon(icon, size: 42, color: Colors.grey.shade500),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600),
        ),
      ],
    ),
  );
}

String _money(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return '${amount < 0 ? '- ' : ''}Rp $buffer';
}

String _shortMoney(int value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(0)} jt';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(0)} rb';
  return '$value';
}

String _weekday(int weekday) =>
    const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'][weekday - 1];

String _dateOnly(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _dateLabel(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${_weekday(date.weekday)}, ${date.day} ${months[date.month - 1]} ${date.year}';
}

String _dateTimeLabel(DateTime date) =>
    '${_dateOnly(date)} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

(String, Color) _stockLevel(Product product) {
  if (product.stock == 0) return ('Habis', Colors.red);
  if (product.stock <= product.lowStockThreshold) {
    return ('Menipis', Colors.orange.shade800);
  }
  return ('Aman', Colors.green.shade700);
}

void _showSnack(BuildContext context, String message, {bool isError = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red.shade700 : null,
    ),
  );
}
