import 'dart:io' show Platform;

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/SettingProvider.dart';
import 'package:zing/Service/StoreProvider.dart';
import 'dart:async';

import 'package:zing/Cart/CartProvider.dart';
import 'package:zing/config/env.dart';
import 'package:zing/config/maps_loader.dart';
import 'package:zing/config/web_url.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zing/Service/AdvertisementProvider.dart';
import 'package:zing/Service/RecommendationProvider.dart';
import 'package:zing/Service/ChatProvider.dart';
import 'package:zing/Service/NotificationProvider.dart';
import 'package:zing/Service/OfferProvider.dart';
import 'package:zing/Service/OrderProvider.dart';
import 'package:zing/Service/PushService.dart';
import 'package:zing/Service/ThemeProvider.dart';
import 'package:zing/Widgets/Shared/zing_motion.dart';
import 'package:zing/v2/auth/auth_screens.dart';
import 'package:zing/v2/auth/email_link.dart';
import 'package:zing/v2/web_frame.dart';
import 'package:zing/v2/customer/common.dart';
import 'package:zing/v2/customer/inbox.dart';
import 'package:zing/v2/customer/shell.dart';
import 'package:zing/v2/owner/access.dart';
import 'package:zing/v2/admin/shell.dart';
import 'package:zing/v2/admin/admin_data.dart';
import 'package:zing/v2/owner/owner_data.dart';

Future<void> requestPermissions() async {
  try {
    debugPrint('Requesting app permissions...');

    Map<Permission, PermissionStatus> statuses = await [
      Permission.notification,
      Permission.locationWhenInUse,
    ].request();

    if (statuses[Permission.notification] == PermissionStatus.denied) {
      debugPrint('Notification permission denied');
    } else if (statuses[Permission.notification] == PermissionStatus.permanentlyDenied) {
      debugPrint('Notification permission permanently denied');
    } else if (statuses[Permission.notification] == PermissionStatus.granted) {
      debugPrint('Notification permission granted');
    }

    if (statuses[Permission.locationWhenInUse] == PermissionStatus.denied) {
      debugPrint('Location permission denied');
    } else if (statuses[Permission.locationWhenInUse] == PermissionStatus.permanentlyDenied) {
      debugPrint('Location permission permanently denied');
    } else if (statuses[Permission.locationWhenInUse] == PermissionStatus.granted) {
      debugPrint('Location permission granted');
    } else if (statuses[Permission.locationWhenInUse] == PermissionStatus.limited) {
      debugPrint('Location permission limited (iOS 14+)');
    }
  } catch (e) {
    debugPrint('Error requesting permissions: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  if (!Env.hasSupabaseConfig) {
    throw StateError(
        'Supabase config missing. Run with --dart-define-from-file=.env');
  }
  // Read before Supabase uses (and clears) the parameters in the address.
  final emailLink = kIsWeb ? EmailLink.parse(Uri.base) : null;

  await Supabase.initialize(
    url: Env.supabaseUrl,
    anonKey: Env.supabasePublishableKey,
  );


  // Browsers ask for these when a screen needs them; asking here would hold
  // the page blank until the visitor answers.
  if (!kIsWeb) await requestPermissions();
  // A confirmed session needs no message: the visitor lands in the app signed in.
  final showEmailLink =
      emailLink != null && Supabase.instance.client.auth.currentSession == null;
  if (emailLink != null) clearAuthParams();

  await loadGoogleMaps(Env.googleMapsApiKey);

  // Phone push (no-op unless the FIREBASE_* values are in .env).
  await PushService.init();

  // First launch shows the onboarding once; afterwards go straight home.
  final prefs = await SharedPreferences.getInstance();
  final showOnboarding = !(prefs.getBool('onboarding_seen') ?? false);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => CustomUserProvider()..fetchUserDetails()),
        ChangeNotifierProvider(create: (_) => StoreProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()..fetchGlobalRegistrationAmount()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => OfferProvider()..fetchOffers()),
        ChangeNotifierProvider(create: (_) => AdvertisementProvider()..fetchAdvertisements()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => RecommendationProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()..startListening()),
        ChangeNotifierProvider.value(value: Wishlist.i..load()),
        // Pushed admin / owner detail screens read these too, so they live above the Navigator.
        ChangeNotifierProvider.value(value: AdminData.i),
        ChangeNotifierProvider.value(value: OwnerData.i),
        ChangeNotifierProvider.value(value: Here.i),
        // Owner and admin screens are pushed as separate routes, so their data must
        // be reachable from the root rather than from the start screens only.
        ChangeNotifierProvider.value(value: OwnerData.i),
        ChangeNotifierProvider.value(value: AdminData.i),
      ],
      child: Zing(
        showOnboarding: showOnboarding,
        emailLink: showEmailLink ? emailLink : null,
      ),
    ),
  );
}

final GlobalKey<NavigatorState> rootNavigator = GlobalKey<NavigatorState>();

class Zing extends StatefulWidget {
  final bool showOnboarding;

  /// Set when the site was opened from an email link that did not sign in.
  final EmailLink? emailLink;
  const Zing({super.key, this.showOnboarding = false, this.emailLink});

  @override
  State<Zing> createState() => _ZingState();
}

class _ZingState extends State<Zing> {
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    // The reset link in the email opens the app through the auth deep link.
    // Supabase then reports passwordRecovery, and we ask for a new password.
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.passwordRecovery) {
        void open() => rootNavigator.currentState
            ?.push(MaterialPageRoute(builder: (_) => const V2ResetPassword()));
        // On the web the event can arrive before the first frame.
        if (rootNavigator.currentState != null) {
          open();
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) => open());
        }
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    return MaterialApp(
      navigatorKey: rootNavigator,
      themeMode: themeProvider.themeMode,
      theme: themeProvider.lightTheme,
      darkTheme: themeProvider.darkTheme,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const ZingScrollBehavior(),
      builder: kIsWeb ? (_, child) => WebFrame(child: child!) : null,
      initialRoute: _startRoute,
      onGenerateInitialRoutes: (name) {
        final link = widget.emailLink;
        final page = _routes[name] ?? _routes[_startRoute]!;
        return [
          MaterialPageRoute(
            settings: RouteSettings(name: _routes.containsKey(name) ? name : _startRoute),
            builder: link == null ? page : (_) => EmailLinkScreen(link),
          ),
        ];
      },
      // A mistyped address on the web opens the app instead of a blank page.
      onUnknownRoute: (_) => MaterialPageRoute(builder: _routes[_startRoute]!),
      routes: _routes,
    );
  }

  String get _startRoute => widget.showOnboarding ? '/onboarding' : '/home';

  static final Map<String, WidgetBuilder> _routes = {
    '/auth': (_) => const AuthWrapper(),
    '/splash': (_) => const SplashScreen(),
    '/onboarding': (_) => const V2Onboarding(),
    '/login': (_) => const V2SignIn(),
    '/createAccount': (_) => const V2SignUpRole(),
    '/ownerStart': (_) => const V2OwnerStart(),
    '/home': (_) => const V2CustomerShell(),
    '/storeManagement': (_) => const V2OwnerStart(),
    '/adminPanel': (_) => const V2AdminShell(),
    '/favorites': (_) => const V2Favourites(),
    '/help': (_) => const V2Help(),
  };
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session =
            snapshot.data?.session ?? Supabase.instance.client.auth.currentSession;
        if (snapshot.connectionState == ConnectionState.waiting &&
            session == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return session == null ? const SplashScreen() : const V2CustomerShell();
      },
    );
  }
}

// Simplified Splash Screen — clean gradient, logo scale-in, text fade-in, minimal progress
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _progressController;

  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;
  late Animation<double> _textOpacity;
  late Animation<double> _progressValue;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _progressController = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    );

    _logoScale = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutBack),
    );

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: const Interval(0.0, 0.6, curve: Curves.easeIn)),
    );

    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: const Interval(0.4, 1.0, curve: Curves.easeIn)),
    );

    _progressValue = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _progressController, curve: Curves.easeInOut),
    );

    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _progressController.forward();
    });

    Future.delayed(const Duration(milliseconds: 3500), () {
      if (mounted) _navigateToNext();
    });
  }

  void _navigateToNext() {
    Navigator.of(context).pushReplacementNamed('/onboarding');
  }

  @override
  void dispose() {
    _logoController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              ZingColors.primaryDark,
              ZingColors.primary,
              ZingColors.primaryLight,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 3),

              // Logo with scale-in
              AnimatedBuilder(
                animation: _logoController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _logoScale.value,
                    child: Opacity(
                      opacity: _logoOpacity.value,
                      child: Container(
                        width: size.width * 0.35,
                        height: size.width * 0.35,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.95),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 20,
                              spreadRadius: 2,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/images/zing.png',
                          color: ZingColors.primaryDark,
                        ),
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 32),

              // Title text fade-in
              AnimatedBuilder(
                animation: _logoController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _textOpacity.value,
                    child: Column(
                      children: [
                        const Text(
                          'ZING',
                          style: TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 10,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'MARKETING MASTERY',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 4,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const Spacer(flex: 2),

              // Minimal progress bar
              AnimatedBuilder(
                animation: _progressController,
                builder: (context, child) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 60),
                    child: Column(
                      children: [
                        Container(
                          height: 4,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: _progressValue.value,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
