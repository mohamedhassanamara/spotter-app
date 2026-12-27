import 'package:flutter/material.dart';

/// Every page shown inside a tab's navigator (not the tab's own root screen) goes through this: the page ends above the floating tab bar
/// (and the live workout bar), so its last content and any pinned bottom buttons are never under them. The inset is the bars' height plus the
/// bottom safe area (`MediaQuery.padding.bottom` of the tab shell); the page gets it zeroed, so a screen that adds the inset itself never doubles it.
/// Pages pushed on the root navigator (exercise page, routine editor, ladder, settings...) have no bar and do not use it.
class InTabPage extends StatelessWidget {
  const InTabPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // The page's own ground also behind the bars: without it that strip shows whatever lies under the page.
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: EdgeInsets.only(bottom: mq.padding.bottom),
        child: MediaQuery(
          data: mq.copyWith(padding: mq.padding.copyWith(bottom: 0), viewPadding: mq.viewPadding.copyWith(bottom: 0)),
          child: child,
        ),
      ),
    );
  }
}
