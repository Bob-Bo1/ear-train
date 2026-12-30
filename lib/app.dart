import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';

class EarTrainApp extends StatelessWidget {
  const EarTrainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '吉他学习助手',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      routerConfig: AppRouter.router,
    );
  }
}
