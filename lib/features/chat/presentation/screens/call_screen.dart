import 'package:flutter/material.dart';
import 'package:zego_uikit_prebuilt_call/zego_uikit_prebuilt_call.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CallScreen extends StatelessWidget {
  final String callID;
  final bool isVideoCall;

  const CallScreen({
    super.key,
    required this.callID,
    required this.isVideoCall,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final userID = user?.uid ?? 'unknown';
    final userName = user?.displayName ?? user?.email?.split('@')[0] ?? 'User';

    // DUMMY ZegoCloud AppID và AppSign (Bạn cần thay bằng mã thật từ ZegoCloud Console)
    const int appID = 123456789; // Thay bằng AppID của bạn
    const String appSign = "1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef"; // Thay bằng AppSign của bạn

    return SafeArea(
      child: ZegoUIKitPrebuiltCall(
        appID: appID,
        appSign: appSign,
        userID: userID,
        userName: userName,
        callID: callID,
        config: isVideoCall 
            ? ZegoUIKitPrebuiltCallConfig.groupVideoCall()
            : ZegoUIKitPrebuiltCallConfig.groupVoiceCall(),
      ),
    );
  }
}
