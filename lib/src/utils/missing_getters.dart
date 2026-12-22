/// The widget types that turned out to have no such getter.
///
/// A flex or a grid reads `className`, `style` and `states` off its children
/// through dynamic access. Finding a getter missing throws, which it would
/// otherwise pay for every foreign child on every build.
class MissingGetters {
  const MissingGetters._();

  static final Set<Type> className = <Type>{};
  static final Set<Type> style = <Type>{};
  static final Set<Type> states = <Type>{};

  /// Asks every type again: a hot reload can give one the getter it lacked.
  static void clear() {
    className.clear();
    style.clear();
    states.clear();
  }
}
