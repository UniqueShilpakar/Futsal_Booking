import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../auth/presentation/login_screen.dart';
import '../../bookings/presentation/bookings_screen.dart';
import '../../courts/presentation/courts_screen.dart';
import '../data/owner_dashboard_repository.dart';
import 'owner_dashboard_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedTab = 0;
  final _notificationRepository = NotificationRepository();
  Timer? _notificationTimer;
  int _unreadNotifications = 0;
  String? _notificationError;
  bool _notificationsInitialized = false;

  @override
  void initState() {
    super.initState();
    _refreshNotifications();
    _notificationTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshNotifications(),
    );
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshNotifications() async {
    try {
      final inbox = await _notificationRepository.load();
      if (!mounted) return;
      final hasNew =
          _notificationsInitialized && inbox.unreadCount > _unreadNotifications;
      setState(() {
        _unreadNotifications = inbox.unreadCount;
        _notificationError = null;
        _notificationsInitialized = true;
      });
      if (hasNew) {
        showMessage(context, 'You have a new notification.');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _notificationError = errorText(error));
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const NotificationsScreen(),
      ),
    );
    if (mounted) await _refreshNotifications();
  }

  Widget get _selectedScreen {
    if (currentRole == 'owner') {
      switch (_selectedTab) {
        case 0:
          return const OwnerDashboardScreen();
        case 1:
          return const CourtsScreen();
        default:
          return const BookingsScreen();
      }
    }
    return _selectedTab == 0 ? const CourtsScreen() : const BookingsScreen();
  }

  Future<void> _signOut() async {
    try {
      await clearSession();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.sports_soccer,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Futsal Booking',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                  ),
                  Text(
                    currentRole == 'owner'
                        ? const [
                            'Owner dashboard',
                            'Manage your venue',
                            'Manage bookings',
                          ][_selectedTab]
                        : _selectedTab == 0
                            ? 'Find your next game'
                            : 'Manage your bookings',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _notificationError ?? 'Notifications',
              onPressed: _openNotifications,
              icon: Badge(
                isLabelVisible:
                    _unreadNotifications > 0 || _notificationError != null,
                label: Text(
                  _notificationError != null ? '!' : '$_unreadNotifications',
                ),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            IconButton(
              tooltip: 'Log out',
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: _selectedScreen,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedTab,
          onDestinationSelected: (index) =>
              setState(() => _selectedTab = index),
          destinations: currentRole == 'owner'
              ? const [
                  NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: 'Dashboard',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.sports_soccer_outlined),
                    selectedIcon: Icon(Icons.sports_soccer),
                    label: 'Courts',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month),
                    label: 'Bookings',
                  ),
                ]
              : const [
                  NavigationDestination(
                    icon: Icon(Icons.sports_soccer_outlined),
                    selectedIcon: Icon(Icons.sports_soccer),
                    label: 'Courts',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month),
                    label: 'Bookings',
                  ),
                ],
        ),
      );
}
