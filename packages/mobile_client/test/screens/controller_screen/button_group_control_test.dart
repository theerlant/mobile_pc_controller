import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/screens/controller_screen/controls/button_group_control.dart';

void main() {
  const size = 200.0;

  Future<void> pumpGroup(WidgetTester tester, int count) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ButtonGroupControl(
              size: size,
              buttons: [
                for (var i = 0; i < count; i++)
                  ButtonGroupControlButton(child: Text('$i')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Global position of a point inside the group, given fractions of [size].
  Offset globalPoint(WidgetTester tester, double x, double y) {
    final topLeft = tester.getTopLeft(find.byType(ButtonGroupControl));
    return topLeft + Offset(x * size, y * size);
  }

  testWidgets('4 buttons press by direction and release on slide', (
    tester,
  ) async {
    await pumpGroup(tester, 4);

    final events = <String>[];
    final group = tester.widget<ButtonGroupControl>(
      find.byType(ButtonGroupControl),
    );
    // Rebuild with a recorder attached.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ButtonGroupControl(
              size: size,
              buttons: group.buttons,
              onButtonStateChanged: (index, state) =>
                  events.add('$index:$state'),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      globalPoint(tester, 0.5, 0.2), // top
    );
    await tester.pump();
    expect(events, ['0:true']);

    await gesture.moveTo(globalPoint(tester, 0.8, 0.5)); // right
    await tester.pump();
    expect(events, ['0:true', '0:false', '1:true']);

    await gesture.moveTo(globalPoint(tester, 0.5, 0.8)); // bottom
    await tester.pump();
    expect(events, ['0:true', '0:false', '1:true', '1:false', '2:true']);

    await gesture.moveTo(globalPoint(tester, 0.2, 0.5)); // left
    await tester.pump();
    expect(events, [
      '0:true',
      '0:false',
      '1:true',
      '1:false',
      '2:true',
      '2:false',
      '3:true',
    ]);

    await gesture.up();
    await tester.pump();
    expect(events.last, '3:false');
    expect(events.where((event) => event.endsWith(':true')), hasLength(4));
  });

  testWidgets('4 buttons leave the center unpressed', (tester) async {
    await pumpGroup(tester, 4);

    final events = <String>[];
    final group = tester.widget<ButtonGroupControl>(
      find.byType(ButtonGroupControl),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ButtonGroupControl(
              size: size,
              buttons: group.buttons,
              onButtonStateChanged: (index, state) =>
                  events.add('$index:$state'),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      globalPoint(tester, 0.5, 0.5), // center
    );
    await tester.pump();
    expect(events, isEmpty);

    await gesture.up();
    await tester.pump();
    expect(events, isEmpty);
  });

  testWidgets('2 buttons split on x', (tester) async {
    await pumpGroup(tester, 2);

    final events = <String>[];
    final group = tester.widget<ButtonGroupControl>(
      find.byType(ButtonGroupControl),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ButtonGroupControl(
              size: size,
              buttons: group.buttons,
              onButtonStateChanged: (index, state) =>
                  events.add('$index:$state'),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(globalPoint(tester, 0.25, 0.5));
    await tester.pump();
    expect(events, ['0:true']);

    await gesture.moveTo(globalPoint(tester, 0.75, 0.5));
    await tester.pump();
    expect(events, ['0:true', '0:false', '1:true']);

    await gesture.up();
    await tester.pump();
    expect(events, ['0:true', '0:false', '1:true', '1:false']);
  });

  testWidgets('3 buttons put the third on top', (tester) async {
    await pumpGroup(tester, 3);

    final events = <String>[];
    final group = tester.widget<ButtonGroupControl>(
      find.byType(ButtonGroupControl),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ButtonGroupControl(
              size: size,
              buttons: group.buttons,
              onButtonStateChanged: (index, state) =>
                  events.add('$index:$state'),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      globalPoint(tester, 0.5, 0.2), // top
    );
    await tester.pump();
    expect(events, ['2:true']);

    await gesture.moveTo(globalPoint(tester, 0.25, 0.75)); // bottom left
    await tester.pump();
    expect(events, ['2:true', '2:false', '0:true']);

    await gesture.moveTo(globalPoint(tester, 0.75, 0.75)); // bottom right
    await tester.pump();
    expect(events, ['2:true', '2:false', '0:true', '0:false', '1:true']);

    await gesture.up();
    await tester.pump();
    expect(events.last, '1:false');
  });
}
