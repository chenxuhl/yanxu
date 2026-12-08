import 'package:go_router/go_router.dart';

import 'main.dart' show ShellTabs;
import 'pages/reader_page.dart';
import 'pages/history_page.dart';
import 'pages/recordings_page.dart';
import 'pages/settings_page.dart';
import 'pages/topics_page.dart';
import 'pages/rehearsal_page.dart';
import 'pages/attempt_library_page.dart';
import 'pages/assessment_page.dart';
import 'pages/topic_session_page.dart';
import 'pages/topic_history_page.dart';

final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, __) => const ShellTabs()),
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
    GoRoute(path: '/topics', builder: (_, __) => const TopicsPage()),
    GoRoute(path: '/rehearsal', builder: (_, __) => const RehearsalPage()),
    GoRoute(
        path: '/attempts-library',
        builder: (_, __) => const AttemptLibraryPage()),
    GoRoute(path: '/assessment', builder: (_, __) => const AssessmentPage()),
    GoRoute(
      path: '/topic-session/:id',
      builder: (_, s) => TopicSessionPage(
        topicId: s.pathParameters['id']!,
        drill432: s.extra == 'drill432',
      ),
    ),
    GoRoute(
      path: '/topic-history/:id',
      builder: (_, s) => TopicHistoryPage(topicId: s.pathParameters['id']!),
    ),
  ],
);
