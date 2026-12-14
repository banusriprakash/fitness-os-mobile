import 'package:go_router/go_router.dart';

import '../../features/shell/fitness_os_shell.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => const FitnessOsShell(),
    ),
  ],
);
