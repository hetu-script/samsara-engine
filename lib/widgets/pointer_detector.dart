import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/gestures.dart';

import 'package:hetu_script/utils/math.dart';

export 'package:flutter/gestures.dart' show PointerHoverEvent;

class TouchDetails {
  int pointer;
  int button;
  Offset startLocalPosition;
  Offset startGlobalPosition;
  Offset currentLocalPosition;
  Offset currentGlobalPosition;

  TouchDetails(
    this.pointer,
    this.button,
    this.startGlobalPosition,
    this.startLocalPosition,
  )   : currentLocalPosition = startLocalPosition,
        currentGlobalPosition = startGlobalPosition;
}

const kMoveTimeDeltaThresholdByMS = 10;

class PointerMoveDetails {
  int timestamp;
  int pointer;
  Offset delta;
  Offset position;
  Offset? localPosition;
  int? button;

  PointerMoveDetails({
    required this.timestamp,
    required this.pointer,
    required this.delta,
    required this.position,
    this.localPosition,
    this.button,
  });
}

class PointerMoveUpdateDetails {
  /// Creates details for a [PointerMoveUpdateDetails].
  ///
  /// The [delta] argument must not be null.
  ///
  /// If [primaryDelta] is non-null, then its value must match one of the
  /// coordinates of [delta] and the other coordinate must be zero.
  ///
  /// The [globalPosition] argument must be provided and must not be null.
  PointerMoveUpdateDetails({
    this.sourceTimeStamp,
    this.delta = Offset.zero,
    this.primaryDelta,
    required this.globalPosition,
    Offset? localPosition,
  })  : assert(
          primaryDelta == null ||
              (primaryDelta == delta.dx && delta.dy == 0.0) ||
              (primaryDelta == delta.dy && delta.dx == 0.0),
        ),
        localPosition = localPosition ?? globalPosition;

  /// Recorded timestamp of the source pointer event that triggered the drag
  /// event.
  ///
  /// Could be null if triggered from proxied events such as accessibility.
  final Duration? sourceTimeStamp;

  /// The amount the pointer has moved in the coordinate space of the event
  /// receiver since the previous update.
  ///
  /// Defaults to zero if not specified in the constructor.
  final Offset delta;

  /// The amount the pointer has moved along the primary axis in the coordinate
  /// space of the event receiver since the previous
  /// update.
  final double? primaryDelta;

  /// The pointer's global position when it triggered this update.
  ///
  /// See also:
  ///
  ///  * [localPosition], which is the [globalPosition] transformed to the
  ///    coordinate space of the event receiver.
  final Offset globalPosition;

  /// The local position in the coordinate system of the event receiver at
  /// which the pointer contacted the screen.
  ///
  /// Defaults to [globalPosition] if not specified in the constructor.
  final Offset localPosition;
}

class MouseScrollDetails {
  /// Creates a [MouseScrollDetails] data object.
  MouseScrollDetails({
    required this.kind,
    required this.scrollDelta,
    this.position = Offset.zero,
    Offset? localPosition,
  }) : localPosition = localPosition ?? position;

  final Offset scrollDelta;

  /// The global position at which the pointer contacted the screen.
  final Offset position;

  /// The local position at which the pointer contacted the screen.
  final Offset localPosition;

  /// The kind of the device that initiated the event.
  final PointerDeviceKind kind;
}

///  A widget that detects gestures.
/// * Supports Tap, Drag(start, update, end), Scale(start, update, end) and Long Press
/// * All callbacks be used simultaneously
///
/// For handle rotate event, please use rotateAngle on onScaleUpdate.
class PointerDetector extends StatefulWidget {
  /// Creates a widget that detects gestures.
  const PointerDetector({
    super.key,
    this.child,
    this.cursor = MouseCursor.defer,
    this.onTapDown,
    this.onTapUp,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.onScaleStart,
    this.onScaleUpdate,
    this.onScaleEnd,
    this.onLongPress,
    this.longPressTickTimeConsider = 400,
    this.onMouseHover,
    // this.onMouseEnter,
    // this.onMouseExit,
    this.onMouseScroll,
    this.onStaleGestureReset,
    this.behavior = HitTestBehavior.deferToChild,
    this.endDragAtWindowEdge = false,
  });

  /// The widget below this widget in the tree.
  final Widget? child;

  final HitTestBehavior behavior;

  final MouseCursor cursor;

  final void Function(int pointer, int button, TapDownDetails details)?
      onTapDown;
  final void Function(int pointer, int button, TapUpDetails details)? onTapUp;

  /// A pointer has contacted the screen with a primary button and has begun to move.
  final void Function(int pointer, int button, DragStartDetails details)?
      onDragStart;

  /// A pointer that is in contact with the screen with a primary button and moving has moved again.
  final void Function(int pointer, int button, DragUpdateDetails details)?
      onDragUpdate;

  /// A pointer that was previously in contact with the screen with a primary
  /// button and moving is no longer in contact with the screen and was moving
  /// at a specific velocity when it stopped contacting the screen.
  final void Function(int pointer, int button, TapUpDetails details)? onDragEnd;

  /// The pointers in contact with the screen have established a focal point and
  /// initial scale of 1.0.
  final void Function(List<TouchDetails> touches, ScaleStartDetails details)?
      onScaleStart;

  /// The pointers in contact with the screen have indicated a new focal point
  /// and/or scale.
  ///
  /// =============================================
  ///
  /// **changedFocusPoint** the current focus point
  ///
  /// **scale** the scale value
  ///
  /// **rotationAngle** the rotate angle in radians - using for rotate
  final void Function(List<TouchDetails> touches, ScaleUpdateDetails details)?
      onScaleUpdate;

  /// The pointers are no longer in contact with the screen.
  final void Function()? onScaleEnd;

  /// A pointer has remained in contact with the screen at the same location for a long period of time
  ///
  /// @param
  final void Function(int pointer, int button, LongPressStartDetails details)?
      onLongPress;

  /// A specific duration to detect long press
  final int longPressTickTimeConsider;

  // final void Function(PointerEnterEvent details)? onMouseEnter;
  final void Function(PointerMoveDetails details)? onMouseHover;
  // final void Function(PointerExitEvent details)? onMouseExit;

  final void Function(MouseScrollDetails details)? onMouseScroll;

  /// 检测到陈旧手势残留时的回调。
  ///
  /// Flutter 桌面端在按住鼠标拖出窗口再回来时，可能为同一次物理按住
  /// 分配新的 pointer id，导致旧 id 的按下/拖动记录永远等不到匹配的
  /// pointerUp 而残留。当本控件在 onPointerDown 入口检测并清理掉
  /// 自身 _touchDetails 中的残留时，会通过此回调通知上层（通常是 Scene），
  /// 让上层也同步清理它自己维护的手势状态（如 tappingDetails、
  /// draggingComponent 等），保证两层状态一致复位。
  final void Function()? onStaleGestureReset;

  /// 拖动中指针离开窗口时，是否自动结束拖动。
  ///
  /// 在 Windows 桌面平台上，按住鼠标按钮拖出窗口客户区时，
  /// 系统会通过 SetCapture 持续向窗口发送 WM_MOUSEMOVE/WM_SETCURSOR，
  /// 可能导致 Flutter 引擎的帧调度（Ticker）被挂起，使 Flame 场景冻结。
  /// 开启此选项后，当拖动中的指针离开本控件区域（即窗口客户区）时，
  /// 会强制触发一次 onDragEnd 并清理拖动状态，从而避免上述问题。
  final bool endDragAtWindowEdge;

  @override
  PointerDetectorState createState() => PointerDetectorState();
}

enum _GestureState {
  pointerDown,
  dragStart,
  scaleStart,
  scalling,
  longPress,
  none,
}

class PointerDetectorState extends State<PointerDetector> {
  final _touchDetails = <TouchDetails>[];
  double _initialScaleDistance = 0;
  _GestureState _gestureState = _GestureState.none;
  Timer? _longPressTimer;
  // var _lastTouchUpPos = const Offset(0, 0);
  PointerMoveDetails? _lastMoveDetail;
  Timer? _lastMoveTimer;
  PointerMoveDetails? _lastHoverDetail;
  Timer? _lastHoverTimer;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      // 不设置 cursor（保持 defer），不干扰内层任何 MouseRegion 的光标决策。
      onExit: (event) {
        if (widget.endDragAtWindowEdge &&
            _gestureState == _GestureState.dragStart &&
            _isOutsideBounds(event.position)) {
          _forceEndDrag(event);
        }
      },
      child: Listener(
        behavior: widget.behavior,
        onPointerDown: onPointerDown,
        onPointerUp: onPointerUp,
        onPointerMove: onPointerMove,
        onPointerCancel: onPointerUp,
        onPointerSignal: onPointerSignal,
        onPointerHover: onMouseHover,
        child: widget.child,
      ),
    );
  }

  void onPointerDown(PointerDownEvent event) {
    // 自愈：Flutter 桌面端在按住鼠标拖出窗口再回来时，
    // 可能为同一次物理按住分配新的 pointer id，
    // 导致旧 id 的 down 记录永远等不到匹配的 up，残留在 _touchDetails 中。
    //
    // 桌面端是单指针设备（一只鼠标），同一时刻物理上只可能有
    // 一个按下序列在进行；因此收到新的 pointerDown 时，
    // _touchDetails 中若仍有记录，必然都是残留，直接清空。
    //（双指缩放等多指手势在桌面端走 PointerPanZoom 事件路径，
    //  不经过这里的 _touchDetails，不受影响。）
    if (_touchDetails.isNotEmpty) {
      _touchDetails.clear();
      _gestureState = _GestureState.none;
      _longPressTimer?.cancel();
      _lastMoveTimer?.cancel();
      _lastMoveTimer = null;
      _lastMoveDetail = null;

      // 同步通知上层清理它自己维护的手势状态，
      // 保证两层状态在同一时刻复位，后续按下不再被旧记录拦截。
      widget.onStaleGestureReset?.call();
    }

    _touchDetails.add(TouchDetails(
        event.pointer, event.buttons, event.position, event.localPosition));

    if (touchCount == 1) {
      _gestureState = _GestureState.pointerDown;
      widget.onTapDown?.call(
          event.pointer,
          event.buttons,
          TapDownDetails(
              globalPosition: event.position,
              localPosition: event.localPosition,
              kind: event.kind));

      if (widget.onLongPress != null) {
        _longPressTimer?.cancel();
        _longPressTimer =
            Timer(Duration(milliseconds: widget.longPressTickTimeConsider), () {
          if (touchCount == 1 && _touchDetails[0].pointer == event.pointer) {
            _gestureState = _GestureState.longPress;
            widget.onLongPress!(
              event.pointer,
              event.buttons,
              LongPressStartDetails(
                  globalPosition: event.position,
                  localPosition: event.localPosition),
            );
          }
        });
      }
    } else if (touchCount == 2) {
      _gestureState = _GestureState.scaleStart;
    } else {
      _gestureState = _GestureState.none;
    }
  }

  void initScaleAndRotate() {
    _initialScaleDistance = (_touchDetails[0].currentLocalPosition -
            _touchDetails[1].currentLocalPosition)
        .distance;
  }

  void onPointerMove(PointerMoveEvent event) {
    // 只跟踪按下的触点：未被 _touchDetails 记录的 move 事件
    //（例如拖动被强制结束后、但物理按键仍按住时的后续移动）直接忽略。
    final isTracked =
        _touchDetails.any((detail) => detail.pointer == event.pointer);

    if (!isTracked) return;

    if (_lastMoveDetail != null) {
      _lastMoveDetail!.delta += event.delta;
      _lastMoveDetail!.position = event.position;
    } else {
      _lastMoveDetail = PointerMoveDetails(
        pointer: event.pointer,
        button: event.buttons,
        timestamp: event.timeStamp.inMilliseconds,
        delta: event.delta,
        position: event.position,
        localPosition: event.localPosition,
      );
      _lastMoveTimer = Timer(
        Duration(milliseconds: kMoveTimeDeltaThresholdByMS),
        () {
          _lastMoveTimer!.cancel();
          _lastMoveTimer = null;
          assert(_lastMoveDetail != null);
          final moveDetail = _lastMoveDetail!;
          _lastMoveDetail = null;

          final touches = _touchDetails
              .where((detail) => detail.pointer == moveDetail.pointer);
          if (touches.isEmpty) return;
          assert(touches.length == 1);
          final touchDetail = touches.first;

          final distance = Offset(
                  touchDetail.currentLocalPosition.dx -
                      moveDetail.localPosition!.dx,
                  touchDetail.currentLocalPosition.dy -
                      moveDetail.localPosition!.dy)
              .distance;

          touchDetail.currentLocalPosition = moveDetail.localPosition!;
          touchDetail.currentGlobalPosition = moveDetail.position;
          _longPressTimer?.cancel();

          switch (_gestureState) {
            case _GestureState.pointerDown:
            case _GestureState.longPress:
              //print('move distance: ' + distance.toString());
              if (distance > 1) {
                _gestureState = _GestureState.dragStart;
                touchDetail.startGlobalPosition = moveDetail.position;
                touchDetail.startLocalPosition = moveDetail.localPosition!;
                widget.onDragStart?.call(
                  moveDetail.pointer,
                  moveDetail.button!,
                  DragStartDetails(
                    sourceTimeStamp:
                        Duration(milliseconds: moveDetail.timestamp),
                    globalPosition: moveDetail.position,
                    localPosition: moveDetail.localPosition,
                  ),
                );
              }
            case _GestureState.dragStart:
              if (widget.onDragUpdate != null) {
                widget.onDragUpdate!(
                  moveDetail.pointer,
                  moveDetail.button!,
                  DragUpdateDetails(
                    sourceTimeStamp:
                        Duration(milliseconds: moveDetail.timestamp),
                    delta: moveDetail.delta,
                    globalPosition: moveDetail.position,
                    localPosition: moveDetail.localPosition,
                  ),
                );
              }
            case _GestureState.scaleStart:
              // 以当前两触点位置作为缩放/旋转的基准，
              // 之后 scalling 状态下不再更新 start 位置。
              for (final detail in _touchDetails) {
                detail.startGlobalPosition = detail.currentGlobalPosition;
                detail.startLocalPosition = detail.currentLocalPosition;
              }
              _gestureState = _GestureState.scalling;
              initScaleAndRotate();
              if (widget.onScaleStart != null) {
                final centerGlobal = (_touchDetails[0].currentGlobalPosition +
                        _touchDetails[1].currentGlobalPosition) /
                    2;
                final centerLocal = (_touchDetails[0].currentLocalPosition +
                        _touchDetails[1].currentLocalPosition) /
                    2;
                widget.onScaleStart!(
                    _touchDetails,
                    ScaleStartDetails(
                        focalPoint: centerGlobal,
                        localFocalPoint: centerLocal));
              }
            case _GestureState.scalling:
              if (widget.onScaleUpdate != null) {
                final rotation =
                    _angleBetweenLines(_touchDetails[0], _touchDetails[1]);
                final newDistance = (_touchDetails[0].currentLocalPosition -
                        _touchDetails[1].currentLocalPosition)
                    .distance;
                final centerGlobal = (_touchDetails[0].currentGlobalPosition +
                        _touchDetails[1].currentGlobalPosition) /
                    2;
                final centerLocal = (_touchDetails[0].currentLocalPosition +
                        _touchDetails[1].currentLocalPosition) /
                    2;
                widget.onScaleUpdate!(
                    _touchDetails,
                    ScaleUpdateDetails(
                        focalPoint: centerGlobal,
                        localFocalPoint: centerLocal,
                        scale: newDistance / _initialScaleDistance,
                        rotation: rotation));
              }
            default:
              touchDetail.startGlobalPosition =
                  touchDetail.currentGlobalPosition;
              touchDetail.startLocalPosition = touchDetail.currentLocalPosition;
          }
        },
      );
    }
  }

  bool _isOutsideBounds(Offset globalPosition) {
    if (!mounted) return false;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return false;
    final localPosition = renderBox.globalToLocal(globalPosition);
    return !(Offset.zero & renderBox.size).contains(localPosition);
  }

  /// 指针离开窗口客户区时强制结束当前拖动：
  /// 触发 onDragEnd 回调并清理所有拖动相关状态。
  ///
  /// [event] 可以是 PointerMoveEvent（旧的边缘检测）或 PointerExitEvent，
  /// 二者都携带有 position/localPosition/kind 信息。
  void _forceEndDrag(PointerEvent event) {
    final touches =
        _touchDetails.where((detail) => detail.pointer == event.pointer);
    if (touches.isEmpty) return;
    final touchDetail = touches.first;

    _gestureState = _GestureState.none;

    widget.onDragEnd?.call(
      event.pointer,
      touchDetail.button,
      TapUpDetails(
        globalPosition: event.position,
        localPosition: event.localPosition,
        kind: event.kind,
      ),
    );

    _touchDetails.removeWhere((detail) => detail.pointer == event.pointer);
    _longPressTimer?.cancel();
    _lastMoveTimer?.cancel();
    _lastMoveTimer = null;
    _lastMoveDetail = null;
  }

  double _angleBetweenLines(TouchDetails f, TouchDetails s) {
    double startAngle = math.atan2(
        f.startLocalPosition.dy - s.startLocalPosition.dy,
        f.startLocalPosition.dx - s.startLocalPosition.dx);
    double currentAngle = math.atan2(
        f.currentLocalPosition.dy - s.currentLocalPosition.dy,
        f.currentLocalPosition.dx - s.currentLocalPosition.dx);

    double angle = degrees(currentAngle - startAngle) % 360;
    if (angle < -180.0) angle += 360.0;
    if (angle > 180.0) angle -= 360.0;
    return radians(angle);
  }

  void onPointerUp(PointerEvent event) {
    // 该 pointer 的记录可能已被 _forceEndDrag 提前清理，
    // 此时后续的 pointerUp 事件直接忽略，不做任何处理。
    final touches =
        _touchDetails.where((detail) => detail.pointer == event.pointer);
    if (touches.isEmpty) return;
    // use the original detail's button information instead
    // because this information will be lost in the pointerUp event.
    final originalDetail = touches.first;
    final tapUpDetail = TapUpDetails(
        globalPosition: event.position,
        localPosition: event.localPosition,
        kind: event.kind);
    if (_gestureState == _GestureState.pointerDown ||
        _gestureState == _GestureState.longPress) {
      widget.onTapUp?.call(event.pointer, originalDetail.button, tapUpDetail);
    } else if (_gestureState == _GestureState.scaleStart ||
        _gestureState == _GestureState.scalling) {
      _gestureState = _GestureState.none;
      widget.onScaleEnd?.call();
    } else if (_gestureState == _GestureState.dragStart) {
      _gestureState = _GestureState.none;
      widget.onDragEnd?.call(event.pointer, event.buttons, tapUpDetail);
    } else if (_gestureState == _GestureState.none && touchCount == 2) {
      _gestureState = _GestureState.scaleStart;
    } else {
      _gestureState = _GestureState.none;
    }

    _touchDetails.removeWhere((detail) => detail.pointer == event.pointer);
    // _lastTouchUpPos = event.localPosition;
  }

  void onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;

    final mouseScrollDetail = MouseScrollDetails(
        scrollDelta: event.scrollDelta,
        position: event.position,
        localPosition: event.localPosition,
        kind: event.kind);
    widget.onMouseScroll?.call(mouseScrollDetail);
  }

  void onMouseHover(PointerHoverEvent event) {
    if (_lastHoverDetail != null) {
      _lastHoverDetail!.delta += event.delta;
      _lastHoverDetail!.position = event.position;
      _lastHoverDetail!.localPosition = event.localPosition;
    } else {
      _lastHoverDetail = PointerMoveDetails(
        pointer: event.pointer,
        timestamp: event.timeStamp.inMilliseconds,
        delta: event.delta,
        position: event.position,
        localPosition: event.localPosition,
      );
      _lastHoverTimer = Timer(
        Duration(milliseconds: kMoveTimeDeltaThresholdByMS),
        () {
          _lastHoverTimer!.cancel();
          _lastHoverTimer = null;
          assert(_lastHoverDetail != null);
          widget.onMouseHover?.call(_lastHoverDetail!);
          _lastHoverDetail = null;
        },
      );
    }
  }

  // void onMouseEnter(PointerEnterEvent event) {
  //   widget.onMouseEnter?.call(event);
  // }

  // void onMouseExit(PointerExitEvent event) {
  //   widget.onMouseExit?.call(event);
  // }

  int get touchCount => _touchDetails.length;
}
