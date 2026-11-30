import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class PushNotificationService {
  static final PushNotificationService _instance = PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotif = FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  int _notificationCounter = 0;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tasksSub;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;

  Future<void> initNotifications() async {
    if (_initialized) return;
    _initialized = true;

    const AndroidInitializationSettings initSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings initSettingsDarwin = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: initSettingsAndroid,
      iOS: initSettingsDarwin,
      macOS: initSettingsDarwin,
    );

    try {
      await _localNotif.initialize(settings: initSettings);

      await _localNotif
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      // Xin quyền FCM và hiển thị thông báo foreground
      await _messaging.requestPermission(alert: true, badge: true, sound: true);
    } catch (e) {
      debugPrint('Error initializing notifications: $e');
    }

    _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        _showNotification(
          title: notification.title ?? 'TeamSync',
          body: notification.body ?? '',
        );
      }
    });

    // Tự động đăng ký / hủy listener theo trạng thái đăng nhập
    _authSub = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _onUserSignedIn(user.uid);
      } else {
        _onUserSignedOut();
      }
    });

    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      _onUserSignedIn(currentUser.uid);
    }
  }

  Future<void> _onUserSignedIn(String myUid) async {
    await _saveFcmToken(myUid);
    _listenToNewTasks(myUid);
  }

  void _onUserSignedOut() {
    _tasksSub?.cancel();
    _tasksSub = null;
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
  }

  Future<void> _saveFcmToken(String myUid) async {
    try {
      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _firestore.collection('users').doc(myUid).set(
          {'fcmToken': token},
          SetOptions(merge: true),
        );
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = _messaging.onTokenRefresh.listen((newToken) async {
        final uid = _auth.currentUser?.uid;
        if (uid != null && newToken.isNotEmpty) {
          try {
            await _firestore.collection('users').doc(uid).set(
              {'fcmToken': newToken},
              SetOptions(merge: true),
            );
          } catch (e) {
            debugPrint('Error refreshing FCM token: $e');
          }
        }
      });
    } catch (e) {
      debugPrint('Error saving FCM token: $e');
    }
  }

  Future<void> clearFcmToken() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _firestore.collection('users').doc(uid).set(
        {'fcmToken': FieldValue.delete()},
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Error clearing FCM token: $e');
    }
  }

  void _listenToNewTasks(String myUid) {
    _tasksSub?.cancel();
    bool isFirstSnapshot = true;

    _tasksSub = _firestore
        .collection('tasks')
        .where('assigneeIds', arrayContains: myUid)
        .snapshots()
        .listen(
      (snapshot) {
        if (isFirstSnapshot) {
          isFirstSnapshot = false;
          return;
        }

        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final taskData = change.doc.data();
            if (taskData == null) continue;

            final rawCreatedAt = taskData['createdAt'];
            final DateTime? createdAt =
                rawCreatedAt is Timestamp ? rawCreatedAt.toDate() : null;

            final isRecent = createdAt == null ||
                DateTime.now().difference(createdAt).inMinutes < 2;

            if (isRecent) {
              final title = (taskData['title'] ?? 'Công việc mới').toString();
              _showNotification(
                title: 'Có công việc mới! 📋',
                body: 'Bạn vừa được giao task: "$title"',
              );
            }
          }
        }
      },
      onError: (e) => debugPrint('Error listening to tasks notifications: $e'),
    );
  }

  Future<void> _showNotification({required String title, required String body}) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'teamsync_channel',
      'TeamSync Notifications',
      channelDescription: 'Thông báo công việc và tin nhắn',
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      playSound: true,
      enableVibration: true,
    );
    const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails();
    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    _notificationCounter = (_notificationCounter + 1) % 100000;
    final id = (DateTime.now().millisecondsSinceEpoch % 100000) + _notificationCounter;

    await _localNotif.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: platformDetails,
    );
  }

  void dispose() {
    _initialized = false;
    _authSub?.cancel();
    _tasksSub?.cancel();
    _tokenRefreshSub?.cancel();
    _onMessageSub?.cancel();
    _authSub = null;
    _tasksSub = null;
    _tokenRefreshSub = null;
    _onMessageSub = null;
  }
}
