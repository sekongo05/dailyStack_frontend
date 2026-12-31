import 'package:dailystack/core/theme/app_theme.dart';
import 'package:dailystack/core/widgets/ide_code_block.dart';
import 'package:dailystack/core/widgets/inline_rich_text.dart';
import 'package:dailystack/features/learning/widgets/lesson_reading_blocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sanitizeInlineMarkdown cleans escapes, HTML entities, and orphan backticks', () {
    expect(
      sanitizeInlineMarkdown(r'Il manque `;` &lt;T&gt;\nSuite `'),
      'Il manque `;` <T>\nSuite',
    );
    expect(
      stripMarkdownToPlain('Utilisez `ArrayList<String>` avec **@Service**'),
      'Utilisez ArrayList<String> avec @Service',
    );
  });

  testWidgets('InlineRichText renders inline code pills without visible backticks', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SizedBox(
            width: 320,
            child: InlineRichText(
              text: 'Utilisez `List.of()` et **@Transactional** `',
            ),
          ),
        ),
      ),
    );

    expect(find.text('List.of()'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('IdeCodeBlock and MentalDiagramCard wrap without horizontal SingleChildScrollView at 320px', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: ListView(
              children: const [
                IdeCodeBlock(
                  code:
                      'public record VeryLongOrderResponseDto(UUID orderId, BigDecimal totalAmountCents, String customerReferenceCode) {}',
                  language: 'java',
                ),
                MentalDiagramCard(
                  diagramText:
                      '[Client Mobile] ---> [API Gateway] ---> [Service Commande] ---> [PostgreSQL]',
                  accentColor: Colors.blue,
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
    expect(find.text('Agrandir'), findsOneWidget);
  });
}
