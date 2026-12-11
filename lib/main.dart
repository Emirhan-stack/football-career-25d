import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/storage/storage_service.dart';
import 'core/theme/app_theme.dart';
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
  final storage = SharedPreferencesStorageService();

  runApp(
    FootballCareerApp(
      repository: repository,
      storage: storage,
    ),
  );
}

class FootballCareerApp extends StatelessWidget {
  final ClubRepository repository;
  final StorageService storage;

  const FootballCareerApp({
    super.key,
    required this.repository,
    required this.storage,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Football Career 2.5D',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      home: MainMenuScreen(
        repository: repository,
        storage: storage,
      ),
    );
  }
}
