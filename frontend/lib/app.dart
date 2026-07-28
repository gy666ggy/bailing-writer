import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'pages/bookshelf_page.dart';
import 'pages/chapter_edit_page.dart';
import 'pages/ideas_page.dart';
import 'pages/outline_page.dart';
import 'pages/setup_page.dart';
import 'pages/settings_page.dart';
import 'pages/stats_page.dart';
import 'pages/book_detail_page.dart';
import 'store/app_state.dart';
import 'theme.dart';

class BailingApp extends StatelessWidget {
  const BailingApp({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final themeMode = _parseThemeMode(app.config.themeMode);

    return MaterialApp(
      title: '百灵写作',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: app.initialized
          ? (app.isConfigured ? const BookshelfPage() : const SetupPage())
          : const _Splash(),
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/setup':
            return MaterialPageRoute(builder: (_) => const SetupPage());
          case '/bookshelf':
            return MaterialPageRoute(builder: (_) => const BookshelfPage());
          case '/ideas':
            return MaterialPageRoute(builder: (_) => const IdeasPage());
          case '/settings':
            return MaterialPageRoute(builder: (_) => const SettingsPage());
          case '/stats':
            return MaterialPageRoute(builder: (_) => const StatsPage());
        }
        // /book/:id
        if (settings.name?.startsWith('/book/') ?? false) {
          final id = settings.name!.substring('/book/'.length);
          return MaterialPageRoute(builder: (_) => BookDetailPage(bookId: id));
        }
        if (settings.name?.startsWith('/chapter/') ?? false) {
          final id = settings.name!.substring('/chapter/'.length);
          return MaterialPageRoute(builder: (_) => ChapterEditPage(chapterId: id));
        }
        if (settings.name?.startsWith('/outline/') ?? false) {
          final id = settings.name!.substring('/outline/'.length);
          return MaterialPageRoute(builder: (_) => OutlinePage(bookId: id));
        }
        return null;
      },
    );
  }

  ThemeMode _parseThemeMode(String m) {
    switch (m) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
