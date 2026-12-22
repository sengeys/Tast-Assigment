// ចំណុចចាប់ផ្តើមនៃ App
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_assignment/firebase_options.dart';
import 'data/db.dart';
import 'core/access_control.dart';
import 'core/app_theme.dart';
import 'screens/notification_inbox_screen.dart';
import 'screens/sign_in_screen.dart';
import 'screens/viewer_assignments_screen.dart';
import 'services/notification_service.dart';
import 'services/onesignal_service.dart';
import 'state/app_language_state.dart';
import 'state/app_state.dart';
import 'screens/home_screen.dart';
import 'widgets/app_button.dart';
import 'widgets/onesignal_verification_prompt.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await OneSignalService.instance.initialize();
  FirebaseFirestore.instance.settings =
      const Settings(persistenceEnabled: true);

  await NotificationService.instance.initialize(
    onNotificationTap: () {
      appNavigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => const NotificationInboxScreen(),
        ),
      );
    },
  );

  final themeSeed = await AppState.loadThemeSeed();
  runApp(FirebaseAuthGate(themeSeed: themeSeed));
}

class FirebaseAuthGate extends StatelessWidget {
  const FirebaseAuthGate({required this.themeSeed, super.key});
  final Color themeSeed;

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.auth(themeSeed);

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MaterialApp(
            theme: theme,
            debugShowCheckedModeBanner: false,
            home: OneSignalVerificationPrompt(
              child: Scaffold(
                body: Center(
                  child: Text('Firebase Auth error: ${snapshot.error}'),
                ),
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return MaterialApp(
            theme: theme,
            debugShowCheckedModeBanner: false,
            home: const OneSignalVerificationPrompt(
              child: Scaffold(body: Center(child: CircularProgressIndicator())),
            ),
          );
        }
        final user = snapshot.data;
        return FutureBuilder<Color>(
          future: AppState.loadThemeSeed(),
          builder: (context, themeSnapshot) {
            if (themeSnapshot.hasError) {
              return MaterialApp(
                theme: theme,
                debugShowCheckedModeBanner: false,
                home: OneSignalVerificationPrompt(
                  child: Scaffold(
                    body: Center(
                      child: Text(
                        'មិនអាចអានពណ៌ Theme បានទេ៖ ${themeSnapshot.error}',
                      ),
                    ),
                  ),
                ),
              );
            }
            if (!themeSnapshot.hasData) {
              return MaterialApp(
                theme: theme,
                debugShowCheckedModeBanner: false,
                home: const OneSignalVerificationPrompt(
                  child: Scaffold(
                    backgroundColor: Colors.white,
                    body: Center(
                      child: CircularProgressIndicator(color: Colors.grey),
                    ),
                  ),
                ),
              );
            }

            final currentThemeSeed = themeSnapshot.data!;
            if (user == null) {
              return MaterialApp(
                theme: AppTheme.auth(currentThemeSeed),
                debugShowCheckedModeBanner: false,
                home: const OneSignalVerificationPrompt(
                  child: SignInScreen(),
                ),
              );
            }
            return _AuthenticatedApp(
              user: user,
              themeSeed: currentThemeSeed,
            );
          },
        );
      },
    );
  }
}

class _AuthenticatedApp extends StatefulWidget {
  const _AuthenticatedApp({required this.user, required this.themeSeed});

  final User user;
  final Color themeSeed;

  @override
  State<_AuthenticatedApp> createState() => _AuthenticatedAppState();
}

class _AuthenticatedAppState extends State<_AuthenticatedApp> {
  late Future<void> _initialization;
  AppAuthorization? _authorization;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _authorizationSubscription;

  @override
  void initState() {
    super.initState();
    _initialization = _initialize();
  }

  Future<void> _initialize() async {
    await _authorizationSubscription?.cancel();
    _authorization = await Db.initializeForUser(widget.user.uid);
    _authorizationSubscription = FirebaseFirestore.instance
        .collection('authorized_users')
        .doc(widget.user.uid)
        .snapshots()
        .listen(
      (snapshot) {
        if (!mounted) return;
        final data = snapshot.data();
        final authorization = _authorization;
        if (authorization == null ||
            data?['enabled'] != true ||
            data?['role'] != authorization.role.value ||
            data?['staffId'] != authorization.staffId) {
          unawaited(FirebaseAuth.instance.signOut());
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stackTrace),
        );
      },
    );
    if (_authorization!.role == AppRole.owner ||
        _authorization!.role == AppRole.admin) {
      await NotificationService.instance.rescheduleAll();
    }
  }

  @override
  void dispose() {
    _authorizationSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MaterialApp(
            theme: AppTheme.auth(widget.themeSeed),
            debugShowCheckedModeBanner: false,
            home: OneSignalVerificationPrompt(
              child: Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'មិនអាចរៀបចំទិន្នន័យ Firebase បានទេ៖\n${snapshot.error}',
                        ),
                        const SizedBox(height: 16),
                        AppButton(
                          onPressed: () => setState(() {
                            _initialization = _initialize();
                          }),
                          child: const Text('ព្យាយាមម្ដងទៀត'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return MaterialApp(
            theme: AppTheme.auth(widget.themeSeed),
            debugShowCheckedModeBanner: false,
            home: const OneSignalVerificationPrompt(
              child: Scaffold(body: Center(child: CircularProgressIndicator())),
            ),
          );
        }
        final authorization = _authorization!;
        return MultiProvider(
          providers: [
            ChangeNotifierProvider<AppLanguageState>(
              create: (_) => AppLanguageState(userId: widget.user.uid)..load(),
            ),
            ChangeNotifierProvider<AppState>(
              create: (_) {
                final state = AppState(
                  initialThemeSeed: widget.themeSeed,
                  authorization: authorization,
                );
                if (authorization.role != AppRole.viewer) state.load();
                return state;
              },
            ),
          ],
          child: authorization.role == AppRole.viewer
              ? const _ViewerApp()
              : const TaskApp(),
        );
      },
    );
  }
}

class _ViewerApp extends StatelessWidget {
  const _ViewerApp();

  @override
  Widget build(BuildContext context) => Consumer2<AppState, AppLanguageState>(
        builder: (context, state, languageState, _) => MaterialApp(
          navigatorKey: appNavigatorKey,
          theme: AppTheme.app(state.themeSeed),
          locale: Locale(languageState.language.code),
          supportedLocales: const [Locale('en'), Locale('km')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          home: const OneSignalVerificationPrompt(
            requestPermissionOnMount: true,
            child: ViewerAssignmentsScreen(),
          ),
        ),
      );
}

class TaskApp extends StatefulWidget {
  const TaskApp({super.key});

  @override
  State<TaskApp> createState() => _TaskAppState();
}

class _TaskAppState extends State<TaskApp> {
  StreamSubscription<Object>? _writeErrorSubscription;
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _writeErrorSubscription = Db.writeErrors.listen((error) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('Firebase write error: $error')),
      );
    });
  }

  @override
  void dispose() {
    _writeErrorSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final languageState = context.watch<AppLanguageState>();
    return MaterialApp(
      scaffoldMessengerKey: _messengerKey,
      navigatorKey: appNavigatorKey,
      title: 'កម្មវិធីចាត់ព្រះសង្ឃទៅបុណ្យ',
      locale: Locale(languageState.language.code),
      supportedLocales: const [Locale('en'), Locale('km')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.app(appState.themeSeed),
      home: const OneSignalVerificationPrompt(
        requestPermissionOnMount: true,
        child: HomeScreen(),
      ),
    );
  }
}
