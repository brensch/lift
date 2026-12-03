import 'package:material_ui/material_ui.dart';

/// A sheet's content that scrolls, and closes the sheet when pulled down
/// past its top, as the sheet itself would be dragged: a drag inside a
/// scroll view is the scroll view's, so without this a sheet taller than
/// the screen could only be closed from its handle.
class PullToClose extends StatefulWidget {
  final Widget child;
  const PullToClose({super.key, required this.child});

  @override
  State<PullToClose> createState() => _PullToCloseState();
}

class _PullToCloseState extends State<PullToClose> {
  /// How far it has been pulled past its top in this drag.
  double _pulled = 0;
  bool _closing = false;

  static const _closeAfter = 60.0;

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification) _pulled = 0;
    // Clamping physics: past the top is overscroll, not a bounce.
    if (n is OverscrollNotification &&
        n.overscroll < 0 &&
        n.dragDetails != null) {
      _pulled -= n.overscroll;
      if (_pulled > _closeAfter && !_closing) {
        _closing = true;
        Navigator.of(context).maybePop();
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: widget.child,
      ),
    );
  }
}
