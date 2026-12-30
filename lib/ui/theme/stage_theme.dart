import 'package:flutter/material.dart';

class StageTheme {
  StageTheme._();

  static const background = Color(0xFF08080D);
  static const backgroundTop = Color(0xFF171724);
  static const panel = Color(0xFF1A1A28);
  static const panelSoft = Color(0xFF202033);
  static const panelDeep = Color(0xFF101018);
  static const line = Color(0xFF343449);
  static const accent = Color(0xFFFFC857);
  static const accentSoft = Color(0x33FFC857);
  static const accentText = Color(0xFF19160D);
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFC4C1D2);
  static const textMuted = Color(0xFF8E8BA0);
  static const wrong = Color(0xFFFF5147);
  static const correct = Color(0xFF42D392);

  static const gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [backgroundTop, background, Color(0xFF050506)],
  );

  static BoxDecoration panelDecoration({
    double radius = 22,
    Color color = panel,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 24,
          offset: Offset(0, 14),
        ),
      ],
    );
  }

  static ButtonStyle primaryButtonStyle({double height = 54}) {
    return FilledButton.styleFrom(
      backgroundColor: accent,
      foregroundColor: accentText,
      minimumSize: Size(double.infinity, height),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
    );
  }

  static ButtonStyle secondaryButtonStyle({double height = 54}) {
    return OutlinedButton.styleFrom(
      foregroundColor: textPrimary,
      minimumSize: Size(double.infinity, height),
      side: const BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    );
  }
}

class StageScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool resizeToAvoidBottomInset;

  const StageScaffold({
    super.key,
    this.appBar,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.resizeToAvoidBottomInset = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      extendBodyBehindAppBar: true,
      backgroundColor: StageTheme.background,
      appBar: appBar,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: StageTheme.gradient),
        child: SafeArea(
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class StageAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? leading;
  final List<Widget>? actions;

  const StageAppBar({super.key, this.title, this.leading, this.actions});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      leading: leading,
      title: title == null
          ? null
          : Text(
              title!,
              style: const TextStyle(
                color: StageTheme.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
      actions: actions,
    );
  }
}
