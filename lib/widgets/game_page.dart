import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Pushes a full-screen game page with a visible back button.
void pushGamePage(
  BuildContext context, {
  required String title,
  required Widget body,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: GameAppBar(title: title),
        body: body,
      ),
    ),
  );
}

/// App bar with an explicit back control so it stays visible on web
/// (theme icons are white; a plain surface AppBar made them disappear).
class GameAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final double toolbarHeight;

  const GameAppBar({
    super.key,
    required this.title,
    this.titleWidget,
    this.actions,
    this.toolbarHeight = kToolbarHeight,
  });

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: toolbarHeight,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.white),
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: titleWidget ??
          Text(
            title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
      actions: actions,
      flexibleSpace: const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppTheme.stadiumGradient,
          ),
        ),
      ),
    );
  }
}
