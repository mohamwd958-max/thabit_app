import 'dart:async';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Local notifications carrying the Thabit mark (white silhouette in the status bar, cream accent).
/// Real push from the server needs a Firebase project; this is the same look, fired from the device.
class Notify {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    try {
      await _p.initialize(const InitializationSettings(android: AndroidInitializationSettings('ic_stat_thabit')));
      final a = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await a?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {}
  }


  static Future<void> voice({String from = 'Mohamed Fedawy', String length = '0:23'}) async {
    if (!_ready) return;
    final mic = ByteArrayAndroidBitmap((await rootBundle.load('assets/mic_note.png')).buffer.asUint8List());
    final person = Person(name: from, important: true);
    await _p.show(
      101,
      from,
      'Voice message · $length',
      NotificationDetails(
        android: AndroidNotificationDetails(
          'thabit_voice',
          'Voice messages',
          channelDescription: 'Voice messages from your trainer',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
          largeIcon: mic,
          styleInformation: MessagingStyleInformation(Person(name: 'You'), messages: [Message('Voice message · $length', DateTime.now(), person)]),
        ),
      ),
    );
  }

  static Future<void> feed({String title = 'Thabit · Update', String body = 'New session notes are ready. Open Compass to see what to review before the next session.'}) async {
    if (!_ready) return;
    await _p.show(
      102,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'thabit_feed',
          'Updates',
          channelDescription: 'Updates and announcements',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          styleInformation: BigTextStyleInformation(body, contentTitle: title, summaryText: 'Updates'),
        ),
      ),
    );
  }

  /// A generic heads-up (new message / new update). Same look as the others.
  static Future<void> msg(String title, String body, {int id = 103, String channel = 'thabit_msgs', String channelName = 'Messages'}) async {
    if (!_ready) return;
    await _p.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
          styleInformation: BigTextStyleInformation(body, contentTitle: title),
        ),
      ),
    );
  }
}
