import 'package:go_router/go_router.dart';

import 'pages/home_page.dart';
import 'pages/library_page.dart';
import 'pages/reader_page.dart';
import 'pages/history_page.dart';
import 'pages/recordings_page.dart';

final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, __) => const HomePage()),
    GoRoute(path: '/library', builder: (_, __) => const LibraryPage()),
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
  ],
);
