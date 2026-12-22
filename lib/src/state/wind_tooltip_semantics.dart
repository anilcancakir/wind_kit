import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Holds a `WTooltip`'s message in the semantics tree and hands it to the
/// control below, when the tooltip wraps exactly one.
///
/// A tappable control is a semantics boundary, so a `tooltip` annotated above
/// it stays on a node of its own that has no label and no action. The control
/// marks its node with [WindTooltipTarget] instead and carries the message
/// there. Without a target the message is annotated here, as [Semantics] would.
///
/// The hand-over happens between render objects because the host is built
/// before it can know what its child builds.
class WindTooltipSemantics extends StatelessWidget {
  /// The text to expose; empty exposes nothing.
  final String message;

  final Widget child;

  const WindTooltipSemantics({
    super.key,
    required this.message,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return _TooltipHost(
      message: message,
      textDirection: Directionality.maybeOf(context),
      child: _TooltipScope(child: child),
    );
  }
}

/// Marks the semantics node of a control as the one that carries the message
/// of the `WTooltip` around it.
///
/// Place it where its annotation merges into the control's own node: inside a
/// [MergeSemantics], or around a [Semantics] that excludes its descendants.
class WindTooltipTarget extends SingleChildRenderObjectWidget {
  const WindTooltipTarget._({required super.child});

  /// Wraps [child] below a `WTooltip` and returns it as it is anywhere else,
  /// so a control without a tooltip pays only the lookup.
  static Widget wrap(BuildContext context, Widget child) {
    final _TooltipScope? scope = context
        .dependOnInheritedWidgetOfExactType<_TooltipScope>();

    return scope == null ? child : WindTooltipTarget._(child: child);
  }

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTooltipTarget();
}

class _TooltipScope extends InheritedWidget {
  const _TooltipScope({required super.child});

  @override
  bool updateShouldNotify(_TooltipScope oldWidget) => false;
}

class _TooltipHost extends SingleChildRenderObjectWidget {
  final String message;
  final TextDirection? textDirection;

  const _TooltipHost({
    required this.message,
    required this.textDirection,
    required super.child,
  });

  @override
  _RenderTooltipHost createRenderObject(BuildContext context) =>
      _RenderTooltipHost(message, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTooltipHost renderObject,
  ) {
    renderObject.update(message, textDirection);
  }
}

class _RenderTooltipHost extends RenderProxyBox {
  String _message;
  TextDirection? _textDirection;
  _RenderTooltipTarget? _target;

  _RenderTooltipHost(this._message, this._textDirection);

  void update(String message, TextDirection? textDirection) {
    if (message == _message && textDirection == _textDirection) return;

    _message = message;
    _textDirection = textDirection;
    markNeedsSemanticsUpdate();
    _target?.markNeedsSemanticsUpdate();
  }

  void claim(_RenderTooltipTarget target) {
    _target = target;
    markNeedsSemanticsUpdate();
  }

  void release(_RenderTooltipTarget target) {
    if (_target != target) return;

    _target = null;
    markNeedsSemanticsUpdate();
  }

  void annotate(SemanticsConfiguration config) {
    if (_message.isEmpty) return;

    config
      ..tooltip = _message
      ..textDirection = _textDirection;
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_target == null) annotate(config);
  }
}

class _RenderTooltipTarget extends RenderProxyBox {
  _RenderTooltipHost? _host;

  /// A subtree always attaches below its ancestors and any move detaches it
  /// first, so the host found here holds until [detach]. An ancestor that only
  /// starts or stops excluding semantics in place is not seen.
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _host = _findHost()?..claim(this);
    // A move keeps the annotations, and with them the message of the last host.
    markNeedsSemanticsUpdate();
  }

  @override
  void detach() {
    _host?.release(this);
    _host = null;
    super.detach();
  }

  /// The host whose whole child is this control, or null.
  ///
  /// An ancestor with a list or slots of children (a row, a field with a
  /// suffix, the overlay a menu opens in) means the message explains more than
  /// this control. An outer target already carries it, and semantics that are
  /// excluded above this node would lose it.
  _RenderTooltipHost? _findHost() {
    for (
      RenderObject? ancestor = parent;
      ancestor is RenderObjectWithChildMixin;
      ancestor = ancestor.parent
    ) {
      switch (ancestor) {
        case _RenderTooltipHost():
          return ancestor;
        case _RenderTooltipTarget() ||
            RenderExcludeSemantics(excluding: true) ||
            RenderSemanticsAnnotations(excludeSemantics: true):
          return null;
      }
    }

    return null;
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    _host?.annotate(config);
  }
}
