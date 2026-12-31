import 'package:dailystack/core/theme/app_theme.dart';
import 'package:dailystack/features/learning/models/lesson_models.dart';
import 'package:dailystack/features/learning/widgets/lesson_reading_blocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';

LessonSection _section(int id, SectionType type, String title, String md) {
  return LessonSection(
    id: id,
    sectionType: type,
    title: title,
    contentMarkdown: md,
    orderIndex: id,
  );
}

Widget _wrapWithTheme(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('groupLessonSections & stepIndexForSection', () {
    test('regroupe 8 sections en 4 étapes pédagogiques cohérentes', () {
      final sections = [
        _section(0, SectionType.TITLE, 'Accroche', 'Un cas concret.'),
        _section(1, SectionType.INTRODUCTION, 'Intro', 'Introduction courte.'),
        _section(2, SectionType.OBJECTIVES, 'Objectifs', '- Comprendre A\n- Maîtriser B'),
        _section(3, SectionType.EXPLANATION, 'Explication', 'Texte détaillé du concept.'),
        _section(4, SectionType.EXAMPLES, 'Exemples', '```java\nint x = 1;\n```'),
        _section(5, SectionType.ILLUSTRATIONS, 'Schéma', '```\nClient -> API\n```'),
        _section(6, SectionType.PRO_SCENARIO, 'Scénario', 'En prod...'),
        _section(7, SectionType.SUMMARY, 'À retenir', '- Point 1\n- Point 2'),
      ];

      final steps = groupLessonSections(sections);
      expect(steps.length, 4);
      expect(steps[0].title, 'Mise en contexte');
      expect(steps[0].sections.length, 3);
      expect(steps[1].title, 'Comprendre');
      expect(steps[1].sections.length, 1);
      expect(steps[2].title, 'Voir en pratique');
      expect(steps[2].sections.length, 2);
      expect(steps[3].title, 'Retenir & Pratiquer');
      expect(steps[3].sections.length, 2);
      for (final step in steps) {
        expect(step.estimatedMinutes, greaterThanOrEqualTo(1));
      }

      expect(stepIndexForSection(steps, 0), 0);
      expect(stepIndexForSection(steps, 2), 0);
      expect(stepIndexForSection(steps, 3), 1);
      expect(stepIndexForSection(steps, 5), 2);
      expect(stepIndexForSection(steps, 7), 3);
    });

    test('omet les étapes vides sur une leçon partielle', () {
      final sections = [
        _section(0, SectionType.TITLE, 'Accroche', 'Accroche'),
        _section(1, SectionType.EXPLANATION, 'Explication', 'Cours'),
        _section(2, SectionType.SUMMARY, 'Résumé', '- Clé 1'),
      ];

      final steps = groupLessonSections(sections);
      expect(steps.length, 3);
      expect(steps.map((s) => s.title).toList(), [
        'Mise en contexte',
        'Comprendre',
        'Retenir & Pratiquer',
      ]);
    });
  });

  group('LessonObjectivesList', () {
    testWidgets('affiche les objectifs numérotés 01, 02, 03', (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          LessonObjectivesList(
            markdown: '- Comprendre le cycle HTTP\n- Éviter les fuites\n- Tester l’API',
            mdStyle: MarkdownStyleSheet(),
            accentColor: AppColors.brand,
          ),
        ),
      );

      expect(find.text('01'), findsOneWidget);
      expect(find.text('02'), findsOneWidget);
      expect(find.text('03'), findsOneWidget);
      expect(find.text('Comprendre le cycle HTTP'), findsOneWidget);
    });
  });

  group('LessonTakeawaysChecklist', () {
    testWidgets('permet de cocher les points clés et met à jour le compteur',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          LessonTakeawaysChecklist(
            markdown: '- Toujours utiliser BigDecimal\n- Valider les entrées',
            mdStyle: MarkdownStyleSheet(),
            accentColor: AppColors.success,
          ),
        ),
      );

      expect(find.text('0 / 2 assimilés'), findsOneWidget);

      await tester.tap(find.text('Toujours utiliser BigDecimal'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2 assimilés'), findsOneWidget);

      await tester.tap(find.text('Valider les entrées'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2 assimilés'), findsOneWidget);
    });
  });

  group('MentalDiagramCard', () {
    testWidgets('affiche le bandeau SCHÉMA MENTAL et le contenu',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          const MentalDiagramCard(
            diagramText: 'Client ---> Controller ---> Service',
            accentColor: AppColors.brand,
          ),
        ),
      );

      expect(find.text('SCHÉMA VISUEL'), findsOneWidget);
      expect(find.text('Client'), findsOneWidget);
      expect(find.text('Controller'), findsOneWidget);
      expect(find.text('Service'), findsOneWidget);
    });
  });
}
