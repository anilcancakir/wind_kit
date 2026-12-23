import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Gives a labelled control a semantics node of its own, so it does not fold
/// into one with the text beside it.
///
/// It stays open, and the control folds upwards as a plain [Semantics] does,
/// where an app's own annotation has to reach it: a boundary here would leave
/// a `Semantics(selected: true)` around the control on a node without a name.
/// The decision needs the ancestors, so it is made between render objects.
class WindControlNode extends SingleChildRenderObjectWidget {
  /// Creates a [WindControlNode].
  const WindControlNode({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderControlNode(Directionality.maybeOf(context));

  /// A `Semantics` that starts to state something usually rebuilds the control
  /// below it, whose answer is otherwise kept. A control it takes from a cached
  /// `child` is not rebuilt and keeps the old answer.
  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderControlNode)
      .._textDirection = Directionality.maybeOf(context)
      ..markNeedsSemanticsUpdate();
  }
}

class _RenderControlNode extends RenderProxyBox {
  _RenderControlNode(this._textDirection);

  TextDirection? _textDirection;

  /// A move to another parent keeps the configuration, and with it the answer
  /// for the last place.
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    // The direction is the control's own anyway. Annotated, this object and
    // not one below it owns the node when two controls in one row keep apart,
    // so a lookup from the control finds its node.
    config
      ..isSemanticBoundary = !_foldsUp()
      ..textDirection = _textDirection;
  }

  /// Whether an ancestor up to the next node has something for this control.
  ///
  /// Directly around it, with no list of children between, that is any node or
  /// annotation: it holds nothing else. Farther out only a state of a control
  /// counts (a selected row with one button in it), since a card or a list
  /// item around a row belongs to the text as well.
  bool _foldsUp() {
    bool alone = true;
    for (
      RenderObject? ancestor = parent;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      if (ancestor is! RenderObjectWithChildMixin) alone = false;

      final SemanticsConfiguration config = SemanticsConfiguration();
      ancestor.describeSemanticsConfiguration(config);
      if (_statesControl(ancestor)) return true;
      if (config.explicitChildNodes) return false;
      if (config.isSemanticBoundary) return alone;
      if (alone && config.hasBeenAnnotated && !_isPlumbing(ancestor)) {
        return true;
      }
    }

    return false;
  }

  /// Whether [ancestor] is the annotation a [Focus] or an [OverlayPortal] (a
  /// tooltip, a menu) adds, which says nothing about what is in it.
  static bool _isPlumbing(RenderObject ancestor) =>
      ancestor is RenderSemanticsAnnotations &&
      (ancestor.properties.focused != null ||
          ancestor.properties.traversalParentIdentifier != null);

  static bool _statesControl(RenderObject ancestor) {
    if (ancestor is! RenderSemanticsAnnotations) return false;

    final SemanticsProperties properties = ancestor.properties;

    return properties.selected != null ||
        properties.toggled != null ||
        properties.checked != null ||
        properties.expanded != null;
  }
}
