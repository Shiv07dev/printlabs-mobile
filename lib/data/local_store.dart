import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../core/config.dart';

typedef Record = Map<String, dynamic>;

/// An unavailable server is not the same as an expired session.
enum SessionRestoreResult { authenticated, signedOut, unavailable }

class ApiRequestException implements Exception {
  const ApiRequestException(this.statusCode, this.message);
  final int statusCode;
  final String message;
  @override
  String toString() => 'Exception: $message';
}

class Store extends ChangeNotifier {
  static const _pushChannel = MethodChannel('printlabs/push');
  static const _storage = FlutterSecureStorage();
  final _client = http.Client();
  List<Record> orders = [];
  List<Record> shops = [];
  List<Record> documents = [];
  Record? operatorShop;
  String name = 'Guest';
  String email = '';
  final motionPreference = ValueNotifier<bool>(false);
  bool get reduceMotion => motionPreference.value;
  void setReduceMotion(bool value) {
    motionPreference.value = value;
    notifyListeners();
  }

  Future<void> refreshShops() async {
    final token = _token;
    final result = (await request('GET', '/shops') as List).cast<Record>();
    if (_token == token) {
      shops = result;
      notifyListeners();
    }
  }

  Future<void> refreshOperatorShop() async {
    final token = _token;
    final result = await request('GET', '/operator/shop') as Record;
    if (_token == token) {
      operatorShop = result;
      notifyListeners();
    }
  }

  Future<void> refreshCatalog() async {
    if (!hasSession) return;
    final token = _token;
    try {
      if (role == 'Customer') {
        final result = await Future.wait([
          request('GET', '/shops'),
          request('GET', '/documents'),
        ]);
        if (_token == token) {
          shops = (result[0] as List).cast<Record>();
          documents = (result[1] as List).cast<Record>();
          notifyListeners();
        }
      } else if (role == 'Operator') {
        await refreshOperatorShop();
      }
    } catch (_) {
      /* Order status polling continues during a catalog outage. */
    }
  }

  Future<void> removeDocument(Record document) async {
    await request('DELETE', "/documents/${document['_id']}");
    documents.removeWhere((entry) => entry['_id'] == document['_id']);
    notifyListeners();
  }

  String role = 'Customer';
  bool deletionPending = false;
  bool selfRegistered = false;
  bool pushEnabled = false;
  String? error;
  String? _token;
  Timer? _poll;
  Timer? _reconnect;
  http.Client? _eventsClient;
  StreamSubscription<String>? _eventsSubscription;
  bool get hasSession => _token != null;
  bool _loadingOrders = false;

  Future<dynamic> request(String method, String path, [Record? body]) async {
    final message = http.Request(method, Uri.parse('$api$path'));
    if (_token != null) message.headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      message.headers['Content-Type'] = 'application/json';
      message.body = jsonEncode(body);
    }
    final isPdfPath = path.endsWith('/bundle') || path.endsWith('/pdf');
    final isStartup =
        path == '/me' && method == 'GET' ||
        path == '/auth/login' ||
        path == '/auth/register' ||
        path == '/auth/partner-register';
    // Free cloud instances can take over 50 seconds to wake. Do not confuse
    // a slow or unavailable server with a bad password or expired session.
    final timeout = Duration(seconds: isPdfPath ? 180 : (isStartup ? 90 : 25));
    final response = await http.Response.fromStream(
      await _client.send(message).timeout(timeout),
    ).timeout(timeout);
    if (response.statusCode == 204) return null;
    final contentType = response.headers['content-type'] ?? '';
    final bytes = response.bodyBytes;
    final pdfSignature =
        bytes.length >= 5 && String.fromCharCodes(bytes.take(5)) == '%PDF-';
    if (response.statusCode < 400 && isPdfPath && pdfSignature) return bytes;
    if (response.statusCode < 400 &&
        path.endsWith('/original') &&
        contentType.contains('application/octet-stream'))
      return bytes;
    if (response.statusCode < 400 &&
        isPdfPath &&
        !contentType.contains('application/json')) {
      throw Exception(
        'The backend returned HTTP ${response.statusCode}, but not a PDF. Check the backend and storage setup.',
      );
    }
    return _decode(response);
  }

  dynamic _decode(http.Response response) {
    if (!(response.headers['content-type']?.contains('application/json') ??
        false)) {
      throw Exception(
        'Unexpected server response (HTTP ${response.statusCode}). Check that the PrintLabs backend is running.',
      );
    }
    final payload = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode >= 400) {
      throw ApiRequestException(
        response.statusCode,
        payload is Map
            ? (payload['error']?.toString() ?? 'Request failed.')
            : 'Request failed.',
      );
    }
    return payload;
  }

  Future<void> renameDocument(Record document, String name) async {
    final changed = (await request('PATCH', "/documents/${document['_id']}", {
      'name': name,
    })) as Record;
    document['name'] = changed['name'];
    notifyListeners();
  }

  Future<void> updateName(String label) async {
    final changed = (await request('PATCH', '/me', {'name': label})) as Record;
    name = changed['name'] as String;
    notifyListeners();
  }

  Future<Record> upload(
    String name,
    Uint8List bytes,
    bool original, {
    String? uploadId,
    Future<void>? abortTrigger,
    ValueChanged<double>? onProgress,
  }) async {
    final token = _token;
    final request = http.AbortableMultipartRequest(
      'POST',
      Uri.parse('$api/documents'),
      abortTrigger: abortTrigger,
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.fields['preferOriginal'] = '$original';
    if (uploadId != null) request.fields['uploadId'] = uploadId;
    Stream<List<int>> chunks() async* {
      for (var offset = 0; offset < bytes.length; offset += 65536) {
        final end = offset + 65536 < bytes.length
            ? offset + 65536
            : bytes.length;
        yield Uint8List.sublistView(bytes, offset, end);
        onProgress?.call(end / bytes.length);
      }
    }

    request.files.add(
      http.MultipartFile('file', chunks(), bytes.length, filename: name),
    );
    final response = await http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 120)),
    ).timeout(const Duration(seconds: 120));
    final document = _decode(response) as Record;
    if (_token == token) {
      documents.removeWhere((entry) => entry['_id'] == document['id']);
      documents.insert(0, {...document, '_id': document['id']});
      notifyListeners();
    }
    return document;
  }

  /// Ephemeral conversion, independent of the retained document library.
  Future<Uint8List> convertToPdf(
    String name,
    Uint8List bytes, {
    Future<void>? abortTrigger,
    ValueChanged<double>? onProgress,
  }) async {
    final token = _token;
    if (token == null) throw Exception('Sign in to convert files.');
    if (bytes.isEmpty || bytes.length > 20 * 1024 * 1024)
      throw Exception('Choose a non-empty file under 20 MB.');
    final request = http.AbortableMultipartRequest(
      'POST',
      Uri.parse('$api/convert/pdf'),
      abortTrigger: abortTrigger,
    );
    request.headers['Authorization'] = 'Bearer $token';
    Stream<List<int>> chunks() async* {
      for (int offset = 0; offset < bytes.length; offset += 65536) {
        final end = (offset + 65536).clamp(0, bytes.length).toInt();
        yield Uint8List.sublistView(bytes, offset, end);
        onProgress?.call(end / bytes.length);
      }
    }

    request.files.add(
      http.MultipartFile('file', chunks(), bytes.length, filename: name),
    );
    final response = await http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 180)),
    ).timeout(const Duration(seconds: 180));
    if (_token != token)
      throw Exception('Session changed. Sign in and convert again.');
    final result = response.bodyBytes;
    final pdf =
        result.length >= 5 && String.fromCharCodes(result.take(5)) == '%PDF-';
    if (response.statusCode < 300 &&
        pdf &&
        (response.headers['content-type'] ?? '').contains('application/pdf'))
      return result;
    if (response.statusCode >= 400) _decode(response);
    throw Exception('The server did not return a valid converted PDF.');
  }

  Future<void> signIn(
    String email,
    String password, {
    String? newName,
    String? shopName,
    String? address,
    bool rememberSession = true,
  }) async {
    final registration = newName != null;
    final result = (await request(
      'POST',
      shopName != null
          ? '/auth/partner-register'
          : registration
          ? '/auth/register'
          : '/auth/login',
      {
        'email': email,
        'password': password,
        if (registration) 'name': newName,
        if (shopName != null) 'shopName': shopName,
        if (shopName != null) 'address': address,
      },
    )) as Record;
    _token = result['token'] as String;
    try {
      if (rememberSession) {
        await _storage.write(key: 'printlabs.session', value: _token);
      } else {
        await _storage.delete(key: 'printlabs.session');
      }
      await _open(result);
    } catch (_) {
      _token = null;
      await _storage.delete(key: 'printlabs.session');
      rethrow;
    }
  }

  /// Restore the persisted session before drawing onboarding or login.
  /// Only an explicit unauthorized JSON response invalidates the saved token.
  Future<SessionRestoreResult> restoreSession() async {
    try {
      _token = await _storage.read(key: 'printlabs.session');
      if (_token == null) return SessionRestoreResult.signedOut;
      await _open((await request('GET', '/me')) as Record);
      return SessionRestoreResult.authenticated;
    } on ApiRequestException catch (failure) {
      _token = null;
      if (failure.statusCode == 401) {
        try {
          await _storage.delete(key: 'printlabs.session');
        } catch (_) {
          // A failed storage operation should not hide the sign-in form.
        }
        return SessionRestoreResult.signedOut;
      }
      return SessionRestoreResult.unavailable;
    } catch (_) {
      _token = null;
      return SessionRestoreResult.unavailable;
    }
  }

  Future<bool> restore() async =>
      await restoreSession() == SessionRestoreResult.authenticated;

  Future<bool> onboardingComplete() async {
    try {
      return await _storage.read(key: 'printlabs.onboarding-complete') ==
          'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> completeOnboarding() async {
    try {
      await _storage.write(key: 'printlabs.onboarding-complete', value: 'true');
    } catch (_) {
      // Onboarding is a cosmetic preference, never an authentication gate.
    }
  }

  /// Explicit choice to use a different account when restoration is unavailable.
  Future<void> clearSavedSession() async {
    try {
      await _clearAccount();
    } catch (_) {
      // The in-memory account has already been cleared.
    }
  }

  Future<void> _open(Record account) async {
    name = account['name'] as String;
    email = account['email']?.toString() ?? '';
    role = account['role'] as String;
    deletionPending = account['deletionPending'] == true;
    selfRegistered = account['selfRegistered'] == true;
    if (deletionPending) return;
    shops = (await request('GET', '/shops') as List).cast<Record>();
    if (role == 'Customer') {
      documents = (await request('GET', '/documents') as List).cast<Record>();
    }
    await refresh();
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(refresh());
      unawaited(refreshCatalog());
    });
    closeEvents();
    unawaited(connectEvents());
    unawaited(_restorePush());
  }

  Future<void> _restorePush() async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        role != 'Customer')
      return;
    try {
      if (await _storage.read(key: 'printlabs.push-opt-in') == 'true' &&
          hasSession) {
        await configurePush(true, prompt: false);
      }
    } catch (_) {
      // The in-app order stream remains available without push delivery.
    }
  }

  Future<void> configurePush(bool enabled, {bool prompt = true}) async {
    final session = _token;
    if (session == null) throw Exception('Sign in to manage notifications.');
    if (enabled) {
      final token = await _pushChannel.invokeMethod<String>('token', {
        'prompt': prompt,
      });
      if (token == null)
        throw Exception(
          'Allow notifications in Android settings to receive order updates.',
        );
      if (_token != session) return;
      final previous = await _storage.read(key: 'printlabs.push-token');
      if (_token != session) return;
      if (previous != null && previous != token) {
        await request('DELETE', '/push/device', {'token': previous});
        if (_token != session) return;
      }
      await request('PUT', '/push/device', {'token': token});
      if (_token != session) return;
      await _storage.write(key: 'printlabs.push-token', value: token);
      await _storage.write(key: 'printlabs.push-opt-in', value: 'true');
    } else {
      final token = await _storage.read(key: 'printlabs.push-token');
      if (token != null && _token == session)
        await request('DELETE', '/push/device', {'token': token});
      await _storage.delete(key: 'printlabs.push-opt-in');
      await _storage.delete(key: 'printlabs.push-token');
    }
    if (_token != session) return;
    pushEnabled = enabled;
    notifyListeners();
  }

  Future<void> connectEvents() async {
    final token = _token;
    if (token == null) return;
    final client = http.Client();
    _eventsClient = client;
    try {
      final message = http.Request('GET', Uri.parse('$api/events/orders'));
      message.headers['Authorization'] = 'Bearer $token';
      message.headers['Accept'] = 'text/event-stream';
      final response = await client
          .send(message)
          .timeout(const Duration(seconds: 15));
      if (_token != token || _eventsClient != client) {
        client.close();
        return;
      }
      if (response.statusCode != 200)
        throw Exception('Order events unavailable.');
      _eventsSubscription = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
              if (line == 'event: orders') {
                unawaited(refresh());
                if (role == 'Customer') unawaited(refreshCatalog());
              }
            },
            onError: (Object error) => reconnectEvents(client),
            onDone: () => reconnectEvents(client),
            cancelOnError: true,
          );
    } catch (_) {
      reconnectEvents(client);
    }
  }

  void reconnectEvents(http.Client client) {
    client.close();
    if (_eventsClient != client || _token == null) return;
    _eventsClient = null;
    _reconnect?.cancel();
    _reconnect = Timer(
      const Duration(seconds: 8),
      () => unawaited(connectEvents()),
    );
  }

  void closeEvents() {
    _reconnect?.cancel();
    unawaited(_eventsSubscription?.cancel());
    final client = _eventsClient;
    _eventsClient = null;
    client?.close();
  }

  Future<void> refresh() async {
    final token = _token;
    if (token == null || _loadingOrders) return;
    _loadingOrders = true;
    try {
      final result = (await request('GET', '/orders') as List).cast<Record>();
      if (_token != token) return;
      _reconcile(result);
      error = null;
    } catch (exception) {
      if (_token == token) error = exception.toString();
    } finally {
      _loadingOrders = false;
      if (_token == token) notifyListeners();
    }
  }

  void _reconcile(List<Record> result) {
    final current = {for (final order in orders) order['id']: order};
    orders = result.map((record) {
      final existing = current[record['id']];
      if (existing == null) return record;
      existing
        ..clear()
        ..addAll(record);
      return existing;
    }).toList();
  }

  Future<void> deleteAccount(String password) async {
    await request('DELETE', '/me', {
      'password': password,
      'confirmation': 'DELETE',
    });
    await _clearAccount();
  }

  Future<void> logout() async {
    try {
      await request('POST', '/auth/logout');
    } finally {
      await _clearAccount();
    }
  }

  Future<void> _clearAccount() async {
    _poll?.cancel();
    closeEvents();
    _token = null;
    deletionPending = false;
    selfRegistered = false;
    email = '';
    pushEnabled = false;
    orders = [];
    documents = [];
    shops = [];
    operatorShop = null;
    await _storage.delete(key: 'printlabs.session');
  }

  Future<Record> place(Record config) async {
    final saved = (await request('POST', '/orders', config)) as Record;
    final index = orders.indexWhere((entry) => entry['id'] == saved['id']);
    if (index < 0) {
      orders.insert(0, saved);
      notifyListeners();
      return saved;
    }
    final existing = orders[index]..addAll(saved);
    notifyListeners();
    return existing;
  }

  Future<void> transition(Record order, String next, {String? reason}) =>
      _change(order, 'status', {
        'status': next,
        if (reason != null) 'reason': reason,
      });

  Future<void> receivePayment(Record order) =>
      _change(order, 'offline-payment');

  Future<void> _change(Record order, String action, [Record? body]) async {
    try {
      final changed = (await request(
        'PATCH',
        '/orders/${order['id']}/$action',
        body,
      )) as Record;
      order.addAll(changed);
      error = null;
    } catch (exception) {
      error = exception.toString();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _poll?.cancel();
    closeEvents();
    _token = null;
    _client.close();
    motionPreference.dispose();
    super.dispose();
  }
}
