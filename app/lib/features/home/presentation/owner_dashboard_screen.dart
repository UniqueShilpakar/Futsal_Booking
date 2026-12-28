import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/owner_dashboard_repository.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  final _repository = OwnerDashboardRepository();
  OwnerDashboard? _dashboard;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dashboard = await _repository.load();
      if (mounted) setState(() => _dashboard = dashboard);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _dashboard == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _dashboard == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: _load,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }

    final dashboard = _dashboard!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          _MetricCard(
            icon: Icons.pending_actions,
            label: 'Pending bookings',
            value: '${dashboard.pendingCount}',
          ),
          _MetricCard(
            icon: Icons.payments_outlined,
            label: 'Monthly earnings',
            value: 'Rs. ${dashboard.monthlyEarnings}',
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
            child: Text(
              "Today's bookings",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          if (dashboard.todayBookings.isEmpty)
            const Card(
              child: ListTile(title: Text('No bookings for today.')),
            )
          else
            ...dashboard.todayBookings.map(
              (booking) => Card(
                child: ListTile(
                  leading: const Icon(Icons.sports_soccer_outlined),
                  title: Text(booking.court.name),
                  subtitle: Text(
                    '${booking.hour.toString().padLeft(2, '0')}:00'
                    ' · ${booking.status}',
                  ),
                  trailing: Text('Rs. ${booking.amount}'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(label),
          trailing: Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      );
}
