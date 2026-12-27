import 'dart:async';
import 'package:flutter/services.dart';

class CompletedCallEvent {
  final int leadId;
  final String leadName;
  final String phone;
  final String audioPath;
  final int durationSeconds;

  CompletedCallEvent({
    required this.leadId,
    required this.leadName,
    required this.phone,
    required this.audioPath,
    required this.durationSeconds,
  });
}

class CallBridge {
  static final CallBridge instance = CallBridge._();
  static const _channel = MethodChannel('com.niresh.sales_crm/call');

  final _callEndedController = StreamController<CompletedCallEvent>.broadcast();
  Stream<CompletedCallEvent> get onCallEnded => _callEndedController.stream;

  bool _initialized = false;

  CallBridge._();

  void init() {
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onCallCompleted') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        _callEndedController.add(
          CompletedCallEvent(
            leadId: (args['leadId'] as num?)?.toInt() ?? 0,
            leadName: (args['leadName'] as String?) ?? '',
            phone: (args['phone'] as String?) ?? '',
            audioPath: (args['audioPath'] as String?) ?? '',
            durationSeconds: (args['durationSeconds'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    });
  }

  Future<void> startDirectCallAndRecord({
    required int leadId,
    required String leadName,
    required String phone,
    String audioMode = 'raw_boost',
  }) async {
    await _channel.invokeMethod('startDirectCallAndRecord', {
      'leadId': leadId,
      'leadName': leadName,
      'phone': phone,
      'audioMode': audioMode,
    });
  }

  Future<bool> isAccessibilityEnabled() async {
    final res = await _channel.invokeMethod<bool>('isAccessibilityEnabled');
    return res ?? false;
  }

  Future<void> openAccessibilitySettings() async {
    await _channel.invokeMethod('openAccessibilitySettings');
  }

  Future<bool> hasOverlayPermission() async {
    final res = await _channel.invokeMethod<bool>('hasOverlayPermission');
    return res ?? false;
  }

  Future<void> requestOverlayPermission() async {
    await _channel.invokeMethod('requestOverlayPermission');
  }

  Future<bool> hasStoragePermission() async {
    final res = await _channel.invokeMethod<bool>('hasStoragePermission');
    return res ?? false;
  }

  Future<void> requestStoragePermission() async {
    await _channel.invokeMethod('requestStoragePermission');
  }
}
