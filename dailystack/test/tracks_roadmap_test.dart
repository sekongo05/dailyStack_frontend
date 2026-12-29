import 'package:dailystack/core/storage/local_database.dart';
import 'package:dailystack/core/theme/app_theme.dart';
import 'package:dailystack/features/learning/models/lesson_models.dart';
import 'package:dailystack/features/learning/screens/tracks_screen.dart';
import 'package:dailystack/features/learning/services/lesson_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTracksNotifier extends TracksNotifier {
  _FakeTracksNotifier(List<Track> tracks)
      : super(
          lessonService: _NoopLessonService(),
          localDb: LocalDatabase(),
        ) {
    state = TracksState(tracks: tracks, isLoading: false);
  }

  @override
  Future<void> loadTracks() async {}
}

class _NoopLessonService implements LessonService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Track> _buildSampleTracks() {
  final ch1Lessons = List<DailyLessonSummary>.generate(11, (i) {
    final status = i == 0
        ? LessonProgressStatus.COMPLETED
        : i == 1
            ? LessonProgressStatus.IN_PROGRESS
            : LessonProgressStatus.LOCKED;
    return DailyLessonSummary(
      id: i + 1,
      domainCode: 'BACKEND',
      curriculumCode: 'BE-1-${(i + 1).toString().padLeft(2, '0')}',
      level: 1,
      title: 'Leçon secrète Ch1 #${i + 1}',
      estimatedMinutes: 5,
      sequenceDay: i + 1,
      revisionDay: false,
      status: status,
      lastReadSectionIndex: 0,
      scrollOffsetRatio: i == 1 ? 0.65 : 0.0,
    );
  });

  final ch2Lessons = List<DailyLessonSummary>.generate(2, (i) {
    return DailyLessonSummary(
      id: 100 + i,
      domainCode: 'BACKEND',
      curriculumCode: 'BE-2-${(i + 1).toString().padLeft(2, '0')}',
      level: 2,
      title: 'Leçon secrète Ch2 #${i + 1}',
      estimatedMinutes: 6,
      sequenceDay: 31 + i,
      revisionDay: false,
      status: LessonProgressStatus.LOCKED,
      lastReadSectionIndex: 0,
      scrollOffsetRatio: 0.0,
    );
  });

  return [
    Track(
      id: 1,
      domainCode: 'BACKEND',
      level: 1,
      orderIndex: 1,
      title: 'Fondamentaux Java',
      description: 'Bases solides',
      totalLessons: ch1Lessons.length,
      completedLessons: 1,
      lessons: ch1Lessons,
    ),
    Track(
      id: 2,
      domainCode: 'BACKEND',
      level: 2,
      orderIndex: 2,
      title: 'POO & Collections',
      description: 'Niveau Débutant',
      totalLessons: ch2Lessons.length,
      completedLessons: 0,
      lessons: ch2Lessons,
    ),
  ];
}

void main() {
  testWidgets(
      'TracksScreen renders quick nav, milestones, quick preview on unlocked, and locks future lessons',
      (tester) async {
    final tracks = _buildSampleTracks();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tracksNotifierProvider.overrideWith(
            (ref) => _FakeTracksNotifier(tracks),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const TracksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Quick nav pills
    expect(find.text('Ch. 1'), findsOneWidget);
    expect(find.text('Ch. 2'), findsOneWidget);

    final mainScrollable = find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first;

    // Unlocked lesson shows title, locked lesson hides title
    await tester.scrollUntilVisible(
      find.text('Leçon secrète Ch1 #2'),
      200,
      scrollable: mainScrollable,
    );
    expect(find.text('Leçon secrète Ch1 #2'), findsOneWidget);
    expect(find.text('Leçon secrète Ch1 #3'), findsNothing);

    // Tap unlocked active lesson -> opens quick preview sheet with Lire & Quiz
    await tester.ensureVisible(find.text('Leçon secrète Ch1 #2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leçon secrète Ch1 #2'));
    await tester.pumpAndSettle();
    expect(find.text('Continuer la leçon'), findsOneWidget);
    expect(find.text('Lancer directement le Quiz'), findsOneWidget);

    // Dismiss sheet
    Navigator.of(tester.element(find.text('Continuer la leçon'))).pop();
    await tester.pumpAndSettle();

    // Scroll to locked Étape 03 -> verify lock message, NO preview sheet
    await tester.scrollUntilVisible(
      find.text('Étape 03'),
      200,
      scrollable: mainScrollable,
    );
    expect(find.text('Étape 03'), findsOneWidget);
    await tester.ensureVisible(find.text('Étape 03'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Étape 03'));
    await tester.pumpAndSettle();
    expect(find.text('Lancer directement le Quiz'), findsNothing);
    expect(
      find.text(
        'Cours verrouillé. Validez le cours précédent pour débloquer celui-ci.',
      ),
      findsOneWidget,
    );

    // Scroll down to Milestone 10 & Boss
    await tester.scrollUntilVisible(
      find.text('JALON 10'),
      250,
      scrollable: mainScrollable,
    );
    expect(find.text('JALON 10'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('BOSS CH. 1'),
      250,
      scrollable: mainScrollable,
    );
    expect(find.text('BOSS CH. 1'), findsOneWidget);
  });
}
