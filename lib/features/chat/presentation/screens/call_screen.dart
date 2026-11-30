import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:zego_uikit_prebuilt_call/zego_uikit_prebuilt_call.dart';

class CallScreen extends StatelessWidget {
  final String callID;
  final bool isVideoCall;
  final bool isGroup;

  const CallScreen({
    super.key,
    required this.callID,
    required this.isVideoCall,
    this.isGroup = false,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final userID = user?.uid ?? 'unknown';
    final userName = (user?.displayName?.isNotEmpty == true)
        ? user!.displayName!
        : (user?.email?.split('@').first ?? 'User');

    final int appID = int.tryParse((dotenv.env['ZEGO_APP_ID'] ?? '').trim()) ?? 0;
    final String appSign = (dotenv.env['ZEGO_APP_SIGN'] ?? '').trim();

    if (appID <= 0 || appSign.isEmpty) {
      final colorScheme = Theme.of(context).colorScheme;
      return Scaffold(
        appBar: AppBar(title: const Text('Cuộc gọi')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.videocam_off_rounded, size: 64, color: colorScheme.primary),
                const Gap(16),
                Text(
                  'Chưa cấu hình ZegoCloud',
                  style: GoogleFonts.nunito(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const Gap(8),
                Text(
                  'Vui lòng thêm ZEGO_APP_ID và ZEGO_APP_SIGN vào file .env để sử dụng tính năng gọi thoại / video.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant),
                ),
                const Gap(24),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Quay lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final config = isGroup
        ? (isVideoCall
            ? ZegoUIKitPrebuiltCallConfig.groupVideoCall()
            : ZegoUIKitPrebuiltCallConfig.groupVoiceCall())
        : (isVideoCall
            ? ZegoUIKitPrebuiltCallConfig.oneOnOneVideoCall()
            : ZegoUIKitPrebuiltCallConfig.oneOnOneVoiceCall());

    return SafeArea(
      child: ZegoUIKitPrebuiltCall(
        appID: appID,
        appSign: appSign,
        userID: userID,
        userName: userName,
        callID: callID,
        config: config,
      ),
    );
  }
}
