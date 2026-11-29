import 'package:flutter_test/flutter_test.dart';
import 'package:samsara/components/game_component.dart';

void main() {
  test('components update while offscreen by default', () {
    final component = _TestComponent()..setTestVisible(false);

    component.updateTree(0.1);

    expect(component.updates, 1);
    expect(component.elapsed, 0.1);
  });

  test('opt-in components skip and resume without catching up', () {
    final component = _TestComponent(updateWhenOffscreen: false)
      ..setTestVisible(false);

    component.updateTree(0.1);
    component.updateTree(0.2);
    expect(component.updates, 0);

    component.setTestVisible(true);
    component.updateTree(0.25);

    expect(component.updates, 1);
    expect(component.elapsed, 0.25);
  });

  test('an invisible opted-in parent skips its child subtree', () {
    final child = _TestComponent();
    final parent = _TestComponent(updateWhenOffscreen: false)
      ..add(child)
      ..setTestVisible(false);

    parent.updateTree(0.1);

    expect(parent.updates, 0);
    expect(child.updates, 0);
  });
}

class _TestComponent extends GameComponent {
  _TestComponent({super.updateWhenOffscreen});

  bool _testVisible = true;
  int updates = 0;
  double elapsed = 0;

  @override
  bool get isVisible => _testVisible;

  void setTestVisible(bool value) => _testVisible = value;

  @override
  void update(double dt) {
    super.update(dt);
    updates++;
    elapsed += dt;
  }
}
