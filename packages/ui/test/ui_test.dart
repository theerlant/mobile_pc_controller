import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/ui.dart';

void main() {
  testWidgets('BodyText variants resolve to AppTextStyles tokens', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            BodyText('medium'),
            BodyText.large('large'),
            BodyText.xLarge('xlarge'),
            BodyText.display('display'),
            BodyText.title('title'),
          ],
        ),
      ),
    );

    TextStyle styleOf(String text) =>
        tester.widget<Text>(find.text(text)).style!;

    expect(styleOf('medium').fontSize, AppTextStyles.bodyMedium.fontSize);
    expect(styleOf('large').fontSize, AppTextStyles.bodyLarge.fontSize);
    expect(styleOf('xlarge').fontSize, AppTextStyles.bodyXLarge.fontSize);
    expect(styleOf('display').fontSize, AppTextStyles.displayLarge.fontSize);
    expect(styleOf('title').fontSize, AppTextStyles.peerName.fontSize);
  });

  testWidgets('BodyText applies color override, LabelText stays const', (
    tester,
  ) async {
    const label = LabelText.section('SECTION');
    expect(label.color, isNull);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: BodyText('hi', color: AppColors.danger),
      ),
    );
    final style = tester.widget<Text>(find.text('hi')).style!;
    expect(style.color, AppColors.danger);

    expect(
      LabelText.styleOf(LabelTextVariant.section),
      AppTextStyles.sectionLabel,
    );
    expect(LabelText.styleOf(LabelTextVariant.item), AppTextStyles.itemLabel);
  });

  testWidgets('AppCard exposes the shared decorations', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: AppCard(child: SizedBox()),
      ),
    );
    final container = tester.widget<Container>(find.byType(Container));
    expect(container.decoration, AppBorders.cardSurface);

    expect(
      AppCard.decorationOf(AppCardVariant.darker),
      AppBorders.cardSurfaceDarker,
    );
    expect(
      AppCard.decorationOf(AppCardVariant.outlined),
      AppBorders.cardOutlined,
    );
  });

  testWidgets('MeasuredSize reports child size and resizes', (tester) async {
    final reported = <Size>[];
    var boxSize = const Size(100, 50);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: MeasuredSize(
            onSize: reported.add,
            child: SizedBox.fromSize(size: boxSize),
          ),
        ),
      ),
    );
    expect(reported, [boxSize]);

    // Unchanged size must not re-report.
    await tester.pump();
    expect(reported, [boxSize]);

    boxSize = const Size(200, 80);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: MeasuredSize(
            onSize: reported.add,
            child: SizedBox.fromSize(size: boxSize),
          ),
        ),
      ),
    );
    expect(reported, [const Size(100, 50), boxSize]);
  });
}
