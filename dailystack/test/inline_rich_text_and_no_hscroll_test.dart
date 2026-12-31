import 'package:dailystack/core/theme/app_theme.dart';
import 'package:dailystack/core/widgets/assessment_widgets.dart';
import 'package:dailystack/core/widgets/ide_code_block.dart';
import 'package:dailystack/core/widgets/inline_rich_text.dart';
import 'package:dailystack/core/widgets/responsive_markdown_body.dart';
import 'package:dailystack/features/learning/widgets/lesson_reading_blocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sanitizeInlineMarkdown and cleanHumanPrerequisites strip leaks', () {
    expect(
      sanitizeInlineMarkdown(r'Il manque `;` &lt;T&gt;\nSuite `'),
      'Il manque `;` <T>\nSuite',
    );
    expect(
      stripMarkdownToPlain('Utilisez `ArrayList<String>` avec **@Service**'),
      'Utilisez ArrayList<String> avec @Service',
    );
    expect(cleanHumanPrerequisites('BE-3-11'), '');
    expect(
      cleanHumanPrerequisites('BE-3-11, Transactions Spring'),
      'Transactions Spring',
    );
  });

  testWidgets('InlineRichText and ResponsiveMarkdownBody render inline code pills cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: Column(
              children: [
                const InlineRichText(
                  text: 'Utilisez `List.of()` et **@Transactional** `',
                ),
                ResponsiveMarkdownBody(
                  data: 'En Java, `Optional.empty()` évite `null`.',
                  styleSheet: MarkdownStyleSheet(),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('List.of()'), findsOneWidget);
    expect(find.text('Optional.empty()'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('IdeCodeBlock detects semantic badges and wraps without horizontal scroll at 320px', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: ListView(
              children: const [
                IdeCodeBlock(
                  code: '// MAUVAIS : comparaison par référence\nif (a == b) {}',
                  language: 'java',
                ),
                IdeCodeBlock(
                  code:
                      '// BON : égalité logique\npublic record VeryLongOrderResponseDto(UUID orderId, BigDecimal totalAmountCents) {}',
                  language: 'java',
                ),
                MentalDiagramCard(
                  diagramText:
                      'Réception requête\n   |\n   +--> Jeton absent ? ----> 401 Unauthorized\n   +--> Rôle insuffisant ? -> 403 Forbidden',
                  accentColor: Colors.blue,
                ),
                MentalDiagramCard(
                  diagramText:
                      'Client          Serveur\n  |--- POST /pay --->|--- INSERT ---|\n  |<-- 201 OK -------|',
                  accentColor: Colors.blue,
                ),
                AssessmentQuestionCard(
                  typeLabel: 'QCM',
                  typeIcon: Icons.quiz_rounded,
                  typeColor: Colors.blue,
                  questionMarkdown: 'Que retourne `List.of(1, 2)` ?',
                  points: 10,
                ),
                AssessmentOptionTile(
                  badgeText: 'A',
                  optionText: 'Une `List` immuable',
                  isSelected: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final horizontalScrolls = find.byWidgetPredicate(
      (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
    );
    expect(horizontalScrolls, findsNothing);
    expect(find.text('✗ À ÉVITER'), findsOneWidget);
    expect(find.text('✓ BONNE PRATIQUE'), findsOneWidget);
    expect(find.text('Agrandir'), findsOneWidget);
  });
}
