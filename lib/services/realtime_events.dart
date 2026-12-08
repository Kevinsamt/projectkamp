import 'package:http/http.dart' as http;

import 'package:sambung_app/services/realtime_events_io.dart'
    if (dart.library.js_interop) 'package:sambung_app/services/realtime_events_web.dart'
    as impl;

/// Pegangan koneksi realtime (`/api/events`); panggil [close] saat store dibuang.
abstract class RealtimeSubscription {
  void close();
}

RealtimeSubscription subscribeRealtime({
  required String baseUrl,
  required http.Client client,
  required void Function(String scope) onScope,
}) => impl.subscribeRealtime(baseUrl: baseUrl, client: client, onScope: onScope);
