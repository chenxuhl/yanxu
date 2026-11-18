import 'package:go_router/go_router.dart';

import 'pages/home_page.dart';
import 'pages/reader_page.dart';
import 'pages/history_page.dart';
import 'pages/recordings_page.dart';
import 'pages/settings_page.dart';

final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, __) => const HomePage()),
    GoRoute(
      path: '/read/:id',
      builder: (_, s) => ReaderPage(materialId: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/history/:id',
      builder: (_, s) => HistoryPage(materialId: s.pathParameters['id']!),
    ),
    GoRoute(
        path: '/recordings', builder: (_, __) => const RecordingsPage()),
    GoRoute(
        path: '/settings', builder: (_, __) => const SettingsPage()),
  ],
);
