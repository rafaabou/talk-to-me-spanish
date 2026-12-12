import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audio_service/audio_service.dart';
import 'screens/main_shell.dart';
import 'screens/flashcard_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/app_state.dart';
import 'services/playlist_audio_controller.dart';
import 'services/playlist_audio_handler.dart';
import 'services/progress_service.dart';
import 'services/ui_text.dart';

/// Bump when the bundled audio changes.
// shortcut: a clip interrupted mid-write stays stale until the next bump;
// clear the app cache manually if that ever happens.
const _audioCacheVersion = '1.10.11';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // just_audio copies each asset to a cache file and only writes it when the
  // file is missing, so a clip that was broken in an older build kept playing
  // the stale copy after an update. Clearing re-extracts from the APK, but
  // doing it on every launch deleted the extracted copies and slowed the first
  // play after each start, so it runs once per version instead.
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getString('audio_cache_version') != _audioCacheVersion) {
    try {
      await AudioPlayer.clearAssetCache();
      await prefs.setString('audio_cache_version', _audioCacheVersion);
    } catch (_) {
      // The cache directory does not exist until something has played once.
    }
  }
  // Background playback with the screen off (media notification + lock
  // screen controls). Unsupported platforms (desktop/web) just skip it.
  try {
    await AudioService.init(
      builder: () => PlaylistAudioHandler(PlaylistAudioController.instance),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.rafaabou.eszero_hero.audio',
        androidNotificationChannelName: 'Audio playback',
        androidStopForegroundOnPause: false,
      ),
    );
  } catch (_) {
    // Playback still works in-app without the media session.
  }
  runApp(const EszeroApp());
}

class EszeroApp extends StatelessWidget {
  const EszeroApp({super.key});

  /// Material's default type scale is tuned for dense desktop UIs: the smallest
  /// labels are 11sp and body text 14sp with no extra leading, which is hard to
  /// read on a phone. This raises the small end, adds line height, and pins
  /// explicit colours so body text keeps at least a 4.5:1 contrast ratio.
  static ThemeData _theme({
    required Color seed,
    required Brightness brightness,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final base = Typography.material2021(platform: TargetPlatform.android).white
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        // A caller-supplied textTheme replaces the typography defaults instead
        // of inheriting ThemeData.fontFamily, so the family has to be baked
        // into every style; otherwise IPA falls back to the platform font and
        // renders as empty boxes.
        .apply(
          fontFamily: 'NotoSans',
          fontFamilyFallback: const ['NotoSansArabic'],
        );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      // Noto Sans covers Latin and the full IPA Extensions block, which the
      // previous default font left as empty boxes; Noto Sans Arabic has much
      // firmer strokes than the Naskh face it replaces.
      fontFamily: 'NotoSans',
      fontFamilyFallback: const ['NotoSansArabic'],
      textTheme: base.copyWith(
        labelSmall: base.labelSmall?.copyWith(
          fontSize: 12.5,
          height: 1.3,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
        labelMedium: base.labelMedium?.copyWith(
          fontSize: 13,
          height: 1.3,
          fontWeight: FontWeight.w500,
        ),
        labelLarge: base.labelLarge?.copyWith(
          fontSize: 15,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ),
        bodySmall: base.bodySmall?.copyWith(
          fontSize: 13.5,
          height: 1.4,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
        bodyMedium: base.bodyMedium?.copyWith(
          fontSize: 15.5,
          height: 1.4,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        bodyLarge: base.bodyLarge?.copyWith(
          fontSize: 18,
          height: 1.35,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: base.titleMedium?.copyWith(
          fontSize: 20,
          height: 1.3,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: base.titleLarge?.copyWith(
          fontSize: 22,
          height: 1.3,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: Consumer<AppState>(
        builder: (context, state, _) {
          return MaterialApp(
            title: 'Talk To Me Spanish By Mohamed Rafaa Tounekti',
            debugShowCheckedModeBanner: false,
            locale: Locale(state.lang),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('en'),
              Locale('ar'),
              Locale('pt'),
              Locale('es'),
            ],
            theme: _theme(
              seed: const Color(0xFF008000),
              brightness: Brightness.light,
            ),
            darkTheme: _theme(
              seed: const Color(0xFF00C853),
              brightness: Brightness.dark,
            ),
            themeMode: state.themeMode,
            builder: (context, child) {
              final baseScale = MediaQuery.of(context).textScaler.scale(1.0);
              return Directionality(
                textDirection:
                    state.isRtl ? TextDirection.rtl : TextDirection.ltr,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(baseScale * state.zoom),
                  ),
                  child: _ZoomPinchHandler(
                    initialZoom: state.zoom,
                    onZoomEnd: (zoom) => state.setZoom(zoom),
                    child: child!,
                  ),
                ),
              );
            },
            home: const _AppRoot(),
          );
        },
      ),
    );
  }
}

class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  /// Loaded once: a new future on every AppState change re-read storage.
  late final Future<bool> _onboardingDone;

  static const MethodChannel _channel = MethodChannel(
    'com.rafaabou.eszero_hero/widget',
  );

  @override
  void initState() {
    _onboardingDone = ProgressService.instance.getOnboardingDone();
    super.initState();
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'navigateToFlashcards':
        if (mounted) {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const FlashcardScreen()));
        }
        break;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        return FutureBuilder<bool>(
          // Cached in initState: rebuilding this future on every AppState
          // change (speed, text size, theme) re-read storage each time.
          future: _onboardingDone,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      uiText(
                        state.lang,
                        ar: 'تعذر تحميل حالة التطبيق. أعد تشغيل التطبيق.',
                        pt:
                            'Não foi possível carregar o app. Reinicie o aplicativo.',
                        other: 'Could not load the app. Please restart it.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.data == true) {
              return const MainShell();
            }
            return const OnboardingScreen();
          },
        );
      },
    );
  }
}

class _ZoomPinchHandler extends StatefulWidget {
  final double initialZoom;
  final ValueChanged<double> onZoomEnd;
  final Widget child;
  const _ZoomPinchHandler({
    required this.initialZoom,
    required this.onZoomEnd,
    required this.child,
  });

  @override
  State<_ZoomPinchHandler> createState() => _ZoomPinchHandlerState();
}

class _ZoomPinchHandlerState extends State<_ZoomPinchHandler> {
  final Map<int, Offset> _pointers = {};
  double _startZoom = 1.0;
  double _startDist = 0.0;
  double _liveZoom = 0.0;

  void _onPointerDown(PointerDownEvent e) {
    if (_pointers.length >= 2) return;
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _startZoom = widget.initialZoom;
      _startDist = _distanceBetween();
      _liveZoom = _startZoom;
    }
  }

  double _distanceBetween() {
    final pts = _pointers.values.toList();
    return (pts[0] - pts[1]).distance;
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2 && _startDist > 0) {
      final target = (_startZoom * (_distanceBetween() / _startDist)).clamp(
        0.8,
        2.0,
      );
      if ((target - _liveZoom).abs() > 0.001) {
        setState(() => _liveZoom = target);
      }
    }
  }

  void _onPointerUp(PointerUpEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2 && _liveZoom != 0.0) {
      final finalZoom = _liveZoom;
      setState(() => _liveZoom = 0.0);
      if ((finalZoom - _startZoom).abs() > 0.001) {
        widget.onZoomEnd(finalZoom);
      }
    }
  }

  void _onPointerCancel(PointerCancelEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2 && _liveZoom != 0.0) {
      setState(() => _liveZoom = 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = _liveZoom == 0.0 ? 1.0 : _liveZoom / _startZoom;
    Widget child = widget.child;
    if (scale != 1.0) {
      child = Transform.scale(scale: scale, child: child);
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: child,
    );
  }
}
