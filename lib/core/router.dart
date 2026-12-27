import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/activity/notification_settings_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/profile_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/expenses/expense_detail_screen.dart';
import '../features/expenses/expense_form_screen.dart';
import '../features/groups/create_group_screen.dart';
import '../features/groups/group_detail_screen.dart';
import '../features/groups/group_service.dart';
import '../features/groups/home_screen.dart';
import '../features/groups/join_group_screen.dart';
import '../features/groups/join_invite_screen.dart';
import '../features/groups/members_screen.dart';

class AuthStateNotifier extends ChangeNotifier {
  late final StreamSubscription<User?> _subscription;
  User? _user;

  AuthStateNotifier({FirebaseAuth? auth}) {
    final firebaseAuth = auth ?? FirebaseAuth.instance;
    _user = firebaseAuth.currentUser;
    _subscription = firebaseAuth.authStateChanges().listen((user) {
      _user = user;
      notifyListeners();
    });
  }

  bool get isLoggedIn => _user != null;

  String? pendingLocation;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

const Set<String> _publicPaths = {'/login', '/register', '/forgot-password'};

GoRouter createRouter(AuthStateNotifier authState) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: authState,
    redirect: (context, state) {
      final isPublic = _publicPaths.contains(state.matchedLocation);
      if (!authState.isLoggedIn) {
        if (isPublic) return null;
        if (state.matchedLocation != '/') {
          authState.pendingLocation = state.uri.toString();
        }
        return '/login';
      }
      if (isPublic) {
        final pending = authState.pendingLocation;
        authState.pendingLocation = null;
        return pending ?? '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/join/:code',
        builder: (context, state) =>
            JoinInviteScreen(code: state.pathParameters['code']!),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: 'settings',
            builder: (context, state) => const _SettingsRoute(),
          ),
          GoRoute(
            path: 'groups/create',
            builder: (context, state) => const CreateGroupScreen(),
          ),
          GoRoute(
            path: 'groups/join',
            builder: (context, state) => const JoinGroupScreen(),
          ),
          GoRoute(
            path: 'groups/:id',
            builder: (context, state) =>
                GroupDetailScreen(groupId: state.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'members',
                builder: (context, state) =>
                    MembersScreen(groupId: state.pathParameters['id']!),
              ),
              GoRoute(
                path: 'expenses/add',
                builder: (context, state) => ExpenseFormScreen(
                  groupId: state.pathParameters['id']!,
                ),
              ),
              GoRoute(
                path: 'expenses/:expenseId',
                builder: (context, state) => ExpenseDetailScreen(
                  groupId: state.pathParameters['id']!,
                  expenseId: state.pathParameters['expenseId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => ExpenseFormScreen(
                      groupId: state.pathParameters['id']!,
                      expenseId: state.pathParameters['expenseId'],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: const Center(child: Text('Không tìm thấy trang.')),
    ),
  );
}

class _SettingsRoute extends StatefulWidget {
  const _SettingsRoute();

  @override
  State<_SettingsRoute> createState() => _SettingsRouteState();
}

class _SettingsRouteState extends State<_SettingsRoute> {
  late final Future<int> _totalOwed;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _totalOwed = GroupService.instance.totalOwed(uid);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _totalOwed,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return NotificationSettingsScreen(currentTotalOwed: snap.data ?? 0);
      },
    );
  }
}
