import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/repositories/club_repository.dart';
import 'presentation/screens/main_menu/main_menu_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final repository = ClubRepository(
    assetLoader: (path) => rootBundle.loadString(path),
  );

  runApp(FootballCareerApp(repository: repository));
}

class FootballCareerApp extends StatelessWidget {
  final ClubRepository repository;

  const FootballCareerApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Football Career 2.5D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF2E7D32),
        useMaterial3: true,
      ),
      home: MainMenuScreen(repository: repository),
    );
  }
}
