import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'features/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();
  runApp(const ScanMyBodyApp());
}

class ScanMyBodyApp extends StatelessWidget {
  const ScanMyBodyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final isDark = AppSettings.instance.isDarkMode;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
          child: MaterialApp(
            title: 'ScanMyBody',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            home: const LoginScreen(),
          ),
        );
      },
    );
  }
}
