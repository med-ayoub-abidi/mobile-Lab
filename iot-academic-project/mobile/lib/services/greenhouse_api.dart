import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/actuator_command.dart';
import '../models/greenhouse_device.dart';
import '../models/greenhouse_snapshot.dart';

class GreenhouseApi {
  GreenhouseApi({
    required this.baseUrl,
    this.accessToken,
    this.onUnauthorized,
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final Uri baseUrl;
  final String? accessToken;
  final Future<void> Function()? onUnauthorized;
  final http.Client _client;
  final Duration timeout;

  Future<GreenhouseSnapshot> fetchSnapshot({
    DateTime? measurementsSince,
  }) async {
    final cutoff =
        measurementsSince ?? DateTime.now().subtract(const Duration(days: 30));
    final responses = await Future.wait([
      _getCollection('sensors'),
      _getCollection('measurements', since: cutoff),
    ]);

    return GreenhouseSnapshot(
      sensors: responses[0].map(GreenhouseSensor.fromJson).toList(),
      measurements: responses[1].map(SensorMeasurement.fromJson).toList(),
    );
  }

  Future<List<ActuatorCommand>> fetchCommands() async {
    final commands = await _getCollection('commands');
    return commands.map(ActuatorCommand.fromJson).toList();
  }

  Future<List<GreenhouseDevice>> fetchDevices() async {
    final devices = await _getCollection('devices');
    return devices.map(GreenhouseDevice.fromJson).toList();
  }

  Future<void> sendCommand({
    int? deviceId,
    required String actuator,
    required String action,
    int? durationSeconds,
  }) async {
    final payload = <String, Object>{
      if (deviceId != null) 'device': '/api/devices/$deviceId',
      'actuator': actuator,
      'action': action,
      'durationSeconds': ?durationSeconds,
    };
    final response = await _request(
      _client.post(
        baseUrl.resolve('/api/commands'),
        headers: _headers(contentType: true),
        body: jsonEncode(payload),
      ),
    );
    _ensureSuccess(response);
  }

  Future<List<Map<String, dynamic>>> _getCollection(
    String resource, {
    DateTime? since,
  }) async {
    var pageUrl = baseUrl.resolve('/api/$resource?itemsPerPage=100');
    final visitedPages = <Uri>{};
    final entries = <Map<String, dynamic>>[];

    while (visitedPages.add(pageUrl)) {
      final response = await _request(
        _client.get(pageUrl, headers: _headers()),
      );
      _ensureSuccess(response);

      final body = jsonDecode(response.body);
      final members = _readMembers(resource, body);
      var hasOlderMeasurements = false;
      for (final entry in members) {
        final measuredAt = DateTime.tryParse('${entry['measuredAt'] ?? ''}');
        if (since != null && measuredAt != null && measuredAt.isBefore(since)) {
          hasOlderMeasurements = true;
        } else {
          entries.add(entry);
        }
      }

      if (members.isEmpty || hasOlderMeasurements || body is! Map) break;
      final next = _readNextPage(body);
      if (next == null) break;
      final nextUrl = pageUrl.resolve(next);
      if (nextUrl.scheme != baseUrl.scheme ||
          nextUrl.host != baseUrl.host ||
          nextUrl.port != baseUrl.port) {
        throw FormatException('Unexpected page URL for $resource collection.');
      }
      pageUrl = nextUrl;
    }

    return entries;
  }

  List<Map<String, dynamic>> _readMembers(String resource, Object? body) {
    if (body is List) return body.cast<Map<String, dynamic>>();
    if (body is Map<String, dynamic>) {
      final members = body['hydra:member'] ?? body['member'] ?? body['items'];
      if (members is List) return members.cast<Map<String, dynamic>>();
    }
    throw FormatException('Unexpected $resource collection response.');
  }

  String? _readNextPage(Map<dynamic, dynamic> body) {
    final view = body['view'] ?? body['hydra:view'];
    if (view is! Map) return null;
    final next = view['next'] ?? view['hydra:next'];
    return next is String ? next : null;
  }

  Future<http.Response> _request(Future<http.Response> request) async {
    try {
      final response = await request.timeout(timeout);
      if (response.statusCode == 401) {
        if (onUnauthorized != null) unawaited(onUnauthorized!());
      }
      return response;
    } on TimeoutException {
      throw const GreenhouseApiException(
        'The server took too long to respond. Try again.',
      );
    } on SocketException {
      throw const GreenhouseApiException(
        'Could not connect to the server. Check your network and API address.',
      );
    } on http.ClientException {
      throw const GreenhouseApiException(
        'Could not connect to the server. Check your network and API address.',
      );
    }
  }

  Map<String, String> _headers({bool contentType = false}) => {
    'Accept': 'application/ld+json, application/json',
    if (contentType) 'Content-Type': 'application/ld+json',
    if (accessToken != null) 'Authorization': 'Bearer $accessToken',
  };

  void _ensureSuccess(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GreenhouseApiException(
        'Backend request failed (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
  }
}

class GreenhouseApiException implements Exception {
  const GreenhouseApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
