import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sambung_app/services/realtime_events.dart';

class _IoRealtimeSubscription implements RealtimeSubscription {
  _IoRealtimeSubscription({
    required String baseUrl,
    required http.Client client,
    required void Function(String scope) onScope,
  }) : _url = Uri.parse('$baseUrl/events'),
       _client = client,
       _onScope = onScope {
    unawaited(_connect());
  }

  final Uri _url;
  final http.Client _client;
  final void Function(String scope) _onScope;
  StreamSubscription<String>? _sub;
  Timer? _retry;
  bool _closed = false;
  var _backoffSeconds = 2;

  Future<void> _connect() async {
    if (_closed) return;
    try {
      final req = http.Request('GET', _url)
        ..headers['accept'] = 'text/event-stream';
      final res = await _client.send(req).timeout(const Duration(seconds: 10));
      if (_closed) return;
      if (res.statusCode != 200) {
        // Endpoint tidak tersedia (mis. MockClient di test): berhenti rapi.
        return;
      }
      _backoffSeconds = 2;
      _sub = res.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
              if (_closed || !line.startsWith('data:')) return;
              final raw = line.substring(5).trim();
              if (raw.isEmpty) return;
              try {
                final decoded = jsonDecode(raw);
                if (decoded is Map<String, dynamic> &&
                    decoded['scope'] is String) {
                  _onScope(decoded['scope'] as String);
                }
              } on Object {
                // Abaikan payload SSE non-JSON.
              }
            },
            onError: (_) => _scheduleReconnect(),
            onDone: _scheduleReconnect,
            cancelOnError: true,
          );
    } on Object {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_closed) return;
    _sub?.cancel();
    _sub = null;
    _retry?.cancel();
    final delay = Duration(seconds: _backoffSeconds);
    _backoffSeconds = (_backoffSeconds * 2).clamp(2, 30);
    _retry = Timer(delay, _connect);
  }

  @override
  void close() {
    _closed = true;
    _retry?.cancel();
    _retry = null;
    unawaited(_sub?.cancel() ?? Future<void>.value());
    _sub = null;
  }
}

RealtimeSubscription subscribeRealtime({
  required String baseUrl,
  required http.Client client,
  required void Function(String scope) onScope,
}) => _IoRealtimeSubscription(
  baseUrl: baseUrl,
  client: client,
  onScope: onScope,
);
