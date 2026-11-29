import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'lunzera_design_theme.dart';

const apiBaseUrl = String.fromEnvironment('LUNZERA_API_URL', defaultValue: 'https://lunzera-api.onrender.com/api');
const _tokenKey = 'lunzera_admin_access_token';
const _brand = Color(0xFFC21868);

void main() => runApp(const LunzeraAdminApp());

class LunzeraAdminApp extends StatefulWidget {
  const LunzeraAdminApp({super.key});
  @override State<LunzeraAdminApp> createState() => _LunzeraAdminAppState();
}
class _LunzeraAdminAppState extends State<LunzeraAdminApp> with WidgetsBindingObserver {
  LunzeraDesignTheme design = LunzeraDesignTheme.gold;
  Timer? _designRefreshTimer;
  bool _designRequestInFlight = false;

  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDesign();
    // Pick up an administrator's published changes while the app is open.
    _designRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) => _loadDesign());
  }

  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadDesign();
  }

  Future<void> _loadDesign() async {
    if (_designRequestInFlight) return;
    _designRequestInFlight = true;
    try {
      final loaded = await LunzeraDesignTheme.load(apiBaseUrl: apiBaseUrl, scope: 'admin');
      if (!mounted) return;
      if (loaded.template != design.template || loaded.primary != design.primary || loaded.secondary != design.secondary || loaded.background != design.background || loaded.text != design.text) {
        setState(() => design = loaded);
      }
    } finally {
      _designRequestInFlight = false;
    }
  }

  @override void dispose() {
    _designRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'LUNZERA ADMIN', debugShowCheckedModeBanner: false,
    theme: design.toThemeData(), home: const SessionGate(),
  );
}

class AdminApi {
  AdminApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  Uri _uri(String path) => Uri.parse('$apiBaseUrl$path');
  Map<String, String> _headers([String? token]) => {'Accept': 'application/json', 'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
  Map<String, dynamic> _decode(http.Response response) {
    dynamic decoded;
    try { decoded = jsonDecode(response.body); } on FormatException { throw AdminApiException('ط§ط³طھط¬ط§ط¨ط© ط§ظ„ط®ط§ط¯ظ… ط؛ظٹط± ظ…ظپظ‡ظˆظ…ط©.', response.statusCode); }
    if (decoded is! Map<String, dynamic>) throw AdminApiException('طµظٹط؛ط© ط§ط³طھط¬ط§ط¨ط© ط§ظ„ط®ط§ط¯ظ… ط؛ظٹط± طµط­ظٹط­ط©.', response.statusCode);
    if (response.statusCode < 200 || response.statusCode >= 300 || decoded['success'] == false) {
      final message = decoded['message'];
      throw AdminApiException(message is String ? message : 'طھط¹ط°ط± طھظ†ظپظٹط° ط§ظ„ط·ظ„ط¨.', response.statusCode);
    }
    return decoded;
  }
  Future<Map<String, dynamic>> login(String identifier, String password) async => _decode(await _client.post(_uri('/auth/login'), headers: _headers(), body: jsonEncode({'identifier': identifier, 'password': password})).timeout(const Duration(seconds: 15)));
  Future<Map<String, dynamic>> get(String path, String token) async => _decode(await _client.get(_uri(path), headers: _headers(token)).timeout(const Duration(seconds: 15)));
  Future<Map<String, dynamic>> patch(String path, String token, Map<String, dynamic> body) async => _decode(await _client.patch(_uri(path), headers: _headers(token), body: jsonEncode(body)).timeout(const Duration(seconds: 15)));
  Future<Map<String, dynamic>> post(String path, String token, Map<String, dynamic> body) async => _decode(await _client.post(_uri(path), headers: _headers(token), body: jsonEncode(body)).timeout(const Duration(seconds: 15)));
  Future<Map<String, dynamic>> put(String path, String token, Map<String, dynamic> body) async => _decode(await _client.put(_uri(path), headers: _headers(token), body: jsonEncode(body)).timeout(const Duration(seconds: 15)));
  Future<Map<String, dynamic>> delete(String path, String token) async => _decode(await _client.delete(_uri(path), headers: _headers(token)).timeout(const Duration(seconds: 15)));
  Future<void> putBytes(String url, String contentType, List<int> bytes) async {
    final response = await _client.put(Uri.parse(url), headers: {'Content-Type': contentType}, body: bytes).timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) throw AdminApiException('ظپط´ظ„ ط±ظپط¹ ط§ظ„طµظˆط±ط© ط¥ظ„ظ‰ ط§ظ„طھط®ط²ظٹظ† ط§ظ„ط³ط­ط§ط¨ظٹ (${response.statusCode}).', response.statusCode);
  }
  void close() => _client.close();
}

class AdminApiException implements Exception {
  const AdminApiException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}
class _SessionGateState extends State<SessionGate> {
  static const _storage = FlutterSecureStorage();
  final _api = AdminApi();
  String? _token, _name, _userType;
  bool _loading = true;
  @override
  void initState() { super.initState(); _restoreSession(); }
  Future<void> _restoreSession() async {
    String? token;
    try {
      token = await _storage.read(key: _tokenKey);
      if (token != null && token.isNotEmpty) {
        final payload = await _api.get('/auth/me', token);
        final user = payload['user'];
        if (user is Map && ['admin', 'staff'].contains(user['userType'])) {
          _token = token; _name = user['fullName'] is String ? user['fullName'] as String : null; _userType = user['userType'] is String ? user['userType'] as String : null;
        } else { await _storage.delete(key: _tokenKey); }
      }
    } on AdminApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _storage.delete(key: _tokenKey);
      } else {
        _token = token; // Preserve a possibly valid session during temporary API outages.
      }
    } catch (_) {
      _token = token;
    }
    if (mounted) setState(() => _loading = false);
  }
  Future<void> _onLogin(String token, String? name, String? userType) async {
    await _storage.write(key: _tokenKey, value: token);
    if (!mounted) return;
    setState(() { _token = token; _name = name; _userType = userType; });
  }
  Future<void> _logout() async {
    await _storage.delete(key: _tokenKey);
    if (!mounted) return;
    setState(() { _token = null; _name = null; _userType = null; });
  }
  @override
  Widget build(BuildContext context) {
    if (_loading) return const Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: Center(child: CircularProgressIndicator())));
    if (_token == null) return LoginPage(onLogin: _onLogin, api: _api);
    return AdminShell(token: _token!, userName: _name, userType: _userType, onLogout: _logout, api: _api);
  }
  @override
  void dispose() { _api.close(); super.dispose(); }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onLogin, required this.api});
  final Future<void> Function(String token, String? name, String? userType) onLogin;
  final AdminApi api;
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController(), _password = TextEditingController();
  bool _busy = false, _hidePassword = true;
  String? _error;
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final result = await widget.api.login(_identifier.text.trim(), _password.text);
      final user = result['user'], token = result['token'];
      if (user is! Map || token is! String || token.isEmpty) throw const AdminApiException('ط¨ظٹط§ظ†ط§طھ ط§ظ„ط¯ط®ظˆظ„ ط§ظ„ظ…ط³طھظ„ظ…ط© ط؛ظٹط± ظ…ظƒطھظ…ظ„ط©.');
      if (user['userType'] != 'admin' && user['userType'] != 'staff') throw const AdminApiException('ظ‡ط°ط§ ط§ظ„ط­ط³ط§ط¨ ظ„ط§ ظٹظ…ظ„ظƒ طµظ„ط§ط­ظٹط© ط¯ط®ظˆظ„ ط§ظ„ط¥ط¯ط§ط±ط©.', 403);
      await widget.onLogin(token, user['fullName'] is String ? user['fullName'] as String : null, user['userType'] is String ? user['userType'] as String : null);
    } on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط§ظ„ط§طھطµط§ظ„. طھط­ظ‚ظ‚ ظ…ظ† ط§ظ„ط´ط¨ظƒط© ظˆط­ط§ظˆظ„ ظ…ط¬ط¯ط¯ط§ظ‹.'); }
    catch (error) { if (mounted) setState(() => _error = error is AdminApiException ? error.message : 'طھط¹ط°ط± طھط³ط¬ظٹظ„ ط§ظ„ط¯ط®ظˆظ„. طھط­ظ‚ظ‚ ظ…ظ† ط§طھطµط§ظ„ ط§ظ„ط®ط§ط¯ظ….'); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  void dispose() { _identifier.dispose(); _password.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Card(child: Padding(padding: const EdgeInsets.all(24), child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Icon(Icons.shopping_bag_rounded, color: _brand, size: 58), const SizedBox(height: 12),
    const Text('LUNZERA ADMIN', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const SizedBox(height: 6), const Text('ط³ط¬ظ‘ظ„ ط§ظ„ط¯ط®ظˆظ„ ط¨ط­ط³ط§ط¨ ط§ظ„ط¥ط¯ط§ط±ط© ط£ظˆ ط§ظ„ظ…ظˆط¸ظپ', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)), const SizedBox(height: 26),
    TextFormField(controller: _identifier, keyboardType: TextInputType.emailAddress, textInputAction: TextInputAction.next, decoration: const InputDecoration(labelText: 'ط§ظ„ط¨ط±ظٹط¯ ط§ظ„ط¥ظ„ظƒطھط±ظˆظ†ظٹ ط£ظˆ ط§ظ„ظ‡ط§طھظپ', prefixIcon: Icon(Icons.person_outline), border: OutlineInputBorder()), validator: (v) => v == null || v.trim().length < 3 ? 'ط£ط¯ط®ظ„ ط¨ظٹط§ظ†ط§طھ ط§ظ„ط¯ط®ظˆظ„.' : null),
    const SizedBox(height: 14), TextFormField(controller: _password, obscureText: _hidePassword, onFieldSubmitted: (_) => _submit(), decoration: InputDecoration(labelText: 'ظƒظ„ظ…ط© ط§ظ„ظ…ط±ظˆط±', prefixIcon: const Icon(Icons.lock_outline), border: const OutlineInputBorder(), suffixIcon: IconButton(onPressed: () => setState(() => _hidePassword = !_hidePassword), icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off))), validator: (v) => v == null || v.isEmpty ? 'ط£ط¯ط®ظ„ ظƒظ„ظ…ط© ط§ظ„ظ…ط±ظˆط±.' : null),
    if (_error != null) ...[const SizedBox(height: 14), Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center)],
    const SizedBox(height: 20), FilledButton(onPressed: _busy ? null : _submit, style: FilledButton.styleFrom(backgroundColor: _brand, padding: const EdgeInsets.symmetric(vertical: 15)), child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('طھط³ط¬ظٹظ„ ط§ظ„ط¯ط®ظˆظ„')),
    const SizedBox(height: 12), const Text('ط§ظ„ط¯ط®ظˆظ„ ظ…طھط§ط­ ظ„ط­ط³ط§ط¨ط§طھ admin ظˆ staff ظپظ‚ط·.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.black45)),
  ])))))))));
}

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.token, required this.userName, required this.userType, required this.onLogout, required this.api});
  final String token; final String? userName; final String? userType; final Future<void> Function() onLogout; final AdminApi api;
  @override
  State<AdminShell> createState() => _AdminShellState();
}
class _AdminShellState extends State<AdminShell> {
  int _index = 0; bool _sessionExpired = false;
  void _handleUnauthorized() {
    if (_sessionExpired || !mounted) return;
    _sessionExpired = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async { if (mounted) await widget.onLogout(); });
  }
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: Text(['ظ„ظˆط­ط© ط§ظ„طھط­ظƒظ…', 'ط§ظ„ط·ظ„ط¨ط§طھ', 'ط§ظ„ظ…ط®ط²ظˆظ†', 'ط§ظ„ظ…ظ†طھط¬ط§طھ', 'ط§ظ„طھطµظ†ظٹظپط§طھ', 'ط§ظ„ط¹ظ…ظ„ط§ط،', 'ط§ظ„ظ…ظˆط¸ظپظˆظ†'][_index]), actions: [IconButton(tooltip: 'طھط³ط¬ظٹظ„ ط§ظ„ط®ط±ظˆط¬', onPressed: widget.onLogout, icon: const Icon(Icons.logout))]),
    body: _index == 0 ? DashboardPage(api: widget.api, token: widget.token, userName: widget.userName, onUnauthorized: _handleUnauthorized) : _index == 1 ? OrdersPage(api: widget.api, token: widget.token, onUnauthorized: _handleUnauthorized) : _index == 2 ? InventoryPage(api: widget.api, token: widget.token, onUnauthorized: _handleUnauthorized) : _index == 3 ? ProductsPage(api: widget.api, token: widget.token, onUnauthorized: _handleUnauthorized) : _index == 4 ? CategoriesPage(api: widget.api, token: widget.token, onUnauthorized: _handleUnauthorized) : _index == 5 ? CustomersPage(api: widget.api, token: widget.token, onUnauthorized: _handleUnauthorized) : StaffPage(api: widget.api, token: widget.token, userType: widget.userType, onUnauthorized: _handleUnauthorized),
    bottomNavigationBar: NavigationBar(selectedIndex: _index, onDestinationSelected: (value) => setState(() => _index = value), destinations: const [NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'ط§ظ„ط±ط¦ظٹط³ظٹط©'), NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'ط§ظ„ط·ظ„ط¨ط§طھ'), NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'ط§ظ„ظ…ط®ط²ظˆظ†'), NavigationDestination(icon: Icon(Icons.shopping_bag_outlined), selectedIcon: Icon(Icons.shopping_bag), label: 'ط§ظ„ظ…ظ†طھط¬ط§طھ'), NavigationDestination(icon: Icon(Icons.category_outlined), selectedIcon: Icon(Icons.category), label: 'ط§ظ„طھطµظ†ظٹظپط§طھ'), NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'ط§ظ„ط¹ظ…ظ„ط§ط،'), NavigationDestination(icon: Icon(Icons.badge_outlined), selectedIcon: Icon(Icons.badge), label: 'ط§ظ„ظ…ظˆط¸ظپظˆظ†')]),
  ));
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.api, required this.token, required this.userName, required this.onUnauthorized});
  final AdminApi api; final String token; final String? userName; final VoidCallback onUnauthorized;
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}
class _DashboardPageState extends State<DashboardPage> {
  Map<String, dynamic>? _data; bool _loading = true; String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final payload = await widget.api.get('/admin/dashboard', widget.token), dashboard = payload['dashboard'];
      if (dashboard is! Map<String, dynamic>) throw const AdminApiException('ط¨ظٹط§ظ†ط§طھ ظ„ظˆط­ط© ط§ظ„طھط­ظƒظ… ط؛ظٹط± ظ…ظƒطھظ…ظ„ط©.');
      if (mounted) setState(() => _data = dashboard);
    } on AdminApiException catch (error) { if (error.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = error.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ظ„ظˆط­ط© ط§ظ„طھط­ظƒظ….'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ط¨ظٹط§ظ†ط§طھ ظ„ظˆط­ط© ط§ظ„طھط­ظƒظ….'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  int _number(dynamic value) => value is num ? value.toInt() : int.tryParse('$value') ?? 0;
  double _money(dynamic value) => value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
  Widget _metric(String title, String value, IconData icon, Color color) => Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [CircleAvatar(backgroundColor: color.withOpacity(.10), foregroundColor: color, child: Icon(icon)), const SizedBox(height: 13), Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)), const SizedBox(height: 3), Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54))])));
  @override
  Widget build(BuildContext context) {
    final orders = _data?['orders'] is Map ? _data!['orders'] as Map : <String, dynamic>{};
    final sales = _data?['sales'] is Map ? _data!['sales'] as Map : <String, dynamic>{};
    final recent = _data?['recentOrders'] is List ? _data!['recentOrders'] as List : <dynamic>[];
    return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [
      Text('ظ…ط±ط­ط¨ط§ظ‹${widget.userName == null ? '' : 'طŒ ${widget.userName}'}', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)), const SizedBox(height: 4), const Text('ظ…ظ„ط®طµ ظ†ط´ط§ط· ظ…طھط¬ط±ظƒ ط§ظ„ظٹظˆظ…', style: TextStyle(color: Colors.black54)),
      if (_error != null) ...[const SizedBox(height: 14), Card(color: const Color(0xFFFFF0F0), child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [Text(_error!, style: const TextStyle(color: Colors.red)), TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©'))])))],
      if (_loading && _data == null) const Padding(padding: EdgeInsets.all(42), child: Center(child: CircularProgressIndicator())),
      if (_data != null) ...[
        const SizedBox(height: 18), GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.45, children: [
          _metric('ط¥ط¬ظ…ط§ظ„ظٹ ط§ظ„ط·ظ„ط¨ط§طھ', '${_number(orders['total'])}', Icons.receipt_long, _brand), _metric('ط·ظ„ط¨ط§طھ ط§ظ„ظٹظˆظ…', '${_number(sales['todayOrders'])}', Icons.today, Colors.deepPurple), _metric('ظ‚ظٹط¯ ط§ظ„ظ…ط¹ط§ظ„ط¬ط©', '${_number(orders['processing'])}', Icons.local_shipping_outlined, Colors.orange.shade800), _metric('ط¹ظ…ظ„ط§ط، ظ†ط´ط·ظˆظ†', '${_number(_data!['customers'])}', Icons.people_outline, Colors.teal), _metric('ظ…ظ†طھط¬ط§طھ ظ†ط´ط·ط©', '${_number(_data!['activeProducts'])}', Icons.checkroom_outlined, Colors.indigo), _metric('ظ…طھط؛ظٹط±ط§طھ ظ…ظ†ط®ظپط¶ط© ط§ظ„ظ…ط®ط²ظˆظ†', '${_number(_data!['lowStockVariants'])}', Icons.warning_amber, Colors.red),
        ]),
        const SizedBox(height: 14), Card(child: Padding(padding: const EdgeInsets.all(17), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('ط§ظ„ظ…ط¨ظٹط¹ط§طھ', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text('${_money(sales['deliveredRevenueLyd']).toStringAsFixed(2)} ط¯.ظ„', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold, color: _brand)), const Text('ط¥ظٹط±ط§ط¯ط§طھ ط§ظ„ط·ظ„ط¨ط§طھ ط§ظ„ظ…ط³ظ„ظ‘ظ…ط©', style: TextStyle(color: Colors.black54, fontSize: 12)), const Divider(height: 24), Text('ظ‚ظٹظ…ط© ط·ظ„ط¨ط§طھ ط§ظ„ط´ظ‡ط±: ${_money(sales['monthOrderValueLyd']).toStringAsFixed(2)} ط¯.ظ„')]))),
        const SizedBox(height: 18), const Text('ط£ط­ط¯ط« ط§ظ„ط·ظ„ط¨ط§طھ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)), const SizedBox(height: 8),
        if (recent.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('ظ„ط§ طھظˆط¬ط¯ ط·ظ„ط¨ط§طھ ط­طھظ‰ ط§ظ„ط¢ظ†.'))),
        ...recent.take(8).whereType<Map>().map((order) => Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xFFFCE7F0), foregroundColor: _brand, child: Icon(Icons.receipt_long)), title: Text('ط·ظ„ط¨ #${order['orderNumber'] ?? 'â€”'}', style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${order['customerName'] ?? 'ط¹ظ…ظٹظ„'} آ· ${_statusLabel('${order['status'] ?? ''}')}'), trailing: Text('${_money(order['totalLyd']).toStringAsFixed(0)} ط¯.ظ„', style: const TextStyle(fontWeight: FontWeight.bold))))),
      ],
      const SizedBox(height: 20),
    ]));
  }
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key, required this.api, required this.token, required this.onUnauthorized});
  final AdminApi api; final String token; final VoidCallback onUnauthorized;
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}
class _OrdersPageState extends State<OrdersPage> {
  final _search = TextEditingController();
  List<dynamic> _orders = []; bool _loading = true; String? _error; String _status = '';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final params = <String, String>{'page': '1', 'limit': '50'};
      if (_status.isNotEmpty) params['status'] = _status;
      if (_search.text.trim().isNotEmpty) params['q'] = _search.text.trim();
      final path = Uri(path: '/admin/orders', queryParameters: params).toString();
      final payload = await widget.api.get(path, widget.token), rows = payload['orders'];
      if (rows is! List) throw const AdminApiException('ظ‚ط§ط¦ظ…ط© ط§ظ„ط·ظ„ط¨ط§طھ ط؛ظٹط± طµط§ظ„ط­ط©.');
      if (mounted) setState(() => _orders = rows);
    } on AdminApiException catch (error) { if (error.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = error.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„ط·ظ„ط¨ط§طھ.'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ط§ظ„ط·ظ„ط¨ط§طھ.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), child: Column(children: [
      TextField(controller: _search, textInputAction: TextInputAction.search, onSubmitted: (_) => _load(), decoration: InputDecoration(hintText: 'ط§ط¨ط­ط« ط¨ط±ظ‚ظ… ط§ظ„ط·ظ„ط¨ ط£ظˆ ط§ط³ظ… ط§ظ„ط¹ظ…ظٹظ„ ط£ظˆ ط§ظ„ظ‡ط§طھظپ', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(onPressed: () { _search.clear(); _load(); }, icon: const Icon(Icons.clear)), border: const OutlineInputBorder(), isDense: true)), const SizedBox(height: 10),
      DropdownButtonFormField<String>(value: _status, decoration: const InputDecoration(labelText: 'طھطµظپظٹط© ط­ط³ط¨ ط§ظ„ط­ط§ظ„ط©', border: OutlineInputBorder(), isDense: true), items: const [DropdownMenuItem(value: '', child: Text('ظƒظ„ ط§ظ„ط­ط§ظ„ط§طھ')), DropdownMenuItem(value: 'pending', child: Text('ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط£ظƒظٹط¯')), DropdownMenuItem(value: 'confirmed', child: Text('ظ…ط¤ظƒط¯')), DropdownMenuItem(value: 'preparing', child: Text('ظ‚ظٹط¯ ط§ظ„طھط¬ظ‡ظٹط²')), DropdownMenuItem(value: 'ready_for_delivery', child: Text('ط¬ط§ظ‡ط² ظ„ظ„طھظˆطµظٹظ„')), DropdownMenuItem(value: 'out_for_delivery', child: Text('ط®ط±ط¬ ظ„ظ„طھظˆطµظٹظ„')), DropdownMenuItem(value: 'delivered', child: Text('طھظ… ط§ظ„طھط³ظ„ظٹظ…')), DropdownMenuItem(value: 'cancelled', child: Text('ظ…ظ„ط؛ظٹ')), DropdownMenuItem(value: 'failed_delivery', child: Text('طھط¹ط°ط± ط§ظ„طھط³ظ„ظٹظ…'))], onChanged: (value) { setState(() => _status = value ?? ''); _load(); }),
    ])),
    Expanded(child: RefreshIndicator(onRefresh: _load, child: _loading && _orders.isEmpty ? const Center(child: CircularProgressIndicator()) : _error != null && _orders.isEmpty ? ListView(children: [const SizedBox(height: 80), Center(child: Text(_error!)), Center(child: TextButton(onPressed: _load, child: const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©')))]) : _orders.isEmpty ? ListView(children: const [SizedBox(height: 90), Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ط·ظ„ط¨ط§طھ ظ…ط·ط§ط¨ظ‚ط©.'))]) : ListView.builder(padding: const EdgeInsets.fromLTRB(12, 4, 12, 18), itemCount: _orders.length, itemBuilder: (context, index) {
      final order = _orders[index]; if (order is! Map) return const SizedBox.shrink();
      final rawTotal = order['totalLyd']; final total = rawTotal is num ? rawTotal.toDouble() : double.tryParse('$rawTotal') ?? 0;
      return Card(child: ListTile(onTap: () async { final id = order['id']; if (id is! String || id.isEmpty) return; await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailsPage(api: widget.api, token: widget.token, orderId: id, onUnauthorized: widget.onUnauthorized))); if (mounted) _load(); }, leading: const CircleAvatar(backgroundColor: Color(0xFFFCE7F0), foregroundColor: _brand, child: Icon(Icons.shopping_bag_outlined)), title: Text('ط·ظ„ط¨ #${order['orderNumber'] ?? 'â€”'}', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('${order['customerName'] ?? 'ط¹ظ…ظٹظ„'}\n${_statusLabel('${order['status'] ?? ''}')} آ· ${order['phone'] ?? ''}'), isThreeLine: true, trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text('${total.toStringAsFixed(2)} ط¯.ظ„', style: const TextStyle(fontWeight: FontWeight.bold, color: _brand)), const SizedBox(width: 6), const Icon(Icons.chevron_left)])));
    }))),
  ]);
}




class StaffPage extends StatefulWidget {
  const StaffPage({super.key, required this.api, required this.token, required this.userType, required this.onUnauthorized});
  final AdminApi api; final String token; final String? userType; final VoidCallback onUnauthorized;
  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  List<dynamic> _staff = []; bool _loading = true, _creating = false; String? _error;
  bool get _isOwner => widget.userType == 'admin';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final payload = await widget.api.get('/admin/staff', widget.token), rows = payload['staff'];
      if (rows is! List) throw const AdminApiException('ظ‚ط§ط¦ظ…ط© ط§ظ„ظ…ظˆط¸ظپظٹظ† ط؛ظٹط± طµط§ظ„ط­ط©.');
      if (mounted) setState(() => _staff = rows);
    } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = e.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„ظ…ظˆط¸ظپظٹظ†.'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ط§ظ„ظ…ظˆط¸ظپظٹظ†.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _create() async {
    final form = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => const _CreateStaffDialog());
    if (form == null || !mounted) return;
    setState(() => _creating = true);
    try {
      await widget.api.post('/admin/staff', widget.token, form);
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھظ… ط¥ظ†ط´ط§ط، ط­ط³ط§ط¨ ط§ظ„ظ…ظˆط¸ظپ ط¨ظ†ط¬ط§ط­.'))); await _load(); }
    } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
    on TimeoutException { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط¥ظ†ط´ط§ط، ط§ظ„ط­ط³ط§ط¨.'))); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھط¹ط°ط± ط¥ظ†ط´ط§ط، ط­ط³ط§ط¨ ط§ظ„ظ…ظˆط¸ظپ.'))); }
    finally { if (mounted) setState(() => _creating = false); }
  }
  String _role(dynamic value) => {'admin':'ظ…ط¯ظٹط± ط§ظ„ظ†ط¸ط§ظ…','staff':'ظ…ظˆط¸ظپ ط¥ط¯ط§ط±ط©','courier':'ظ…ظ†ط¯ظˆط¨ طھظˆطµظٹظ„'}['$value'] ?? 'ط؛ظٹط± ظ…ط¹ط±ظˆظپ';
  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Row(children: [Expanded(child: Text('ط­ط³ط§ط¨ط§طھ ط§ظ„ط¥ط¯ط§ط±ط© ظˆط§ظ„طھظˆطµظٹظ„ (${_staff.length})', style: const TextStyle(fontWeight: FontWeight.w600))), if (_isOwner) FilledButton.icon(onPressed: _creating ? null : _create, icon: const Icon(Icons.person_add_alt_1), label: const Text('ط¥ط¶ط§ظپط© ظ…ظˆط¸ظپ'))])),
    if (!_isOwner) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 8), child: Align(alignment: Alignment.centerRight, child: Text('ط¹ط±ط¶ ط§ظ„ظ…ظˆط¸ظپظٹظ† ظ…طھط§ط­طŒ ظˆط¥ظ†ط´ط§ط، ط§ظ„ط­ط³ط§ط¨ط§طھ ظ„ظ…ط§ظ„ظƒ ط§ظ„ظ†ط¸ط§ظ… ظپظ‚ط·.', style: TextStyle(fontSize: 12, color: Colors.black54)))),
    Expanded(child: RefreshIndicator(onRefresh: _load, child: _loading && _staff.isEmpty ? const Center(child: CircularProgressIndicator()) : _error != null && _staff.isEmpty ? ListView(children: [const SizedBox(height: 90), Center(child: Text(_error!)), Center(child: TextButton(onPressed: _load, child: const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©')))]) : _staff.isEmpty ? ListView(children: const [SizedBox(height: 90), Center(child: Text('ظ„ط§ طھظˆط¬ط¯ ط­ط³ط§ط¨ط§طھ ظ…ظˆط¸ظپظٹظ†.'))]) : ListView.separated(padding: const EdgeInsets.fromLTRB(12, 4, 12, 18), itemCount: _staff.length, separatorBuilder: (_, __) => const SizedBox(height: 4), itemBuilder: (_, i) {
      final person = _staff[i]; if (person is! Map) return const SizedBox.shrink();
      final active = person['isActive'] == true;
      return Card(child: ListTile(leading: CircleAvatar(backgroundColor: const Color(0xFFFCE7F0), foregroundColor: _brand, child: Icon(person['userType'] == 'courier' ? Icons.delivery_dining : Icons.badge_outlined)), title: Text('${person['fullName'] ?? 'ظ…ظˆط¸ظپ'}', style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${_role(person['userType'])} آ· ${person['phone'] ?? person['email'] ?? 'ظ„ط§ طھظˆط¬ط¯ ط¨ظٹط§ظ†ط§طھ ط§طھطµط§ظ„'}\n${active ? 'ط§ظ„ط­ط³ط§ط¨ ظ†ط´ط·' : 'ط§ظ„ط­ط³ط§ط¨ ظ…ظˆظ‚ظˆظپ'}'), isThreeLine: true, trailing: Icon(active ? Icons.check_circle : Icons.pause_circle, color: active ? Colors.green : Colors.orange)));
    })))
  ]);
}

class _CreateStaffDialog extends StatefulWidget {
  const _CreateStaffDialog();
  @override
  State<_CreateStaffDialog> createState() => _CreateStaffDialogState();
}
class _CreateStaffDialogState extends State<_CreateStaffDialog> {
  final _key = GlobalKey<FormState>(); final _name = TextEditingController(), _phone = TextEditingController(), _email = TextEditingController(), _password = TextEditingController();
  String _role = 'staff'; bool _hide = true;
  @override
  void dispose() { _name.dispose(); _phone.dispose(); _email.dispose(); _password.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(title: const Text('ط¥ظ†ط´ط§ط، ط­ط³ط§ط¨ ظ…ظˆط¸ظپ'), content: SingleChildScrollView(child: Form(key: _key, child: Column(mainAxisSize: MainAxisSize.min, children: [
    TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'ط§ظ„ط§ط³ظ… ط§ظ„ظƒط§ظ…ظ„'), validator: (v) => v == null || v.trim().length < 2 ? 'ط£ط¯ط®ظ„ ط§ط³ظ…ط§ظ‹ طµط­ظٹط­ط§ظ‹.' : null),
    TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'ط±ظ‚ظ… ط§ظ„ظ‡ط§طھظپ (ط§ط®طھظٹط§ط±ظٹ)')),
    TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'ط§ظ„ط¨ط±ظٹط¯ ط§ظ„ط¥ظ„ظƒطھط±ظˆظ†ظٹ (ط§ط®طھظٹط§ط±ظٹ)'), validator: (v) => v != null && v.trim().isNotEmpty && !v.contains('@') ? 'ط§ظ„ط¨ط±ظٹط¯ ط§ظ„ط¥ظ„ظƒطھط±ظˆظ†ظٹ ط؛ظٹط± طµط­ظٹط­.' : null),
    DropdownButtonFormField<String>(value: _role, decoration: const InputDecoration(labelText: 'ط§ظ„ط¯ظˆط±'), items: const [DropdownMenuItem(value: 'staff', child: Text('ظ…ظˆط¸ظپ ط¥ط¯ط§ط±ط©')), DropdownMenuItem(value: 'courier', child: Text('ظ…ظ†ط¯ظˆط¨ طھظˆطµظٹظ„'))], onChanged: (v) => setState(() => _role = v ?? 'staff')),
    TextFormField(controller: _password, obscureText: _hide, decoration: InputDecoration(labelText: 'ظƒظ„ظ…ط© ط§ظ„ظ…ط±ظˆط± (10 ط£ط­ط±ظپ ط¹ظ„ظ‰ ط§ظ„ط£ظ‚ظ„)', suffixIcon: IconButton(onPressed: () => setState(() => _hide = !_hide), icon: Icon(_hide ? Icons.visibility : Icons.visibility_off))), validator: (v) => v == null || v.length < 10 ? 'ظƒظ„ظ…ط© ط§ظ„ظ…ط±ظˆط± ظٹط¬ط¨ ط£ظ„ط§ طھظ‚ظ„ ط¹ظ† 10 ط£ط­ط±ظپ.' : null),
    const SizedBox(height: 6), const Text('ظٹط¬ط¨ ط¥ط¯ط®ط§ظ„ ط±ظ‚ظ… ظ‡ط§طھظپ ط£ظˆ ط¨ط±ظٹط¯ ط¥ظ„ظƒطھط±ظˆظ†ظٹ ظˆط§ط­ط¯ ط¹ظ„ظ‰ ط§ظ„ط£ظ‚ظ„.', style: TextStyle(fontSize: 11, color: Colors.black54)),
  ]))), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () { if (!_key.currentState!.validate()) return; if (_phone.text.trim().isEmpty && _email.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط£ط¯ط®ظ„ ط±ظ‚ظ… ط§ظ„ظ‡ط§طھظپ ط£ظˆ ط§ظ„ط¨ط±ظٹط¯ ط§ظ„ط¥ظ„ظƒطھط±ظˆظ†ظٹ.'))); return; } Navigator.pop(context, {'fullName':_name.text.trim(),'phone':_phone.text.trim().isEmpty?null:_phone.text.trim(),'email':_email.text.trim().isEmpty?null:_email.text.trim(),'password':_password.text,'userType':_role}); }, child: const Text('ط¥ظ†ط´ط§ط، ط§ظ„ط­ط³ط§ط¨'))]));
}

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.api, required this.token, required this.onUnauthorized});
  final AdminApi api; final String token; final VoidCallback onUnauthorized;
  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  final _search = TextEditingController();
  List<dynamic> _customers = [];
  bool _loading = true;
  String? _error;
  int _page = 1, _total = 0;
  Timer? _debounce;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _debounce?.cancel(); _search.dispose(); super.dispose(); }

  Future<void> _load({bool reset = false}) async {
    if (reset) _page = 1;
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final query = Uri(queryParameters: {'page': '$_page', 'limit': '25', if (_search.text.trim().isNotEmpty) 'q': _search.text.trim()}).query;
      final payload = await widget.api.get('/admin/customers?$query', widget.token);
      final rows = payload['customers']; final pagination = payload['pagination'];
      if (rows is! List) throw const AdminApiException('ظ‚ط§ط¦ظ…ط© ط§ظ„ط¹ظ…ظ„ط§ط، ط؛ظٹط± ظ…ظƒطھظ…ظ„ط©.');
      if (mounted) setState(() { _customers = rows; _total = pagination is Map && pagination['total'] is num ? (pagination['total'] as num).toInt() : rows.length; });
    } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = e.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„ط¹ظ…ظ„ط§ط،.'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ظ‚ط§ط¦ظ…ط© ط§ظ„ط¹ظ…ظ„ط§ط،.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _openCustomer(Map customer) async {
    final id = customer['id']; if (id is! String || id.isEmpty) return;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (sheetContext) => CustomerDetailsSheet(api: widget.api, token: widget.token, customerId: id, onUnauthorized: widget.onUnauthorized));
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), child: TextField(controller: _search, onChanged: (_) { _debounce?.cancel(); _debounce = Timer(const Duration(milliseconds: 350), () => _load(reset: true)); }, decoration: InputDecoration(hintText: 'ط§ط¨ط­ط« ط¨ط§ظ„ط§ط³ظ… ط£ظˆ ط§ظ„ظ‡ط§طھظپ ط£ظˆ ط§ظ„ط¨ط±ظٹط¯', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(onPressed: () { _search.clear(); _load(reset: true); }, icon: const Icon(Icons.close)), border: const OutlineInputBorder(), isDense: true))),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Row(children: [Text('ط§ظ„ط¹ظ…ظ„ط§ط،: $_total', style: const TextStyle(fontWeight: FontWeight.w600)), const Spacer(), IconButton(onPressed: _loading ? null : () => _load(), icon: const Icon(Icons.refresh))])),
    Expanded(child: _loading && _customers.isEmpty ? const Center(child: CircularProgressIndicator()) : _error != null && _customers.isEmpty ? _CustomerMessage(message: _error!, onRetry: () => _load()) : RefreshIndicator(onRefresh: () => _load(reset: true), child: _customers.isEmpty ? ListView(children: const [SizedBox(height: 90), Icon(Icons.people_outline, size: 48, color: Colors.black38), SizedBox(height: 12), Center(child: Text('ظ„ط§ ظٹظˆط¬ط¯ ط¹ظ…ظ„ط§ط، ظ…ط·ط§ط¨ظ‚ظˆظ† ظ„ظ„ط¨ط­ط«.'))]) : ListView.separated(padding: const EdgeInsets.fromLTRB(12, 4, 12, 16), itemCount: _customers.length + 1, separatorBuilder: (_, __) => const SizedBox(height: 4), itemBuilder: (context, index) {
      if (index == _customers.length) return Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [IconButton(onPressed: _page > 1 && !_loading ? () { _page--; _load(); } : null, icon: const Icon(Icons.chevron_right)), Text('طµظپط­ط© $_page'), IconButton(onPressed: _customers.length == 25 && _page * 25 < _total && !_loading ? () { _page++; _load(); } : null, icon: const Icon(Icons.chevron_left))]));
      final c = _customers[index]; if (c is! Map) return const SizedBox.shrink();
      final active = c['isActive'] == true;
      return Card(child: ListTile(onTap: () => _openCustomer(c), leading: CircleAvatar(backgroundColor: const Color(0xFFFCE7F0), foregroundColor: _brand, child: Text('${(c['fullName'] ?? 'ط¹').toString().trim().isNotEmpty ? (c['fullName'] ?? 'ط¹').toString().trim()[0] : 'ط¹'}')), title: Text('${c['fullName'] ?? 'ط¹ظ…ظٹظ„'}', style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${c['phone'] ?? c['email'] ?? 'ظ„ط§ طھظˆط¬ط¯ ط¨ظٹط§ظ†ط§طھ ط§طھطµط§ظ„'}\n${c['orderCount'] ?? 0} ط·ظ„ط¨ آ· ${(c['totalSpentLyd'] is num ? (c['totalSpentLyd'] as num).toStringAsFixed(2) : '0.00')} ط¯.ظ„'), isThreeLine: true, trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(active ? Icons.check_circle : Icons.pause_circle, color: active ? Colors.green : Colors.orange, size: 19), const Icon(Icons.chevron_left)])));
    })))
  ]);
}

class CustomerDetailsSheet extends StatefulWidget {
  const CustomerDetailsSheet({super.key, required this.api, required this.token, required this.customerId, required this.onUnauthorized});
  final AdminApi api; final String token; final String customerId; final VoidCallback onUnauthorized;
  @override
  State<CustomerDetailsSheet> createState() => _CustomerDetailsSheetState();
}

class _CustomerDetailsSheetState extends State<CustomerDetailsSheet> {
  Map<String, dynamic>? _customer; List<dynamic> _orders = []; bool _loading = true; String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { final data = await widget.api.get('/admin/customers/${widget.customerId}', widget.token); final c = data['customer']; if (c is! Map<String,dynamic>) throw const AdminApiException('طھظپط§طµظٹظ„ ط§ظ„ط¹ظ…ظٹظ„ ط؛ظٹط± ظ…ظƒطھظ…ظ„ط©.'); if (mounted) setState(() { _customer = c; _orders = data['orders'] is List ? data['orders'] as List : []; }); }
    on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = e.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ طھظپط§طµظٹظ„ ط§ظ„ط¹ظ…ظٹظ„.'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ طھظپط§طµظٹظ„ ط§ظ„ط¹ظ…ظٹظ„.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  String _date(dynamic value) { final parsed = DateTime.tryParse('$value'); return parsed == null ? 'â€”' : '${parsed.year}/${parsed.month.toString().padLeft(2,'0')}/${parsed.day.toString().padLeft(2,'0')}'; }
  String _status(dynamic value) => {'pending':'ظ‚ظٹط¯ ط§ظ„ط§ظ†طھط¸ط§ط±','confirmed':'طھظ… ط§ظ„طھط£ظƒظٹط¯','preparing':'ظ‚ظٹط¯ ط§ظ„طھط¬ظ‡ظٹط²','ready_for_delivery':'ط¬ط§ظ‡ط² ظ„ظ„طھظˆطµظٹظ„','out_for_delivery':'ظپظٹ ط§ظ„ط·ط±ظٹظ‚','delivered':'طھظ… ط§ظ„طھط³ظ„ظٹظ…','cancelled':'ظ…ظ„ط؛ظٹ','failed_delivery':'طھط¹ط°ط± ط§ظ„طھط³ظ„ظٹظ…'}['$value'] ?? '$value';
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: SizedBox(height: MediaQuery.sizeOf(context).height * .86, child: _loading ? const Center(child: CircularProgressIndicator()) : _error != null ? _CustomerMessage(message: _error!, onRetry: () => _load()) : _customer == null ? const SizedBox.shrink() : ListView(padding: const EdgeInsets.all(18), children: [
    Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(4)))), const SizedBox(height: 18),
    Text('${_customer!['fullName'] ?? 'ط§ظ„ط¹ظ…ظٹظ„'}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)), const SizedBox(height: 8),
    _detail(Icons.phone_outlined, '${_customer!['phone'] ?? 'ظ„ط§ ظٹظˆط¬ط¯ ط±ظ‚ظ… ظ‡ط§طھظپ'}'), _detail(Icons.email_outlined, '${_customer!['email'] ?? 'ظ„ط§ ظٹظˆط¬ط¯ ط¨ط±ظٹط¯ ط¥ظ„ظƒطھط±ظˆظ†ظٹ'}'), _detail(Icons.calendar_today_outlined, 'طھط§ط±ظٹط® ط§ظ„طھط³ط¬ظٹظ„: ${_date(_customer!['createdAt'])}'),
    const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: [ _stat('ظƒظ„ ط§ظ„ط·ظ„ط¨ط§طھ', '${_customer!['orderCount'] ?? 0}'), _stat('ط§ظ„ظ…ط³ظ„ظ‘ظ…ط©', '${_customer!['deliveredOrders'] ?? 0}'), _stat('ط¥ط¬ظ…ط§ظ„ظٹ ط§ظ„ظ…ط´طھط±ظٹط§طھ', '${(_customer!['totalSpentLyd'] is num ? (_customer!['totalSpentLyd'] as num).toStringAsFixed(2) : '0.00')} ط¯.ظ„') ]),
    const SizedBox(height: 20), const Text('ط¢ط®ط± ط§ظ„ط·ظ„ط¨ط§طھ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)), const SizedBox(height: 8),
    if (_orders.isEmpty) const Text('ظ„ط§ طھظˆط¬ط¯ ط·ظ„ط¨ط§طھ ظ„ظ‡ط°ط§ ط§ظ„ط¹ظ…ظٹظ„.') else ..._orders.whereType<Map>().map((o) => Card(child: ListTile(leading: const Icon(Icons.receipt_long, color: _brand), title: Text('ط·ظ„ط¨ #${o['orderNumber'] ?? 'â€”'}'), subtitle: Text('${_status(o['status'])} آ· ${_date(o['createdAt'])}'), trailing: Text('${o['totalLyd'] ?? 0} ط¯.ظ„', style: const TextStyle(fontWeight: FontWeight.bold))))),
  ])));
  Widget _detail(IconData icon, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Icon(icon, size: 19, color: Colors.black54), const SizedBox(width: 10), Expanded(child: Text(value))]));
  Widget _stat(String label, String value) => Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFFCE7F0), borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)), const SizedBox(height: 4), Text(value, style: const TextStyle(fontWeight: FontWeight.bold))]));
}

class _CustomerMessage extends StatelessWidget {
  const _CustomerMessage({required this.message, required this.onRetry});
  final String message; final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.info_outline, size: 38, color: Colors.black45), const SizedBox(height: 10), Text(message, textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©'))])));
}

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key, required this.api, required this.token, required this.onUnauthorized});
  final AdminApi api; final String token; final VoidCallback onUnauthorized;
  @override
  State<InventoryPage> createState() => _InventoryPageState();
}
class _InventoryPageState extends State<InventoryPage> {
  final _search = TextEditingController();
  List<dynamic> _items = []; bool _loading = true, _lowOnly = false; String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final payload = await widget.api.get('/admin/inventory', widget.token);
      final rows = payload['items'];
      if (rows is! List) throw const AdminApiException('ظ‚ط§ط¦ظ…ط© ط§ظ„ظ…ط®ط²ظˆظ† ط؛ظٹط± طµط§ظ„ط­ط©.');
      if (mounted) setState(() => _items = rows);
    } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = e.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„ظ…ط®ط²ظˆظ†.'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ط¨ظٹط§ظ†ط§طھ ط§ظ„ظ…ط®ط²ظˆظ†.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  int _stock(dynamic value) => value is num ? value.toInt() : int.tryParse('$value') ?? 0;
  List<Map<String, dynamic>> get _visible => _items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).where((e) {
    final q = _search.text.trim().toLowerCase();
    final matches = q.isEmpty || ['productName', 'sku', 'color', 'size'].any((k) => '${e[k] ?? ''}'.toLowerCase().contains(q));
    return matches && (!_lowOnly || _stock(e['stock']) <= 5);
  }).toList();
  Future<void> _adjust(Map<String, dynamic> item) async {
    final quantity = TextEditingController(text: '${_stock(item['stock'])}');
    final reason = TextEditingController(); final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
      title: const Text('طھط¹ط¯ظٹظ„ ظƒظ…ظٹط© ط§ظ„ظ…ط®ط²ظˆظ†'),
      content: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${item['productName'] ?? 'ظ…ظ†طھط¬'} آ· ${item['color'] ?? 'â€”'} آ· ${item['size'] ?? 'â€”'}'), const SizedBox(height: 14),
        TextFormField(controller: quantity, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'ط§ظ„ظƒظ…ظٹط© ط§ظ„ط¬ط¯ظٹط¯ط©', border: OutlineInputBorder()), validator: (v) { final n = double.tryParse(v ?? ''); return n == null || !n.isFinite || n < 0 || n > 1000000 ? 'ط£ط¯ط®ظ„ ظƒظ…ظٹط© ظ…ظ† 0 ط¥ظ„ظ‰ 1,000,000.' : null; }),
        const SizedBox(height: 10), TextFormField(controller: reason, maxLength: 240, maxLines: 2, decoration: const InputDecoration(labelText: 'ط³ط¨ط¨ ط§ظ„طھط¹ط¯ظٹظ„', border: OutlineInputBorder()), validator: (v) => (v == null || v.trim().length < 3) ? 'ط§ظƒطھط¨ ط³ط¨ط¨ط§ظ‹ ظ„ط§ ظٹظ‚ظ„ ط¹ظ† 3 ط£ط­ط±ظپ.' : null),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('ط­ظپط¸ ط§ظ„طھط¹ط¯ظٹظ„'))],
    )));
    if (confirmed != true) { quantity.dispose(); reason.dispose(); return; }
    try {
      await widget.api.post('/admin/inventory/${item['variantId']}/adjust', widget.token, {'quantity': double.parse(quantity.text), 'reason': reason.text.trim()});
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھظ… طھط­ط¯ظٹط« ط§ظ„ظ…ط®ط²ظˆظ† ظˆطھط³ط¬ظٹظ„ ط§ظ„ط­ط±ظƒط©.'))); await _load(); }
    } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
    on TimeoutException { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط¹ط¯ظٹظ„ ط§ظ„ظ…ط®ط²ظˆظ†. طھط­ظ‚ظ‚ ظ…ظ† ط§ظ„ظƒظ…ظٹط© ظ‚ط¨ظ„ ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©.'))); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھط¹ط°ط± طھط¹ط¯ظٹظ„ ط§ظ„ظ…ط®ط²ظˆظ†.'))); }
    quantity.dispose(); reason.dispose();
  }
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final rows = _visible; final lowCount = _items.whereType<Map>().where((e) => _stock(e['stock']) <= 5).length;
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Column(children: [
        Row(children: [Expanded(child: _summary('ط¥ط¬ظ…ط§ظ„ظٹ ط§ظ„ظ…طھط؛ظٹط±ط§طھ', '${_items.length}', Icons.inventory_2_outlined, Colors.indigo)), const SizedBox(width: 8), Expanded(child: _summary('ظ…ط®ط²ظˆظ† ظ…ظ†ط®ظپط¶ (â‰¤ 5)', '$lowCount', Icons.warning_amber_rounded, Colors.deepOrange))]),
        const SizedBox(height: 12), TextField(controller: _search, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: 'ط§ط¨ط­ط« ط¨ط§ظ„ظ…ظ†طھط¬ ط£ظˆ SKU ط£ظˆ ط§ظ„ظ„ظˆظ† ط£ظˆ ط§ظ„ظ…ظ‚ط§ط³', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(onPressed: () { _search.clear(); setState(() {}); }, icon: const Icon(Icons.clear)), border: const OutlineInputBorder(), isDense: true)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('ط¹ط±ط¶ ط§ظ„ظ…ط®ط²ظˆظ† ط§ظ„ظ…ظ†ط®ظپط¶ ظپظ‚ط·'), value: _lowOnly, onChanged: (v) => setState(() => _lowOnly = v)),
      ])),
      Expanded(child: RefreshIndicator(onRefresh: _load, child: _loading && _items.isEmpty ? const Center(child: CircularProgressIndicator()) : _error != null && _items.isEmpty ? ListView(children: [const SizedBox(height: 80), Center(child: Text(_error!)), Center(child: TextButton(onPressed: _load, child: const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©')))]) : rows.isEmpty ? ListView(children: [const SizedBox(height: 90), Center(child: Text(_error ?? 'ظ„ط§ طھظˆط¬ط¯ ط¹ظ†ط§طµط± ظ…ط·ط§ط¨ظ‚ط©.'))]) : ListView.builder(padding: const EdgeInsets.fromLTRB(12, 4, 12, 18), itemCount: rows.length, itemBuilder: (context, index) {
        final item = rows[index], stock = _stock(item['stock']); final low = stock <= 5;
        return Card(child: ListTile(isThreeLine: true, leading: CircleAvatar(backgroundColor: (low ? Colors.deepOrange : Colors.teal).withOpacity(.10), foregroundColor: low ? Colors.deepOrange : Colors.teal, child: Icon(low ? Icons.warning_amber : Icons.inventory_2_outlined)), title: Text('${item['productName'] ?? 'ظ…ظ†طھط¬'}', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('SKU: ${item['sku'] ?? 'â€”'}\n${item['color'] ?? 'â€”'} آ· ${item['size'] ?? 'â€”'}'), trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text('$stock ظ‚ط·ط¹ط©', style: TextStyle(fontWeight: FontWeight.bold, color: low ? Colors.deepOrange : Colors.teal, fontSize: 16)), TextButton(onPressed: () => _adjust(item), child: const Text('طھط¹ط¯ظٹظ„'))])));
      }))),
    ]);
  }
  Widget _summary(String title, String value, IconData icon, Color color) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [Icon(icon, color: color), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(fontSize: 11, color: Colors.black54))]))])));
}


class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key, required this.api, required this.token, required this.onUnauthorized});
  final AdminApi api; final String token; final VoidCallback onUnauthorized;
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _products = [], _categories = [];
  bool _loading = true, _activeOnly = false; String? _categoryFilter, _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        widget.api.get('/products?includeInactive=true&limit=60', widget.token),
        widget.api.get('/categories', widget.token),
      ]);
      final rows = results[0]['products'], cats = results[1]['categories'];
      if (rows is! List || cats is! List) throw const AdminApiException('ط¨ظٹط§ظ†ط§طھ ط§ظ„ظ…ظ†طھط¬ط§طھ ط£ظˆ ط§ظ„طھطµظ†ظٹظپط§طھ ط؛ظٹط± طµط§ظ„ط­ط©.');
      if (mounted) setState(() {
        _products = rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _categories = cats.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = e.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„ظ…ظ†طھط¬ط§طھ.'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ط§ظ„ظ…ظ†طھط¬ط§طھ.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  List<Map<String, dynamic>> get _visible {
    final q = _search.text.trim().toLowerCase();
    return _products.where((p) {
      final match = q.isEmpty || ['nameAr','nameEn','sku'].any((k) => '${p[k] ?? ''}'.toLowerCase().contains(q));
      return match && (!_activeOnly || p['isActive'] == true) && (_categoryFilter == null || p['categoryId'] == _categoryFilter);
    }).toList();
  }
  String _categoryName(dynamic id) {
    for (final c in _categories) { if (c['id'] == id) return '${c['nameAr'] ?? 'â€”'}'; }
    return 'ط¨ط¯ظˆظ† طھطµظ†ظٹظپ';
  }
  bool _matchesImageSignature(List<int> bytes, String contentType) {
    bool has(int offset, List<int> signature) => bytes.length >= offset + signature.length &&
        List.generate(signature.length, (i) => bytes[offset + i] == signature[i]).every((v) => v);
    switch (contentType) {
      case 'image/jpeg': return has(0, [0xFF, 0xD8, 0xFF]);
      case 'image/png': return has(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      case 'image/webp': return has(0, [0x52, 0x49, 0x46, 0x46]) && has(8, [0x57, 0x45, 0x42, 0x50]);
      case 'image/avif': return has(4, [0x66, 0x74, 0x79, 0x70]) && (has(8, [0x61, 0x76, 0x69, 0x66]) || has(8, [0x61, 0x76, 0x69, 0x73]));
      default: return false;
    }
  }
  Future<void> _editProduct([Map<String, dynamic>? product]) async {
    final sku = TextEditingController(text: '${product?['sku'] ?? ''}');
    final nameAr = TextEditingController(text: '${product?['nameAr'] ?? ''}');
    final nameEn = TextEditingController(text: '${product?['nameEn'] ?? ''}');
    final descAr = TextEditingController(text: '${product?['descriptionAr'] ?? ''}');
    final descEn = TextEditingController(text: '${product?['descriptionEn'] ?? ''}');
    final price = TextEditingController(text: '${product?['priceLyd'] ?? ''}');
    final compare = TextEditingController(text: '${product?['compareAtPriceLyd'] ?? ''}');
    final images = TextEditingController(text: ((product?['images'] as List?) ?? []).map((e) => e is Map ? '${e['url'] ?? ''}' : '').where((e) => e.isNotEmpty).join('\n'));
    String? categoryId = product?['categoryId'] as String?;
    bool active = product?['isActive'] != false;
    bool uploadingImage = false;
    final picker = ImagePicker();
    final key = GlobalKey<FormState>();
    final save = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
      title: Text(product == null ? 'ط¥ط¶ط§ظپط© ظ…ظ†طھط¬' : 'طھط¹ط¯ظٹظ„ ط§ظ„ظ…ظ†طھط¬'),
      content: SizedBox(width: 520, child: SingleChildScrollView(child: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: nameAr, decoration: const InputDecoration(labelText: 'ط§ط³ظ… ط§ظ„ظ…ظ†طھط¬ ط¨ط§ظ„ط¹ط±ط¨ظٹط© *'), validator: (v) => v == null || v.trim().length < 2 ? 'ط§ظ„ط§ط³ظ… ط§ظ„ط¹ط±ط¨ظٹ ظ…ط·ظ„ظˆط¨.' : null),
        TextFormField(controller: nameEn, decoration: const InputDecoration(labelText: 'ط§ظ„ط§ط³ظ… ط¨ط§ظ„ط¥ظ†ط¬ظ„ظٹط²ظٹط©')),
        TextFormField(controller: sku, decoration: const InputDecoration(labelText: 'SKU')),
        DropdownButtonFormField<String>(value: categoryId, decoration: const InputDecoration(labelText: 'ط§ظ„طھطµظ†ظٹظپ'), items: [const DropdownMenuItem(value: null, child: Text('ط¨ط¯ظˆظ† طھطµظ†ظٹظپ')), ..._categories.map((c) => DropdownMenuItem<String>(value: c['id'] as String, child: Text('${c['nameAr']}')))], onChanged: (v) => refresh(() => categoryId = v)),
        TextFormField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'ط§ظ„ط³ط¹ط± ط¨ط§ظ„ط¯ظٹظ†ط§ط± ط§ظ„ظ„ظٹط¨ظٹ *'), validator: (v) { final n = double.tryParse(v ?? ''); return n == null || !n.isFinite || n < 0 ? 'ط£ط¯ط®ظ„ ط³ط¹ط±ط§ظ‹ طµط­ظٹط­ط§ظ‹.' : null; }),
        TextFormField(controller: compare, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'ط§ظ„ط³ط¹ط± ظ‚ط¨ظ„ ط§ظ„ط®طµظ…')),
        TextFormField(controller: descAr, maxLines: 3, decoration: const InputDecoration(labelText: 'ط§ظ„ظˆطµظپ ط¨ط§ظ„ط¹ط±ط¨ظٹط©')),
        TextFormField(controller: descEn, maxLines: 3, decoration: const InputDecoration(labelText: 'ط§ظ„ظˆطµظپ ط¨ط§ظ„ط¥ظ†ط¬ظ„ظٹط²ظٹط©')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: uploadingImage ? null : () async {
            final picked = await _chooseMedia(images.text.split('\n').where((e) => e.trim().isNotEmpty).toList());
            if (picked != null) refresh(() => images.text = picked.join('\n'));
          }, icon: const Icon(Icons.photo_library_outlined), label: const Text('ظ…ظƒطھط¨ط© ط§ظ„ظˆط³ط§ط¦ط·')),
          OutlinedButton.icon(onPressed: uploadingImage ? null : () async {
            final existing = images.text.split('\n').where((e) => e.trim().isNotEmpty).length;
            if (existing >= 12) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ظˆطµظ„طھ ط¥ظ„ظ‰ ط§ظ„ط­ط¯ ط§ظ„ط£ظ‚طµظ‰ ظˆظ‡ظˆ 12 طµظˆط±ط©.'))); return; }
            try {
              final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 92);
              if (file == null) return;
              final extension = file.name.toLowerCase().split('.').last;
              const types = {'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/webp','avif':'image/avif'};
              final contentType = types[extension];
              if (contentType == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ„طµظٹط؛ ط§ظ„ظ…ط¯ط¹ظˆظ…ط©: JPEG ظˆPNG ظˆWebP ظˆAVIF.'))); return; }
              final bytes = await file.readAsBytes();
              if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط­ط¬ظ… ط§ظ„طµظˆط±ط© ظٹط¬ط¨ ط£ظ„ط§ ظٹطھط¬ط§ظˆط² 8 ظ…ظٹط؛ط§ط¨ط§ظٹطھ.'))); return; }
              if (!_matchesImageSignature(bytes, contentType)) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ظ…ط­طھظˆظ‰ ط§ظ„ظ…ظ„ظپ ظ„ط§ ظٹط·ط§ط¨ظ‚ طµظٹط؛ط© ط§ظ„طµظˆط±ط© ط§ظ„ظ…ط­ط¯ط¯ط©.'))); return; }
              refresh(() => uploadingImage = true);
              final signed = await widget.api.post('/admin/media/presign', widget.token, {'fileName': file.name, 'contentType': contentType, 'size': bytes.length});
              final uploadUrl = signed['uploadUrl'], publicUrl = signed['publicUrl'];
              if (uploadUrl is! String || publicUrl is! String) throw const AdminApiException('ظ„ظ… ظٹط³طھظ„ظ… ط§ظ„طھط·ط¨ظٹظ‚ ط±ط§ط¨ط· ط±ظپط¹ طµط§ظ„ط­ط§ظ‹.');
              await widget.api.putBytes(uploadUrl, contentType, bytes);
              if (mounted) refresh(() { images.text = [...images.text.split('\n').where((e) => e.trim().isNotEmpty), publicUrl].join('\n'); uploadingImage = false; });
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھظ… ط±ظپط¹ ط§ظ„طµظˆط±ط© ظˆط¥ط¶ط§ظپطھظ‡ط§ ظ„ظ„ظ…ظ†طھط¬.')));
            } on AdminApiException catch (e) {
              if (e.statusCode == 401) widget.onUnauthorized();
              if (mounted) { refresh(() => uploadingImage = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
            } on TimeoutException {
              if (mounted) { refresh(() => uploadingImage = false); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط±ظپط¹ ط§ظ„طµظˆط±ط©. طھط­ظ‚ظ‚ ظ…ظ† ط§ظ„ظ…ظƒطھط¨ط© ظ‚ط¨ظ„ ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©.'))); }
            } catch (_) {
              if (mounted) { refresh(() => uploadingImage = false); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھط¹ط°ط± ط§ط®طھظٹط§ط± ط§ظ„طµظˆط±ط© ط£ظˆ ط±ظپط¹ظ‡ط§.'))); }
            }
          }, icon: uploadingImage ? const SizedBox(width: 16,height: 16,child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.upload_file), label: Text(uploadingImage ? 'ط¬ط§ط±ظچ ط§ظ„ط±ظپط¹...' : 'ط±ظپط¹ ظ…ظ† ط§ظ„ط¬ظ‡ط§ط²')),
        ]),
        TextFormField(controller: images, minLines: 2, maxLines: 5, decoration: const InputDecoration(labelText: 'ط±ظˆط§ط¨ط· ط§ظ„طµظˆط± ط§ظ„ظ…ط®طھط§ط±ط© (ط­طھظ‰ 12)')),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('ط§ظ„ظ…ظ†طھط¬ ط¸ط§ظ‡ط± ظپظٹ ط§ظ„ظ…طھط¬ط±'), value: active, onChanged: (v) => refresh(() => active = v)),
      ])))),
      actions: [TextButton(onPressed: uploadingImage ? null : () => Navigator.pop(dialogContext, false), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: uploadingImage ? null : () { if (key.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('ط­ظپط¸'))],
    ))));
    if (save == true) {
      final p = double.parse(price.text), cp = compare.text.trim().isEmpty ? null : double.tryParse(compare.text.trim());
      final imageList = images.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      final validImages = imageList.length <= 12 && imageList.every((u) { final uri = Uri.tryParse(u); return uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty; });
      if (!validImages || (compare.text.trim().isNotEmpty && (cp == null || !cp.isFinite || cp < 0))) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھط­ظ‚ظ‚ ظ…ظ† ط±ظˆط§ط¨ط· ط§ظ„طµظˆط± ظˆط³ط¹ط± ط§ظ„ظ…ظ‚ط§ط±ظ†ط©.')));
      } else {
        final body = <String, dynamic>{'sku': sku.text.trim().isEmpty ? null : sku.text.trim(), 'nameAr': nameAr.text.trim(), 'nameEn': nameEn.text.trim().isEmpty ? null : nameEn.text.trim(), 'descriptionAr': descAr.text.trim().isEmpty ? null : descAr.text.trim(), 'descriptionEn': descEn.text.trim().isEmpty ? null : descEn.text.trim(), 'categoryId': categoryId, 'priceLyd': p, 'compareAtPriceLyd': cp, 'isActive': active, 'images': imageList};
        try {
          if (product == null) { await widget.api.post('/products', widget.token, body); }
          else { await widget.api.put('/products/${product['id']}', widget.token, body); }
          if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(product == null ? 'طھظ…طھ ط¥ط¶ط§ظپط© ط§ظ„ظ…ظ†طھط¬.' : 'طھظ… طھط­ط¯ظٹط« ط§ظ„ظ…ظ†طھط¬.'))); await _load(); }
        } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
        on TimeoutException { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط§ظ„ط­ظپط¸. طھط­ظ‚ظ‚ ظ…ظ† ط§ظ„ظ…ظ†طھط¬ ظ‚ط¨ظ„ ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©.'))); }
        catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھط¹ط°ط± ط­ظپط¸ ط§ظ„ظ…ظ†طھط¬.'))); }
      }
    }
    for (final c in [sku,nameAr,nameEn,descAr,descEn,price,compare,images]) { c.dispose(); }
  }
  Future<List<String>?> _chooseMedia(List<String> current) async {
    try {
      final firstPage = await widget.api.get('/admin/media?limit=30', widget.token);
      final firstItems = firstPage['items'];
      if (firstItems is! List) throw const AdminApiException('ط§ط³طھط¬ط§ط¨ط© ظ…ظƒطھط¨ط© ط§ظ„ظˆط³ط§ط¦ط· ط؛ظٹط± طµط§ظ„ط­ط©.');
      final available = firstItems.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).where((e) => e['publicUrl'] is String).toList();
      var nextCursor = firstPage['nextCursor'] is String ? firstPage['nextCursor'] as String : null;
      var loadingMore = false;
      String? pageError;
      if (!mounted) return null;
      final selected = current.toSet();
      return await showDialog<List<String>>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) {
        Future<void> loadMore() async {
          if (loadingMore || nextCursor == null) return;
          refresh(() { loadingMore = true; pageError = null; });
          try {
            final query = Uri(queryParameters: {'limit': '30', 'cursor': nextCursor}).query;
            final page = await widget.api.get('/admin/media?$query', widget.token);
            final rows = page['items'];
            if (rows is! List) throw const AdminApiException('ط§ط³طھط¬ط§ط¨ط© طµظپط­ط© ط§ظ„ظˆط³ط§ط¦ط· ط؛ظٹط± طµط§ظ„ط­ط©.');
            final additions = rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).where((e) => e['publicUrl'] is String);
            refresh(() {
              final known = available.map((e) => e['key']).toSet();
              available.addAll(additions.where((e) => !known.contains(e['key'])));
              nextCursor = page['nextCursor'] is String ? page['nextCursor'] as String : null;
              loadingMore = false;
            });
          } on AdminApiException catch (e) {
            if (e.statusCode == 401) widget.onUnauthorized();
            refresh(() { loadingMore = false; pageError = e.message; });
          } on TimeoutException {
            refresh(() { loadingMore = false; pageError = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„طµظپط­ط© ط§ظ„طھط§ظ„ظٹط©.'; });
          } catch (_) {
            refresh(() { loadingMore = false; pageError = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ط§ظ„ظ…ط²ظٹط¯ ظ…ظ† ط§ظ„طµظˆط±.'; });
          }
        }
        return Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
          title: const Text('ظ…ظƒطھط¨ط© ط§ظ„ظˆط³ط§ط¦ط·'),
          content: SizedBox(width: 620, height: 480, child: Column(children: [
            Expanded(child: available.isEmpty
              ? const Center(child: Text('ظ„ط§ طھظˆط¬ط¯ طµظˆط± ظپظٹ ط§ظ„ظ…ظƒطھط¨ط© ط£ظˆ ط£ظ† ط§ظ„طھط®ط²ظٹظ† ط؛ظٹط± ظ…ظ‡ظٹط£.'))
              : GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: .82), itemCount: available.length, itemBuilder: (_, i) {
                  final item = available[i], url = '${item['publicUrl']}', isSelected = selected.contains(url);
                  final bytes = (item['sizeBytes'] as num?)?.toInt() ?? 0;
                  final sizeLabel = bytes >= 1024 * 1024 ? '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB' : '${(bytes / 1024).toStringAsFixed(1)} KB';
                  final modified = DateTime.tryParse('${item['lastModified'] ?? ''}');
                  final dateLabel = modified == null ? 'ط§ظ„طھط§ط±ظٹط® ط؛ظٹط± ظ…طھط§ط­' : '${modified.year}/${modified.month.toString().padLeft(2, '0')}/${modified.day.toString().padLeft(2, '0')}';
                  return InkWell(onTap: () => refresh(() { if (isSelected) { selected.remove(url); } else if (selected.length < 12) { selected.add(url); } }), child: Card(clipBehavior: Clip.antiAlias, child: Column(children: [
                    Expanded(child: Stack(fit: StackFit.expand, children: [Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image))), if (isSelected) const Align(alignment: Alignment.topLeft, child: Padding(padding: EdgeInsets.all(5), child: CircleAvatar(radius: 12, child: Icon(Icons.check, size: 16))))])),
                    Checkbox(value: isSelected, onChanged: (v) => refresh(() { if (v == true && selected.length < 12) selected.add(url); else selected.remove(url); })),
                    Padding(padding: const EdgeInsets.only(bottom: 5), child: Text('$sizeLabel آ· $dateLabel', style: const TextStyle(fontSize: 9), maxLines: 1, overflow: TextOverflow.ellipsis))
                  ])));
                })),
            if (pageError != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text(pageError!, style: const TextStyle(color: Colors.red, fontSize: 12))),
            if (nextCursor != null) Padding(padding: const EdgeInsets.only(top: 8), child: SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: loadingMore ? null : loadMore, icon: loadingMore ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.expand_more), label: Text(loadingMore ? 'ط¬ط§ط±ظچ طھط­ظ…ظٹظ„ ط§ظ„ظ…ط²ظٹط¯...' : 'طھط­ظ…ظٹظ„ ط§ظ„ظ…ط²ظٹط¯ ظ…ظ† ط§ظ„طµظˆط± (${available.length})')))),
          ])),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () => Navigator.pop(dialogContext, selected.toList()), child: Text('ط§ط³طھط®ط¯ط§ظ… (${selected.length})'))],
        ));
      }));
    } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
    on TimeoutException { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ظ…ظƒطھط¨ط© ط§ظ„ظˆط³ط§ط¦ط·.'))); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھط¹ط°ط± طھط­ظ…ظٹظ„ ظ…ظƒطھط¨ط© ط§ظ„ظˆط³ط§ط¦ط·. طھط­ظ‚ظ‚ ظ…ظ† ط¥ط¹ط¯ط§ط¯ ط§ظ„طھط®ط²ظٹظ†.'))); }
    return null;
  }

  Future<void> _hide(Map<String, dynamic> product) async {
    final yes = await showDialog<bool>(context: context, builder: (c) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(title: const Text('ط¥ط®ظپط§ط، ط§ظ„ظ…ظ†طھط¬'), content: Text('ط³ظٹطھظ… ط¥ط®ظپط§ط، آ«${product['nameAr']}آ» ظ…ظ† ط§ظ„ظ…طھط¬ط± ظ…ط¹ ط§ظ„ط§ط­طھظپط§ط¸ ط¨ط³ط¬ظ„ظ‡.'), actions: [TextButton(onPressed: () => Navigator.pop(c,false), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () => Navigator.pop(c,true), child: const Text('ط¥ط®ظپط§ط،'))])));
    if (yes != true) return;
    try { await widget.api.delete('/products/${product['id']}', widget.token); if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھظ… ط¥ط®ظپط§ط، ط§ظ„ظ…ظ†طھط¬.'))); await _load(); } }
    on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
    on TimeoutException { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط¥ط®ظپط§ط، ط§ظ„ظ…ظ†طھط¬.'))); }
  }
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final rows = _visible, active = _products.where((p) => p['isActive'] == true).length;
    return Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Column(children: [
        Row(children: [Expanded(child: _summary('ط¥ط¬ظ…ط§ظ„ظٹ ط§ظ„ظ…ظ†طھط¬ط§طھ', '${_products.length}', Icons.shopping_bag_outlined, Colors.indigo)), const SizedBox(width: 8), Expanded(child: _summary('ظ…ظ†طھط¬ط§طھ ظ†ط´ط·ط©', '$active', Icons.check_circle_outline, Colors.teal))]),
        const SizedBox(height: 10),
        TextField(controller: _search, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: 'ط§ط¨ط­ط« ط¨ط§ط³ظ… ط§ظ„ظ…ظ†طھط¬ ط£ظˆ SKU', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(onPressed: () { _search.clear(); setState(() {}); }, icon: const Icon(Icons.clear)), border: const OutlineInputBorder(), isDense: true)),
        DropdownButtonFormField<String>(value: _categoryFilter, decoration: const InputDecoration(labelText: 'طھطµظپظٹط© ط­ط³ط¨ ط§ظ„طھطµظ†ظٹظپ', border: OutlineInputBorder(), isDense: true), items: [const DropdownMenuItem<String>(value: null, child: Text('ظƒظ„ ط§ظ„طھطµظ†ظٹظپط§طھ')), ..._categories.map((c) => DropdownMenuItem<String>(value: c['id'] as String, child: Text('${c['nameAr']}')))], onChanged: (v) => setState(() => _categoryFilter = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('ط¹ط±ط¶ ط§ظ„ظ…ظ†طھط¬ط§طھ ط§ظ„ظ†ط´ط·ط© ظپظ‚ط·'), value: _activeOnly, onChanged: (v) => setState(() => _activeOnly = v)),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => _editProduct(), icon: const Icon(Icons.add), label: const Text('ط¥ط¶ط§ظپط© ظ…ظ†طھط¬ ط¬ط¯ظٹط¯'))),
      ])),
      Expanded(child: RefreshIndicator(onRefresh: _load, child: _loading && _products.isEmpty ? const Center(child: CircularProgressIndicator()) : _error != null && _products.isEmpty ? ListView(children: [const SizedBox(height: 80), Center(child: Text(_error!)), Center(child: TextButton(onPressed: _load, child: const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©')))]) : rows.isEmpty ? ListView(children: [const SizedBox(height: 90), Center(child: Text(_error ?? 'ظ„ط§ طھظˆط¬ط¯ ظ…ظ†طھط¬ط§طھ ظ…ط·ط§ط¨ظ‚ط©.'))]) : ListView.builder(padding: const EdgeInsets.fromLTRB(12,0,12,18), itemCount: rows.length, itemBuilder: (context,index) {
        final p = rows[index], imgs = p['images'] is List ? p['images'] as List : const [];
        final imageUrl = imgs.isNotEmpty && imgs.first is Map ? '${imgs.first['url'] ?? ''}' : '';
        return Card(child: ListTile(isThreeLine: true, leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: imageUrl.isEmpty ? const SizedBox(width:52,height:52,child: Icon(Icons.image_outlined)) : Image.network(imageUrl,width:52,height:52,fit:BoxFit.cover,errorBuilder: (_,__,___) => const SizedBox(width:52,height:52,child: Icon(Icons.broken_image_outlined)))), title: Text('${p['nameAr'] ?? 'ظ…ظ†طھط¬'}',style: const TextStyle(fontWeight:FontWeight.bold)), subtitle: Text('SKU: ${p['sku'] ?? 'â€”'}\n${_categoryName(p['categoryId'])} آ· ${_money(p['priceLyd'])} ط¯.ظ„'), trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') _editProduct(p); if (v == 'variants') Navigator.push(context,MaterialPageRoute(builder: (_) => ProductVariantsPage(api:widget.api,token:widget.token,product:p,onUnauthorized:widget.onUnauthorized))); if (v == 'hide') _hide(p); }, itemBuilder: (_) => [const PopupMenuItem(value:'edit',child:Text('طھط¹ط¯ظٹظ„ ط§ظ„ط¨ظٹط§ظ†ط§طھ')),const PopupMenuItem(value:'variants',child:Text('ط§ظ„ط£ظ„ظˆط§ظ† ظˆط§ظ„ظ…ظ‚ط§ط³ط§طھ ظˆط§ظ„ظ…ط®ط²ظˆظ†')),if (p['isActive'] == true) const PopupMenuItem(value:'hide',child:Text('ط¥ط®ظپط§ط، ط§ظ„ظ…ظ†طھط¬'))])));
      }))),
    ]);
  }
  Widget _summary(String title, String value, IconData icon, Color color) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [Icon(icon, color: color), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(fontSize: 11, color: Colors.black54))]))])));
  String _money(dynamic value) { final n = value is num ? value : num.tryParse('$value') ?? 0; return n.toStringAsFixed(3); }
}

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key, required this.api, required this.token, required this.onUnauthorized});
  final AdminApi api; final String token; final VoidCallback onUnauthorized;
  @override State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  List<Map<String, dynamic>> _items = []; bool _loading = true; String? _error;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try { final data = await widget.api.get('/admin/categories', widget.token), rows = data['categories']; if (rows is! List) throw const AdminApiException('ظ‚ط§ط¦ظ…ط© ط§ظ„طھطµظ†ظٹظپط§طھ ط؛ظٹط± طµط§ظ„ط­ط©.'); if (mounted) setState(() => _items = rows.whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList()); }
    on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) setState(() => _error = e.message); }
    on TimeoutException { if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„طھطµظ†ظٹظپط§طھ.'); }
    catch (_) { if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ ط§ظ„طھطµظ†ظٹظپط§طھ.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _edit([Map<String,dynamic>? item]) async {
    final ar = TextEditingController(text: '${item?['nameAr'] ?? ''}'), en = TextEditingController(text: '${item?['nameEn'] ?? ''}'), slug = TextEditingController(text: '${item?['slug'] ?? ''}'), order = TextEditingController(text: '${item?['sortOrder'] ?? 0}');
    String? parent = item?['parentId'] as String?; bool active = item?['isActive'] != false; final key = GlobalKey<FormState>();
    final save = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(title: Text(item == null ? 'ط¥ط¶ط§ظپط© طھطµظ†ظٹظپ' : 'طھط¹ط¯ظٹظ„ ط§ظ„طھطµظ†ظٹظپ'), content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: ar, decoration: const InputDecoration(labelText: 'ط§ظ„ط§ط³ظ… ط¨ط§ظ„ط¹ط±ط¨ظٹط© *'), validator: (v) => v == null || v.trim().length < 2 ? 'ط£ط¯ط®ظ„ ط§ط³ظ…ط§ظ‹ طµط­ظٹط­ط§ظ‹.' : null),
      TextFormField(controller: en, decoration: const InputDecoration(labelText: 'ط§ظ„ط§ط³ظ… ط¨ط§ظ„ط¥ظ†ط¬ظ„ظٹط²ظٹط©')),
      TextFormField(controller: slug, decoration: const InputDecoration(labelText: 'ط§ظ„ط±ط§ط¨ط· ط§ظ„ظ…ط®طھطµط± (a-z, 0-9, -) *'), validator: (v) => v == null || !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(v.trim()) || v.trim().length < 2 ? 'ط§ط³طھط®ط¯ظ… ط£ط­ط±ظپط§ظ‹ ط¥ظ†ط¬ظ„ظٹط²ظٹط© طµط؛ظٹط±ط© ظˆط£ط±ظ‚ط§ظ…ط§ظ‹ ظˆط´ط±ط·ط©.' : null),
      DropdownButtonFormField<String>(value: parent, decoration: const InputDecoration(labelText: 'ط§ظ„طھطµظ†ظٹظپ ط§ظ„ط£ط¨'), items: [const DropdownMenuItem<String>(value: null, child: Text('ط¨ط¯ظˆظ† طھطµظ†ظٹظپ ط£ط¨')), ..._items.where((c) => c['parentId'] == null && c['id'] != item?['id']).map((c) => DropdownMenuItem<String>(value: c['id'] as String, child: Text('${c['nameAr']}')))], onChanged: (v) => refresh(() => parent = v)),
      TextFormField(controller: order, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طھط±طھظٹط¨ ط§ظ„ط¹ط±ط¶'), validator: (v) => int.tryParse(v ?? '') == null || int.parse(v!) < 0 ? 'ط£ط¯ط®ظ„ ط±ظ‚ظ…ط§ظ‹ طµط­ظٹط­ط§ظ‹.' : null),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('ط§ظ„طھطµظ†ظٹظپ ظ†ط´ط·'), value: active, onChanged: (v) => refresh(() => active = v)),
    ])))), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () { if (key.currentState!.validate()) Navigator.pop(ctx, true); }, child: const Text('ط­ظپط¸'))]))));
    if (save == true) {
      final body = {'nameAr': ar.text.trim(), 'nameEn': en.text.trim().isEmpty ? null : en.text.trim(), 'slug': slug.text.trim(), 'parentId': parent, 'sortOrder': int.parse(order.text), 'isActive': active};
      try { if (item == null) { await widget.api.post('/categories', widget.token, body); } else { await widget.api.put('/categories/${item['id']}', widget.token, body); } if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھظ… ط­ظپط¸ ط§ظ„طھطµظ†ظٹظپ.'))); await _load(); } }
      on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
      on TimeoutException { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط§ظ„ط­ظپط¸.'))); }
    }
    for (final c in [ar,en,slug,order]) { c.dispose(); }
  }
  Future<void> _disable(Map<String,dynamic> item) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(title: const Text('ط¥ظٹظ‚ط§ظپ ط§ظ„طھطµظ†ظٹظپ'), content: Text('ط³ظٹطھظ… ط¥ظٹظ‚ط§ظپ آ«${item['nameAr']}آ» ط¯ظˆظ† ط­ط°ظپ ط§ظ„ظ…ظ†طھط¬ط§طھ ط§ظ„ظ…ط±طھط¨ط·ط©.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('ط¥ظٹظ‚ط§ظپ'))])));
    if (yes != true) return; try { await widget.api.delete('/categories/${item['id']}', widget.token); if (mounted) await _load(); } on AdminApiException catch (e) { if (e.statusCode == 401) widget.onUnauthorized(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); } on TimeoutException { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط¥ظٹظ‚ط§ظپ ط§ظ„طھطµظ†ظٹظپ.'))); } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھط¹ط°ط± ط¥ظٹظ‚ط§ظپ ط§ظ„طھطµظ†ظٹظپ.'))); }
  }
  @override Widget build(BuildContext context) => Column(children: [Padding(padding: const EdgeInsets.all(12), child: Row(children: [Expanded(child: Text('${_items.length} طھطµظ†ظٹظپ', style: const TextStyle(fontWeight: FontWeight.bold))), FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('ط¥ط¶ط§ظپط© طھطµظ†ظٹظپ'))])), Expanded(child: RefreshIndicator(onRefresh: _load, child: _loading && _items.isEmpty ? const Center(child: CircularProgressIndicator()) : _error != null && _items.isEmpty ? ListView(children: [const SizedBox(height: 80), Center(child: Text(_error!)), TextButton(onPressed: _load, child: const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©'))]) : ListView.builder(itemCount: _items.length, itemBuilder: (_, i) { final c = _items[i]; return Card(child: ListTile(leading: CircleAvatar(child: const Icon(Icons.category_outlined)), title: Text('${c['nameAr']}', style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('${c['slug']} آ· طھط±طھظٹط¨ ${c['sortOrder']} آ· ${c['isActive'] == true ? 'ظ†ط´ط·' : 'ظ…طھظˆظ‚ظپ'}'), trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') _edit(c); if (v == 'disable') _disable(c); }, itemBuilder: (_) => [const PopupMenuItem(value: 'edit', child: Text('طھط¹ط¯ظٹظ„')), if (c['isActive'] == true) const PopupMenuItem(value: 'disable', child: Text('ط¥ظٹظ‚ط§ظپ'))]))); }))) ]);
}

class ProductVariantsPage extends StatefulWidget {
  const ProductVariantsPage({super.key, required this.api, required this.token, required this.product, required this.onUnauthorized});
  final AdminApi api; final String token; final Map<String,dynamic> product; final VoidCallback onUnauthorized;
  @override
  State<ProductVariantsPage> createState() => _ProductVariantsPageState();
}
class _ProductVariantsPageState extends State<ProductVariantsPage> {
  List<Map<String,dynamic>> _variants=[]; bool _loading=true; String? _error;
  String get _base => '/products/${widget.product['id']}/variants';
  @override
  void initState(){super.initState();_load();}
  Future<void> _load() async {
    setState((){_loading=true;_error=null;});
    try { final data=await widget.api.get(_base,widget.token), rows=data['variants']; if(rows is! List) throw const AdminApiException('ظ‚ط§ط¦ظ…ط© ط§ظ„ظ…طھط؛ظٹط±ط§طھ ط؛ظٹط± طµط§ظ„ط­ط©.'); if(mounted)setState(()=>_variants=rows.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList()); }
    on AdminApiException catch(e){if(e.statusCode==401)widget.onUnauthorized();if(mounted)setState(()=>_error=e.message);}
    on TimeoutException{if(mounted)setState(()=>_error='ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ ط§ظ„ط®ظٹط§ط±ط§طھ.');}
    catch(_){if(mounted)setState(()=>_error='طھط¹ط°ط± طھط­ظ…ظٹظ„ ط®ظٹط§ط±ط§طھ ط§ظ„ظ…ظ†طھط¬.');}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _edit([Map<String,dynamic>? v]) async {
    final sku=TextEditingController(text:'${v?['sku']??''}'), color=TextEditingController(text:'${v?['colorName']??''}'), size=TextEditingController(text:'${v?['sizeName']??''}'), price=TextEditingController(text:'${v?['priceLyd']??''}'), stock=TextEditingController(text:'${v?['stockQuantity']??0}'), image=TextEditingController(text:'${v?['imageUrl']??''}');
    bool active=v?['isActive']!=false;
    final key=GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, refresh) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: Text(v == null ? 'ط¥ط¶ط§ظپط© ط®ظٹط§ط± ظ…ظ†طھط¬' : 'طھط¹ط¯ظٹظ„ ط®ظٹط§ط± ط§ظ„ظ…ظ†طھط¬'),
                content: Form(
                  key: key,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(controller: sku, decoration: const InputDecoration(labelText: 'SKU')),
                        TextFormField(controller: color, decoration: const InputDecoration(labelText: 'ط§ظ„ظ„ظˆظ†')),
                        TextFormField(controller: size, decoration: const InputDecoration(labelText: 'ط§ظ„ظ…ظ‚ط§ط³')),
                        TextFormField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'ط³ط¹ط± ط®ط§طµ (ط§ط®طھظٹط§ط±ظٹ)')),
                        if (v == null)
                          TextFormField(controller: stock, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'ط§ظ„ظ…ط®ط²ظˆظ† ط§ظ„ط§ظپطھطھط§ط­ظٹ'), validator: (s) { final n = double.tryParse(s ?? ''); return n == null || !n.isFinite || n < 0 || n > 100000000 ? 'ط£ط¯ط®ظ„ ظƒظ…ظٹط© طµط­ظٹط­ط©.' : null; })
                        else
                          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('ظ„طھط¹ط¯ظٹظ„ ط§ظ„ظ…ط®ط²ظˆظ† ط§ظ„ط­ط§ظ„ظٹ ط§ط³طھط®ط¯ظ… طھط¨ظˆظٹط¨ ط§ظ„ظ…ط®ط²ظˆظ† ط­طھظ‰ طھظڈط³ط¬ظ„ ط­ط±ظƒط© ط§ظ„طھط¹ط¯ظٹظ„.')),
                        TextFormField(controller: image, decoration: const InputDecoration(labelText: 'ط±ط§ط¨ط· طµظˆط±ط© ط§ظ„ط®ظٹط§ط±')),
                        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('ط§ظ„ط®ظٹط§ط± ظ†ط´ط·'), value: active, onChanged: (b) => refresh(() => active = b)),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('ط¥ظ„ط؛ط§ط،')),
                  FilledButton(onPressed: () { if (key.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('ط­ظپط¸')),
                ],
              ),
            );
          },
        );
      },
    );
    if(ok==true){
      final p=price.text.trim().isEmpty?null:double.tryParse(price.text.trim()), im=image.text.trim();
      final uri=im.isEmpty?null:Uri.tryParse(im);
      final validImage=im.isEmpty||(uri!=null&&(uri.scheme=='https'||uri.scheme=='http')&&uri.host.isNotEmpty);
      if((price.text.trim().isNotEmpty&&(p==null||!p.isFinite||p<0))||!validImage){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('طھط­ظ‚ظ‚ ظ…ظ† ط§ظ„ط³ط¹ط± ظˆط±ط§ط¨ط· ط§ظ„طµظˆط±ط©.')));}
      else{
        final attrs = v == null ? <String,dynamic>{} : (v['attributes'] is Map ? Map<String,dynamic>.from(v['attributes']) : <String,dynamic>{});
        final body=<String,dynamic>{'sku':sku.text.trim().isEmpty?null:sku.text.trim(),'colorName':color.text.trim().isEmpty?null:color.text.trim(),'sizeName':size.text.trim().isEmpty?null:size.text.trim(),'priceLyd':p,'attributes':attrs,'stockQuantity':v==null?double.parse(stock.text):v['stockQuantity'],'imageUrl':im.isEmpty?null:im,'isActive':active};
        try{if(v==null){await widget.api.post(_base,widget.token,body);}else{await widget.api.put('$_base/${v['id']}',widget.token,body);}if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('طھظ… ط­ظپط¸ ط®ظٹط§ط± ط§ظ„ظ…ظ†طھط¬.')));await _load();}}
        on AdminApiException catch(e){if(e.statusCode==401)widget.onUnauthorized();if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
        on TimeoutException{if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© ط§ظ„ط­ظپط¸.')));}
      }
    }
    for(final c in [sku,color,size,price,stock,image]){c.dispose();}
  }
  Future<void> _disable(Map<String,dynamic> v) async {
    final yes=await showDialog<bool>(context:context,builder:(d)=>Directionality(textDirection:TextDirection.rtl,child:AlertDialog(title:const Text('طھط¹ط·ظٹظ„ ط§ظ„ط®ظٹط§ط±'),content:const Text('ط³ظٹطھظ… ط¥ط®ظپط§ط، ظ‡ط°ط§ ط§ظ„ظ„ظˆظ†/ط§ظ„ظ…ظ‚ط§ط³ ظ…ط¹ ط§ظ„ط§ط­طھظپط§ط¸ ط¨ط³ط¬ظ„ ط§ظ„ظ…ط®ط²ظˆظ†.'),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const Text('ط¥ظ„ط؛ط§ط،')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const Text('طھط¹ط·ظٹظ„'))])));
    if(yes!=true)return;
    try{await widget.api.delete('$_base/${v['id']}',widget.token);if(mounted)await _load();}
    on AdminApiException catch(e){if(e.statusCode==401)widget.onUnauthorized();if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('ط®ظٹط§ط±ط§طھ ${widget.product['nameAr']??'ط§ظ„ظ…ظ†طھط¬'}')),body:Column(children:[
    Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:Text('${_variants.length} ط®ظٹط§ط±',style:const TextStyle(fontWeight:FontWeight.bold))),FilledButton.icon(onPressed:()=>_edit(),icon:const Icon(Icons.add),label:const Text('ط¥ط¶ط§ظپط© ظ„ظˆظ†/ظ…ظ‚ط§ط³'))])),
    Expanded(child:RefreshIndicator(onRefresh:_load,child:_loading&&_variants.isEmpty?const Center(child:CircularProgressIndicator()):_error!=null&&_variants.isEmpty?ListView(children:[const SizedBox(height:80),Center(child:Text(_error!)),TextButton(onPressed:_load,child:const Text('ط¥ط¹ط§ط¯ط© ط§ظ„ظ…ط­ط§ظˆظ„ط©'))]):_variants.isEmpty?ListView(children:const [SizedBox(height:90),Center(child:Text('ظ„ط§ طھظˆط¬ط¯ ط®ظٹط§ط±ط§طھ ظ„ظ‡ط°ط§ ط§ظ„ظ…ظ†طھط¬.'))]):ListView.builder(itemCount:_variants.length,itemBuilder:(context,i){final v=_variants[i];return Card(child:ListTile(title:Text('${v['colorName']??'ط¨ط¯ظˆظ† ظ„ظˆظ†'} آ· ${v['sizeName']??'ط¨ط¯ظˆظ† ظ…ظ‚ط§ط³'}'),subtitle:Text('SKU: ${v['sku']??'â€”'} آ· ط§ظ„ظ…ط®ط²ظˆظ†: ${v['stockQuantity']??0}\nط§ظ„ط³ط¹ط±: ${v['priceLyd']??'ط³ط¹ط± ط§ظ„ظ…ظ†طھط¬'} آ· ${v['isActive']==true?'ظ†ط´ط·':'ظ…ط¹ط·ظ„'}'),trailing:PopupMenuButton<String>(onSelected:(a){if(a=='edit')_edit(v);if(a=='disable')_disable(v);},itemBuilder:(_)=>[const PopupMenuItem(value:'edit',child:Text('طھط¹ط¯ظٹظ„')),if(v['isActive']==true)const PopupMenuItem(value:'disable',child:Text('طھط¹ط·ظٹظ„'))])));}))),
  ]));
}

class OrderDetailsPage extends StatefulWidget {
  const OrderDetailsPage({super.key, required this.api, required this.token, required this.orderId, required this.onUnauthorized});
  final AdminApi api;
  final String token;
  final String orderId;
  final VoidCallback onUnauthorized;
  @override
  State<OrderDetailsPage> createState() => _OrderDetailsPageState();
}

class _OrderDetailsPageState extends State<OrderDetailsPage> {
  Map<String, dynamic>? _order;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  static const Map<String, List<String>> _transitions = {
    'pending': ['confirmed', 'cancelled'],
    'confirmed': ['preparing', 'cancelled'],
    'preparing': ['ready_for_delivery', 'cancelled'],
    'ready_for_delivery': ['out_for_delivery', 'cancelled'],
    'out_for_delivery': ['delivered', 'failed_delivery'],
    'failed_delivery': ['ready_for_delivery', 'cancelled'],
    'delivered': [],
    'cancelled': [],
  };

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final payload = await widget.api.get('/admin/orders/${widget.orderId}', widget.token);
      final order = payload['order'];
      if (order is! Map<String, dynamic>) throw const AdminApiException('ط¨ظٹط§ظ†ط§طھ طھظپط§طµظٹظ„ ط§ظ„ط·ظ„ط¨ ط؛ظٹط± ظ…ظƒطھظ…ظ„ط©.');
      if (mounted) setState(() => _order = order);
    } on AdminApiException catch (error) {
      if (error.statusCode == 401) widget.onUnauthorized();
      if (mounted) setState(() => _error = error.message);
    } on TimeoutException {
      if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھط­ظ…ظٹظ„ طھظپط§طµظٹظ„ ط§ظ„ط·ظ„ط¨.');
    } catch (_) {
      if (mounted) setState(() => _error = 'طھط¹ط°ط± طھط­ظ…ظٹظ„ طھظپط§طµظٹظ„ ط§ظ„ط·ظ„ط¨.');
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _changeStatus(String status) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('طھط£ظƒظٹط¯ طھط؛ظٹظٹط± ط­ط§ظ„ط© ط§ظ„ط·ظ„ط¨'),
      content: Text('ظ‡ظ„ طھط±ظٹط¯ طھط؛ظٹظٹط± ط­ط§ظ„ط© ط§ظ„ط·ظ„ط¨ ط¥ظ„ظ‰ آ«${_statusLabel(status)}آ»طں'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('طھط£ظƒظٹط¯'))],
    ));
    if (confirmed != true || !mounted) return;
    await _perform(() => widget.api.patch('/admin/orders/${widget.orderId}/status', widget.token, {'status': status}));
  }

  Future<void> _changePayment(String paymentStatus) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('طھط£ظƒظٹط¯ طھط­ط¯ظٹط« ط§ظ„ط¯ظپط¹'),
      content: Text('ظ‡ظ„ طھط±ظٹط¯ طھط¹ظٹظٹظ† ط­ط§ظ„ط© ط§ظ„ط¯ظپط¹ ط¥ظ„ظ‰ آ«${_paymentLabel(paymentStatus)}آ»طں'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ط¥ظ„ط؛ط§ط،')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('طھط£ظƒظٹط¯'))],
    ));
    if (confirmed != true || !mounted) return;
    await _perform(() => widget.api.patch('/admin/orders/${widget.orderId}/payment', widget.token, {'paymentStatus': paymentStatus}));
  }

  Future<void> _perform(Future<Map<String, dynamic>> Function() action) async {
    setState(() { _saving = true; _error = null; });
    try {
      await action();
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('طھظ… طھط­ط¯ظٹط« ط§ظ„ط·ظ„ط¨ ط¨ظ†ط¬ط§ط­.')));
    } on AdminApiException catch (error) {
      if (error.statusCode == 401) widget.onUnauthorized();
      if (mounted) setState(() => _error = error.message);
    } on TimeoutException {
      if (mounted) setState(() => _error = 'ط§ظ†طھظ‡طھ ظ…ظ‡ظ„ط© طھظ†ظپظٹط° ط§ظ„ط¹ظ…ظ„ظٹط©. ط­ط¯ظ‘ط« ط§ظ„ط¨ظٹط§ظ†ط§طھ ظ„ظ„طھط£ظƒط¯ ظ…ظ† ط§ظ„ظ†طھظٹط¬ط©.');
    } catch (_) {
      if (mounted) setState(() => _error = 'طھط¹ط°ط± طھظ†ظپظٹط° ط§ظ„ط¹ظ…ظ„ظٹط©.');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  String _money(dynamic value) {
    final amount = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return '${amount.toStringAsFixed(2)} ط¯.ظ„';
  }

  Widget _section(String title, List<Widget> children) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      ...children,
    ])),
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 112, child: Text(label, style: const TextStyle(color: Colors.black54))),
      Expanded(child: Text(value.isEmpty ? 'â€”' : value, style: const TextStyle(fontWeight: FontWeight.w500))),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final customer = order?['customer'] is Map ? order!['customer'] as Map : <String, dynamic>{};
    final address = order?['address'];
    final addressText = address is String ? address : address is Map ? address.entries.map((e) => '${e.key}: ${e.value}').join('طŒ ') : '';
    final items = order?['items'] is List ? order!['items'] as List : <dynamic>[];
    final status = '${order?['status'] ?? ''}';
    final transitions = _transitions[status] ?? const <String>[];
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: Text('طھظپط§طµظٹظ„ ط§ظ„ط·ظ„ط¨ #${order?['orderNumber'] ?? ''}'), actions: [IconButton(onPressed: _load, tooltip: 'طھط­ط¯ظٹط«', icon: const Icon(Icons.refresh))]),
      body: _loading && order == null ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(14), children: [
        if (_error != null) Card(color: const Color(0xFFFFF0F0), child: Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: const TextStyle(color: Colors.red)))),
        if (order != null) ...[
          _section('ظ…ظ„ط®طµ ط§ظ„ط·ظ„ط¨', [
            _line('ط±ظ‚ظ… ط§ظ„ط·ظ„ط¨', '#${order['orderNumber'] ?? ''}'),
            _line('طھط§ط±ظٹط® ط§ظ„ط¥ظ†ط´ط§ط،', '${order['createdAt'] ?? ''}'),
            _line('ط§ظ„ط­ط§ظ„ط©', _statusLabel(status)),
            _line('ط­ط§ظ„ط© ط§ظ„ط¯ظپط¹', _paymentLabel('${order['paymentStatus'] ?? ''}')),
            _line('ط·ط±ظٹظ‚ط© ط§ظ„ط¯ظپط¹', '${order['paymentMethod'] ?? 'â€”'}'),
          ]),
          _section('ط¨ظٹط§ظ†ط§طھ ط§ظ„ط¹ظ…ظٹظ„', [
            _line('ط§ظ„ط§ط³ظ…', '${customer['name'] ?? ''}'),
            _line('ط§ظ„ظ‡ط§طھظپ', '${customer['phone'] ?? ''}'),
            _line('ط§ظ„ط¨ط±ظٹط¯', '${customer['email'] ?? ''}'),
            _line('ط§ظ„ط¹ظ†ظˆط§ظ†', addressText),
          ]),
          _section('ط¹ظ†ط§طµط± ط§ظ„ط·ظ„ط¨', [
            if (items.isEmpty) const Text('ظ„ط§ طھظˆط¬ط¯ ط¹ظ†ط§طµط± ظ…ط³ط¬ظ„ط©.'),
            ...items.whereType<Map>().map((item) => Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${item['name'] ?? 'ظ…ظ†طھط¬'}', style: const TextStyle(fontWeight: FontWeight.w600)), Text('ط§ظ„ظƒظ…ظٹط©: ${item['quantity'] ?? 0} أ— ${_money(item['unitPriceLyd'])}', style: const TextStyle(color: Colors.black54, fontSize: 12))])),
              Text(_money(item['lineTotalLyd']), style: const TextStyle(fontWeight: FontWeight.bold)),
            ]))),
            const Divider(),
            _line('ط§ظ„ظ…ط¬ظ…ظˆط¹ ط§ظ„ظپط±ط¹ظٹ', _money(order['subtotalLyd'])),
            _line('ط§ظ„طھظˆطµظٹظ„', _money(order['deliveryFeeLyd'])),
            _line('ط§ظ„ط®طµظ…', _money(order['discountLyd'])),
            _line('ط§ظ„ط¥ط¬ظ…ط§ظ„ظٹ', _money(order['totalLyd'])),
          ]),
          if ('${order['notes'] ?? ''}'.isNotEmpty || '${order['adminNotes'] ?? ''}'.isNotEmpty)
            _section('ط§ظ„ظ…ظ„ط§ط­ط¸ط§طھ', [if ('${order['notes'] ?? ''}'.isNotEmpty) _line('ظ…ظ„ط§ط­ط¸ط© ط§ظ„ط¹ظ…ظٹظ„', '${order['notes']}'), if ('${order['adminNotes'] ?? ''}'.isNotEmpty) _line('ظ…ظ„ط§ط­ط¸ط© ط§ظ„ط¥ط¯ط§ط±ط©', '${order['adminNotes']}')]),
          _section('ط¥ط¬ط±ط§ط،ط§طھ ط§ظ„ط·ظ„ط¨', [
            if (transitions.isEmpty) const Text('ظ„ط§ طھظˆط¬ط¯ ط§ظ†طھظ‚ط§ظ„ط§طھ ط­ط§ظ„ط© ظ…طھط§ط­ط© ظ„ظ‡ط°ط§ ط§ظ„ط·ظ„ط¨.'),
            if (transitions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: transitions.map((next) => OutlinedButton(onPressed: _saving ? null : () => _changeStatus(next), child: Text(_statusLabel(next)))).toList()),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('${order['paymentStatus']}'),
              value: const ['unpaid', 'paid', 'refunded', 'failed'].contains('${order['paymentStatus']}') ? '${order['paymentStatus']}' : null,
              decoration: const InputDecoration(labelText: 'طھط­ط¯ظٹط« ط­ط§ظ„ط© ط§ظ„ط¯ظپط¹', border: OutlineInputBorder()),
              items: const [DropdownMenuItem(value: 'unpaid', child: Text('ط؛ظٹط± ظ…ط¯ظپظˆط¹')), DropdownMenuItem(value: 'paid', child: Text('ظ…ط¯ظپظˆط¹')), DropdownMenuItem(value: 'refunded', child: Text('ظ…ط³طھط±ط¯')), DropdownMenuItem(value: 'failed', child: Text('ظپط´ظ„ ط§ظ„ط¯ظپط¹'))],
              onChanged: _saving ? null : (value) { if (value != null && value != order['paymentStatus']) _changePayment(value); },
            ),
            if (_saving) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          ]),
        ],
      ]),
    ));
  }
}

String _paymentLabel(String status) => const {
  'unpaid': 'ط؛ظٹط± ظ…ط¯ظپظˆط¹', 'paid': 'ظ…ط¯ظپظˆط¹', 'refunded': 'ظ…ط³طھط±ط¯', 'failed': 'ظپط´ظ„ ط§ظ„ط¯ظپط¹',
}[status] ?? (status.isEmpty ? 'ط؛ظٹط± ظ…ط­ط¯ط¯' : status);

String _statusLabel(String status) => const {
  'pending': 'ط¨ط§ظ†طھط¸ط§ط± ط§ظ„طھط£ظƒظٹط¯', 'confirmed': 'ظ…ط¤ظƒط¯', 'preparing': 'ظ‚ظٹط¯ ط§ظ„طھط¬ظ‡ظٹط²', 'ready_for_delivery': 'ط¬ط§ظ‡ط² ظ„ظ„طھظˆطµظٹظ„', 'out_for_delivery': 'ط®ط±ط¬ ظ„ظ„طھظˆطµظٹظ„', 'delivered': 'طھظ… ط§ظ„طھط³ظ„ظٹظ…', 'cancelled': 'ظ…ظ„ط؛ظٹ', 'failed_delivery': 'طھط¹ط°ط± ط§ظ„طھط³ظ„ظٹظ…',
}[status] ?? (status.isEmpty ? 'ط؛ظٹط± ظ…ط­ط¯ط¯' : status);

