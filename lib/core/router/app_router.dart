import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import '../../ui/screens/module_home_screen.dart';
import '../../ui/screens/ear_training_config_screen.dart';
import '../../ui/screens/training_screen.dart';
import '../../ui/screens/result_screen.dart';
import '../../ui/screens/fretboard_screen.dart';
import '../../ui/screens/fretboard_find_note_training_screen.dart';

class AppRouter {
  AppRouter._();

  static const home = '/';
  static const earTraining = '/ear-training';
  static const training = '/training';
  static const result = '/result';
  static const fretboard = '/fretboard';
  static const fretboardTraining = '/fretboard-training';

  static final router = GoRouter(
    initialLocation: home,
    routes: [
      GoRoute(
        path: home,
        builder: (context, state) => const ModuleHomeScreen(),
      ),
      GoRoute(
        path: earTraining,
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const EarTrainingConfigScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      ),
      GoRoute(
        path: training,
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const TrainingScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      ),
      GoRoute(
        path: result,
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const ResultScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      ),
      GoRoute(
        path: fretboard,
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const FretboardScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      ),
      GoRoute(
        path: fretboardTraining,
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const FretboardFindNoteTrainingScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      ),
    ],
  );
}
