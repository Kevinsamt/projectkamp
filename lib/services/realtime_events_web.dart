import 'dart:convert';
import 'dart:js_interop';

import 'package:http/http.dart' as http;
import 'package:sambung_app/services/realtime_events.dart';

@JS('EventSource')
extension type _JsEventSource._(JSObject _) implements JSObject {
  external factory _JsEventSource(String url);
  external set onmessage(JSFunction? handler);
  external void close();
}

extension type _JsMessageEvent._(JSObject _) implements JSObject {
  external JSAny? get data;
}

class _WebRealtimeSubscription implements RealtimeSubscription {
  _WebRealtimeSubscription(String url, void Function(String scope) onScope)
    : _es = _JsEventSource(url) {
    _es.onmessage = ((_JsMessageEvent event) {
      final raw = event.data;
      if (!raw.isA<JSString>()) return;
      try {
        final decoded = jsonDecode((raw as JSString).toDart);
        if (decoded is Map<String, dynamic> && decoded['scope'] is String) {
          onScope(decoded['scope'] as String);
        }
      } on Object {
        // Abaikan event yang tidak valid.
      }
    }).toJS;
  }

  final _JsEventSource _es;

  @override
  void close() {
    _es.onmessage = null;
    _es.close();
  }
}

RealtimeSubscription subscribeRealtime({
  required String baseUrl,
  required http.Client client,
  required void Function(String scope) onScope,
}) => _WebRealtimeSubscription('$baseUrl/events', onScope);
