@TestOn('browser')
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scoreboard_app/display/web/web_display.dart';
import 'package:scoreboard_app/scoreboard/scoreboard_view.dart';
import 'package:scoreboard_core/scoreboard_core.dart';

void main() {
  testWidgets('display requests and renders live scoreboard messages', (
    tester,
  ) async {
    final output = WebDisplayOutput();
    final otherOutput = WebDisplayOutput();
    Future<void> expectScore(int score) async {
      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        final views = find.byType(ScoreboardView);
        if (views.evaluate().isNotEmpty &&
            tester.widget<ScoreboardView>(views).values['home.score'] ==
                score) {
          return;
        }
      }
      fail('Display did not receive score $score');
    }

    output.show(DisplayMessage(defaultHandballLayout(), {'home.score': 0}));
    await tester.pumpWidget(WebDisplayApp(id: output.sessionId));
    await expectScore(0);

    for (final score in [1, 2]) {
      output.show(
        DisplayMessage(defaultHandballLayout(), {'home.score': score}),
      );
      await expectScore(score);
    }

    otherOutput.show(
      DisplayMessage(defaultHandballLayout(), {'home.score': 99}),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(
      tester
          .widget<ScoreboardView>(find.byType(ScoreboardView))
          .values['home.score'],
      2,
    );

    await tester.pumpWidget(const SizedBox());
    await output.dispose();
    await otherOutput.dispose();
  });
}
