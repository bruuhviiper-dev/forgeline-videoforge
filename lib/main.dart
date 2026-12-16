import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'core/common/app_state.dart';
import 'core/billing/purchase_service.dart';
import 'core/theme/app_theme.dart';
import 'navigation/app_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState();
  await appState.init();
  runApp(VideoForgeApp(appState: appState));
}

class VideoForgeApp extends StatefulWidget {
  final AppState appState;
  const VideoForgeApp({super.key, required this.appState});

  @override
  State<VideoForgeApp> createState() => _VideoForgeAppState();
}

class _VideoForgeAppState extends State<VideoForgeApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = AppRouter.build(widget.appState);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.appState),
        ChangeNotifierProvider(create: (_) => PurchaseService()..init()),
      ],
      child: Consumer<AppState>(
        builder: (_, state, __) => MaterialApp.router(
          title: 'VideoForge',
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: state.themeMode,
          routerConfig: _router,
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
  }
}
