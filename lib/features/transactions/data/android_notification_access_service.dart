import 'dart:io';

import 'package:flutter/services.dart';
import 'package:expensesapp/features/transactions/domain/notification_detection_interfaces.dart';

class AndroidNotificationAccessService implements NotificationAccessService {
  static const _channel =
      MethodChannel('com.example.expensesapp/notification_access');

  @override
  Future<NotificationAccessStatus> getStatus() async {
    if (!Platform.isAndroid) {
      return NotificationAccessStatus.unavailable;
    }
    try {
      final granted =
          await _channel.invokeMethod<bool>('isNotificationAccessGranted');
      return (granted ?? false)
          ? NotificationAccessStatus.granted
          : NotificationAccessStatus.denied;
    } on PlatformException {
      return NotificationAccessStatus.notConfigured;
    }
  }

  @override
  Future<void> openSystemSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openNotificationAccessSettings');
  }
}
