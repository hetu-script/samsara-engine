import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:samsara/samsara.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loading listenable only notifies for actual loading changes', () {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final loadingValues = <bool>[];
    var sceneNotifications = 0;
    var legacyNotifications = 0;
    engine.loadingState.addListener(() {
      loadingValues.add(engine.isLoading);
      expect(engine.loadingTip, 'loading scene');
      expect(engine.loadingMessage, 'please wait');
    });
    engine.sceneState.addListener(() => sceneNotifications++);
    engine.addListener(() => legacyNotifications++);

    engine.setLoading(
      true,
      tip: 'loading scene',
      message: 'please wait',
    );
    engine.setLoading(true);

    expect(loadingValues, [true]);
    expect(sceneNotifications, 0);
    expect(legacyNotifications, 1);
  });

  test('scene listenable follows navigation without loading notifications',
      () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final scenes = <Scene?>[];
    var loadingNotifications = 0;
    var legacyNotifications = 0;
    engine.sceneState.addListener(() => scenes.add(engine.scene));
    engine.loadingState.addListener(() => loadingNotifications++);
    engine.addListener(() => legacyNotifications++);
    engine.registerSceneConstructor(
      'first',
      (_) async => _TestScene('first'),
    );
    engine.registerSceneConstructor(
      'second',
      (_) async => _TestScene('second'),
    );

    final first = await engine.pushScene('first', triggerOnStart: false);
    await engine.pushScene('first', triggerOnStart: false);
    final second = await engine.pushScene('second', triggerOnStart: false);
    await engine.popScene();
    engine.clearCachedScene('first');

    expect(scenes, [first, second, first, null]);
    expect(loadingNotifications, 0);
    expect(legacyNotifications, greaterThanOrEqualTo(4));
  });
  test('popScene ends the outgoing scene exactly once', () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final first = _TestScene('first');
    final second = _TestScene('second');
    engine.registerSceneConstructor('first', (_) async => first);
    engine.registerSceneConstructor('second', (_) async => second);

    await engine.pushScene('first', triggerOnStart: false);
    await engine.pushScene('second', triggerOnStart: false);
    await engine.popScene(clearCache: true);

    expect(engine.scene, first);
    expect(first.endCount, 1);
    expect(second.endCount, 1);
  });

  test('pushScene can keep the outgoing cached scene active', () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final first = _TestScene('first');
    final second = _TestScene('second');
    engine.registerSceneConstructor('first', (_) async => first);
    engine.registerSceneConstructor('second', (_) async => second);

    await engine.pushScene('first', triggerOnStart: false);
    await engine.pushScene(
      'second',
      triggerOnStart: false,
      triggerOnEnd: false,
    );
    await engine.popScene(clearCache: true);

    expect(first.endCount, 0);
    expect(second.endCount, 1);
    expect(engine.scene, first);
  });

  test('replaceScene awaits exit and hook, then publishes a fresh top once',
      () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final parent = _TestScene('parent');
    final ended = Completer<void>();
    final order = <String>[];
    engine.registerSceneConstructor('parent', (_) async => parent);
    engine.registerSceneConstructor('factory', (args) async {
      order.add('create $args');
      return _TestScene('map');
    });
    await engine.pushScene('parent', arguments: 'home');
    final old = await engine.pushScene('map',
        constructorId: 'factory',
        arguments: 'first',
        triggerOnEnd: false,
        onAfterLoaded: (_) {}) as _TestScene;
    old.endGate = ended.future;
    final published = <Scene?>[];
    engine.sceneState.addListener(() => published.add(engine.scene));
    var notifications = 0;
    engine.addListener(() => notifications++);
    final replacing =
        engine.replaceScene('map', arguments: 'second', onAfterEnd: () async {
      await Future<void>.value();
      order.add('hook');
    }, onAfterLoaded: (_) {});
    expect(old.endCount, 1);
    expect(engine.scene, same(old));
    await expectLater(engine.replaceScene('map'), throwsStateError);
    await expectLater(engine.popScene(), throwsStateError);
    expect(order, ['create first']);
    ended.complete();
    final next = await replacing as _TestScene;
    expect(order, ['create first', 'hook', 'create second']);
    expect(next, isNot(same(old)));
    expect(old.onAfterLoaded, isNull);
    expect(next.onAfterLoaded, isNotNull);
    expect(next.starts, ['second']);
    expect(published, [next]);
    expect(notifications, 1);
    expect(engine.sceneStack, ['parent', 'map']);
    expect(engine.lastScene, same(next));
    expect(engine.cachedArguments, {'parent': 'home', 'map': 'second'});
    expect(engine.cachedConstructorIds['map'], 'factory');
    expect(parent.starts, ['home']);
    final third = await engine.replaceScene('map', triggerOnStart: false);
    expect(third, isNot(same(next)));
    expect(engine.cachedArguments.containsKey('map'), isFalse);
    expect((third as _TestScene).starts, isEmpty);
    await engine.popScene(clearCache: true);
    expect(engine.scene, same(parent));
    expect(parent.starts, ['home', 'home']);
    expect(parent.endCount, 0);
  });

  test('replacement validates target before exit and retires old metadata',
      () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final old = _TestScene('old');
    engine.registerSceneConstructor('home', (_) async => _TestScene('home'));
    engine.registerSceneConstructor('oldFactory', (_) async => old);
    engine.registerSceneConstructor(
        'newFactory', (_) async => _TestScene('new'));
    await engine.pushScene('home');
    await engine.pushScene('old', constructorId: 'oldFactory', arguments: 1);
    await expectLater(engine.replaceScene('home'), throwsStateError);
    await expectLater(engine.replaceScene('missing'), throwsStateError);
    expect(old.endCount, 0);
    await engine.replaceScene('new', constructorId: 'newFactory', arguments: 2);
    expect(old.endCount, 1);
    expect(engine.hasScene('old'), isFalse);
    expect(engine.sceneStack, ['home', 'new']);
    expect(engine.cachedConstructorIds, {'new': 'newFactory'});
    expect(engine.cachedArguments, {'new': 2});
  });

  test('failed replacement restores parent and releases navigation lock',
      () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final parent = _TestScene('parent');
    engine.registerSceneConstructor('parent', (_) async => parent);
    engine.registerSceneConstructor('top', (_) async => _TestScene('top'));
    engine.registerSceneConstructor(
        'bad', (_) async => throw StateError('failed'));
    await engine.pushScene('parent', arguments: 'home');
    await engine.pushScene('top', triggerOnEnd: false, arguments: 1);
    await expectLater(
        engine.replaceScene('bad', arguments: 2), throwsStateError);
    expect(engine.scene, same(parent));
    expect(parent.starts, ['home', 'home']);
    expect(engine.sceneStack, ['parent']);
    expect(engine.cachedArguments, {'parent': 'home'});
    expect(engine.hasScene('top'), isFalse);
    await expectLater(
        engine.replaceScene('parent',
            onAfterEnd: () => throw StateError('failed hook')),
        throwsStateError);
    expect(engine.sceneStack, isEmpty);
    expect(engine.scene, isNull);
    await engine.pushScene('top');
    expect(engine.sceneStack, ['top']);
  });

  test('clearAllCachedScene preserves onEnd behavior by default', () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final first = _TestScene('first');
    final second = _TestScene('second');
    engine.registerSceneConstructor('first', (_) async => first);
    engine.registerSceneConstructor('second', (_) async => second);

    await engine.pushScene('first', triggerOnStart: false);
    await engine.pushScene(
      'second',
      triggerOnStart: false,
      triggerOnEnd: false,
    );
    await engine.clearAllCachedScene();

    expect(first.endCount, 0);
    expect(second.endCount, 0);
    expect(engine.scene, isNull);
  });

  test('clearAllCachedScene can end current and cached scenes once', () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final first = _TestScene('first');
    final second = _TestScene('second');
    engine.registerSceneConstructor('first', (_) async => first);
    engine.registerSceneConstructor('second', (_) async => second);

    await engine.pushScene('first', triggerOnStart: false);
    await engine.pushScene(
      'second',
      triggerOnStart: false,
      triggerOnEnd: false,
    );
    await engine.clearAllCachedScene(triggerOnEnd: true);

    expect(first.endCount, 1);
    expect(second.endCount, 1);
    expect(engine.scene, isNull);
  });

  test('clearAllCachedScene does not end the retained scene', () async {
    final engine = SamsaraEngine();
    addTearDown(engine.dispose);
    final first = _TestScene('first');
    final second = _TestScene('second');
    engine.registerSceneConstructor('first', (_) async => first);
    engine.registerSceneConstructor('second', (_) async => second);

    await engine.pushScene('first', triggerOnStart: false);
    await engine.pushScene(
      'second',
      triggerOnStart: false,
      triggerOnEnd: false,
    );
    await engine.clearAllCachedScene(
      except: 'first',
      triggerOnEnd: true,
    );

    expect(first.endCount, 0);
    expect(second.endCount, 1);
    expect(engine.scene, first);
  });
}

class _TestScene extends Scene {
  _TestScene(String id) : super(id: id);

  int endCount = 0;
  Future<void>? endGate;
  final starts = <dynamic>[];

  @override
  Future<void> onStart([dynamic arguments = const {}]) async {
    starts.add(arguments);
    await super.onStart(arguments);
  }

  @override
  Future<void> onEnd() async {
    endCount++;
    await endGate;
    await super.onEnd();
  }
}
