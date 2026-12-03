import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:samsara/gestures.dart';

void main() {
  testWidgets('pointer movement starts dragging after a long press', (
    tester,
  ) async {
    var longPressCount = 0;
    var dragStartCount = 0;
    var dragUpdateCount = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: PointerDetector(
              longPressTickTimeConsider: 20,
              onLongPress: (_, __, ___) => longPressCount++,
              onDragStart: (_, __, ___) => dragStartCount++,
              onDragUpdate: (_, __, ___) => dragUpdateCount++,
              child: const ColoredBox(color: Color(0xFF000000)),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ColoredBox)),
    );
    await tester.pump(const Duration(milliseconds: 30));
    expect(longPressCount, 1);
    expect(dragStartCount, 0);

    await gesture.moveBy(const Offset(30, 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(dragStartCount, 1);
    expect(dragUpdateCount, 0);

    await gesture.moveBy(const Offset(15, 10));
    await tester.pump(const Duration(milliseconds: 20));

    expect(dragStartCount, 1);
    expect(dragUpdateCount, 1);
    await gesture.up();
    await tester.pump();
  });

  testWidgets('drag survives entering a Flutter overlay within bounds', (
    tester,
  ) async {
    var dragEndCount = 0;
    var dragUpdateCount = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fill(
              child: PointerDetector(
                endDragAtWindowEdge: true,
                onDragUpdate: (_, __, ___) => dragUpdateCount++,
                onDragEnd: (_, __, ___) => dragEndCount++,
                child: const ColoredBox(color: Color(0xFF000000)),
              ),
            ),
            const Positioned(
              left: 500,
              top: 250,
              width: 100,
              height: 100,
              child: ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ],
        ),
      ),
    );

    final gesture = await tester.startGesture(
      const Offset(400, 300),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveTo(const Offset(550, 300));
    await tester.pump(const Duration(milliseconds: 20));

    expect(dragEndCount, 0);
    final updatesBeforeReturn = dragUpdateCount;

    await gesture.moveTo(const Offset(450, 300));
    await tester.pump(const Duration(milliseconds: 20));

    expect(dragUpdateCount, greaterThan(updatesBeforeReturn));
    expect(dragEndCount, 0);

    await gesture.up();
    await tester.pump();
    expect(dragEndCount, 1);
  });

  testWidgets('drag still ends when the pointer leaves the bounds', (
    tester,
  ) async {
    var dragEndCount = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PointerDetector(
          endDragAtWindowEdge: true,
          onDragEnd: (_, __, ___) => dragEndCount++,
          child: const ColoredBox(color: Color(0xFF000000)),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      const Offset(400, 300),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveTo(const Offset(-20, 300));
    await tester.pump(const Duration(milliseconds: 20));

    expect(dragEndCount, 1);

    await gesture.up();
    await tester.pump();
    expect(dragEndCount, 1);
  });
}
