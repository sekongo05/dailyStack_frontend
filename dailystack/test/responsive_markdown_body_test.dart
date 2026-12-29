import 'package:dailystack/core/theme/app_theme.dart';
import 'package:dailystack/core/widgets/responsive_markdown_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAtWidth(
    WidgetTester tester,
    double width,
    String markdown,
  ) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: width,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ResponsiveMarkdownBody(
                data: markdown,
                styleSheet: MarkdownStyleSheet(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  const twoColMarkdown = '''
| Concept | Rôle |
|---|---|
| **Stack** | Stocke les variables `int` locales |
| **Heap** | Stocke les objets créés avec `new` |
''';

  const fourColMarkdown = '''
| Méthode | Complexité | Null | Usage |
|---|---|---|---|
| `ArrayList.get` | **O(1)** | Oui | Accès par index |
| `HashMap.get` | **O(1)** | Oui | Lookup par clé |
''';

  const nineColMarkdown = '''
| Code | C2 | C3 | C4 | C5 | C6 | C7 | C8 | C9 |
|---|---|---|---|---|---|---|---|---|
| **GET** | v2 | v3 | v4 | v5 | v6 | v7 | v8 | v9 |
''';

  group('ResponsiveMarkdownBody', () {
    testWidgets('renders 2-column table as real Table at 360px without overflow',
        (tester) async {
      await pumpAtWidth(tester, 360, twoColMarkdown);

      expect(find.byType(Table), findsOneWidget);
      expect(find.textContaining('Stack'), findsOneWidget);
      expect(find.textContaining('Heap'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders 4-column table as stacked cards at 360px with header:value pairs',
        (tester) async {
      await pumpAtWidth(tester, 360, fourColMarkdown);

      expect(find.byType(Table), findsNothing);
      expect(find.textContaining('ArrayList.get'), findsOneWidget);
      expect(find.textContaining('HashMap.get'), findsOneWidget);
      expect(find.textContaining('Complexité : O(1)'), findsNWidgets(2));
      expect(find.textContaining('Usage : Accès par index'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders 9-column table as stacked cards at 360px without overflow',
        (tester) async {
      await pumpAtWidth(tester, 360, nineColMarkdown);

      expect(find.byType(Table), findsNothing);
      expect(find.textContaining('GET'), findsOneWidget);
      expect(find.textContaining('C9 : v9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders 4-column and 9-column tables as Table at 1024px',
        (tester) async {
      await pumpAtWidth(tester, 1024, fourColMarkdown);
      expect(find.byType(Table), findsOneWidget);
      expect(tester.takeException(), isNull);

      await pumpAtWidth(tester, 1024, nineColMarkdown);
      expect(find.byType(Table), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
