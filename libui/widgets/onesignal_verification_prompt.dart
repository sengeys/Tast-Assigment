import 'package:material_ui/material_ui.dart';

import '../services/onesignal_service.dart';

class OneSignalVerificationPrompt extends StatefulWidget {
  const OneSignalVerificationPrompt({
    required this.child,
    this.requestPermissionOnMount = false,
    super.key,
  });

  final Widget child;
  final bool requestPermissionOnMount;

  @override
  State<OneSignalVerificationPrompt> createState() =>
      _OneSignalVerificationPromptState();
}

class _OneSignalVerificationPromptState
    extends State<OneSignalVerificationPrompt> {
  final OneSignalService _oneSignal = OneSignalService.instance;

  @override
  void initState() {
    super.initState();
    if (widget.requestPermissionOnMount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_oneSignal.claimPushPermissionRequest()) return;
        _requestPermission();
      });
    }
  }

  Future<void> _requestPermission() async {
    try {
      await _oneSignal.requestPushPermission();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'OneSignal push permission',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
