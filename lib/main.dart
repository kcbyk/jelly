import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/constants.dart';
import 'core/theme.dart';
import 'features/editor/editor_state.dart';
import 'features/editor/song_search_controller.dart';
import 'features/editor/studio_screen.dart';
import 'services/ai_jelly_service.dart';
import 'services/itunes_service.dart';
import 'services/lyrics_service.dart';
import 'shaders/jelly_shader_loader.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.background,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  final program = await JellyShaderLoader.load();
  runApp(JellyDropApp(program: program));
}

class JellyDropApp extends StatelessWidget {
  const JellyDropApp({super.key, required this.program});

  final ui.FragmentProgram program;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ui.FragmentProgram>.value(value: program),
        Provider<ITunesService>(create: (_) => ITunesService(), dispose: (_, s) => s.dispose()),
        Provider<LyricsService>(create: (_) => LyricsService(), dispose: (_, s) => s.dispose()),
        Provider<AiJellyService>(create: (_) => AiJellyService.fromEnvironment()),
        ChangeNotifierProvider<EditorState>(create: (_) => EditorState()),
        ChangeNotifierProvider<SongSearchController>(
          create: (ctx) => SongSearchController(ctx.read<ITunesService>()),
        ),
      ],
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: buildJellyTheme(),
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const StudioScreen(),
      ),
    );
  }
}
