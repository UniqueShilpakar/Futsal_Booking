import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/owner_dashboard_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _repository = NotificationRepository();
  NotificationInbox? _inbox;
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
      final inbox = await _repository.load();
      if (mounted) setState(() => _inbox = inbox);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(AppNotification notification) async {
    try {
      await _repository.markRead(notification.id);
      await _load();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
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
                  )
                : _inbox!.items.isEmpty
                    ? const Center(child: Text('No notifications yet.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: _inbox!.items.length,
                          itemBuilder: (context, index) {
                            final notification = _inbox!.items[index];
                            return ListTile(
                              leading: Icon(
                                notification.isRead
                                    ? Icons.notifications_none
                                    : Icons.notifications_active_outlined,
                              ),
                              title: Text(notification.title),
                              subtitle: Text(
                                '${notification.body}\n'
                                '${notification.createdAt.toLocal()}',
                              ),
                              isThreeLine: true,
                              trailing: notification.isRead
                                  ? null
                                  : IconButton(
                                      tooltip: 'Mark as read',
                                      onPressed: () => _markRead(notification),
                                      icon: const Icon(
                                        Icons.mark_email_read_outlined,
                                      ),
                                    ),
                            );
                          },
                        ),
                      ),
      );
}
