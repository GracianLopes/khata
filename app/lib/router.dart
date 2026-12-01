import 'package:go_router/go_router.dart';

import 'app_shell.dart';
import 'features/auth/auth_screen.dart';
import 'features/contacts/contact_detail_screen.dart';
import 'features/contacts/contact_edit_screen.dart';
import 'features/contacts/contacts_screen.dart';
import 'features/dues/dues_screen.dart';
import 'features/home/home_screen.dart';
import 'features/settings/profile_edit_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/transactions/transaction_detail_screen.dart';
import 'features/transactions/transaction_edit_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/contacts',
              builder: (context, state) => const ContactsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/dues',
              builder: (context, state) => const DuesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/contact/new',
      builder: (context, state) => const ContactEditScreen(),
    ),
    GoRoute(
      path: '/contact/:id',
      builder: (context, state) =>
          ContactDetailScreen(contactId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/contact/:id/edit',
      builder: (context, state) =>
          ContactEditScreen(contactId: state.pathParameters['id']),
    ),
    GoRoute(
      path: '/contact/:id/transaction/new',
      builder: (context, state) => TransactionEditScreen(
        contactId: state.pathParameters['id']!,
      ),
    ),
    GoRoute(
      path: '/transaction/:id',
      builder: (context, state) =>
          TransactionDetailScreen(transactionId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/transaction/:id/edit',
      builder: (context, state) => TransactionEditScreen(
        transactionId: state.pathParameters['id'],
      ),
    ),
    GoRoute(
      path: '/settings/profile',
      builder: (context, state) => const ProfileEditScreen(),
    ),
    GoRoute(
      path: '/auth',
      builder: (context, state) => const AuthScreen(),
    ),
  ],
);
