import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/booking_repository.dart';
import '../domain/booking.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  final _repository = BookingRepository();
  List<Booking> _bookings = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final bookings = await _repository.getBookings();
      if (mounted) setState(() => _bookings = bookings);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _approve(int id) async {
    await runWithError(context, () async {
      await _repository.approveBooking(id);
      await _loadBookings();
    });
  }

  Future<void> _reject(int id) async {
    await runWithError(context, () async {
      await _repository.rejectBooking(id);
      if (mounted) showMessage(context, 'Booking request rejected.');
      await _loadBookings();
    });
  }

  Future<void> _cancel(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: const Text('This will release the selected time slot.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await runWithError(context, () async {
      await _repository.cancelBooking(id);
      await _loadBookings();
    });
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _loadBookings,
        child: _isLoading
            ? ListView(
                children: [
                  SizedBox(height: 220),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _error != null
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 90),
                      const Icon(Icons.cloud_off_outlined, size: 48),
                      const SizedBox(height: 16),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      Center(
                        child: FilledButton.tonal(
                          onPressed: _loadBookings,
                          child: const Text('Try again'),
                        ),
                      ),
                    ],
                  )
                : _bookings.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(30),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFEFC),
                              borderRadius: BorderRadius.circular(26),
                              border:
                                  Border.all(color: const Color(0xFFE5EAE2)),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 78,
                                  height: 78,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F3DF),
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                  child: Icon(
                                    Icons.event_available_outlined,
                                    size: 38,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  'Your next game is waiting',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 7),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 360),
                                  child: Text(
                                    'No bookings yet. Find a court and reserve '
                                    'a time that works for your team.',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F3DF),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.confirmation_number_outlined,
                                  color: Theme.of(context).colorScheme.primary,
                                  size: 27,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '${_bookings.length} '
                                    '${_bookings.length == 1 ? 'booking' : 'bookings'} '
                                    'on your schedule',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final booking in _bookings)
                            Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            booking.court.name,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                        ),
                                        _StatusBadge(status: booking.status),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      booking.court.area,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _BookingInfoPill(
                                          icon: Icons.calendar_today_outlined,
                                          label: booking.date,
                                        ),
                                        _BookingInfoPill(
                                          icon: Icons.access_time_rounded,
                                          label:
                                              '${booking.hour.toString().padLeft(2, '0')}:00',
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Text(
                                          'Rs ${booking.amount > 0 ? booking.amount : booking.court.price}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelLarge,
                                        ),
                                        const Spacer(),
                                        if (currentRole == 'owner' &&
                                            booking.status == 'pending')
                                          TextButton.icon(
                                            onPressed: () =>
                                                _approve(booking.id),
                                            icon: const Icon(
                                              Icons.check_circle_outline,
                                            ),
                                            label: const Text('Approve'),
                                          ),
                                        if (currentRole == 'owner' &&
                                            booking.status == 'pending')
                                          TextButton.icon(
                                            onPressed: () =>
                                                _reject(booking.id),
                                            icon: const Icon(
                                              Icons.block_outlined,
                                              size: 18,
                                            ),
                                            label: const Text('Reject'),
                                          ),
                                        if (booking.status == 'pending' ||
                                            booking.status == 'approved')
                                          TextButton.icon(
                                            onPressed: () =>
                                                _cancel(booking.id),
                                            icon: const Icon(
                                              Icons.close,
                                              size: 18,
                                            ),
                                            label: const Text('Cancel'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
      );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final approved = status == 'approved';
    final rejected = status == 'rejected';
    final cancelled = status == 'cancelled';
    final color = approved
        ? Theme.of(context).colorScheme.primary
        : rejected
            ? Theme.of(context).colorScheme.error
            : cancelled
                ? Theme.of(context).colorScheme.onSurfaceVariant
                : const Color(0xFF9A6500);
    final background = approved
        ? const Color(0xFFE8F3DF)
        : rejected
            ? const Color(0xFFFFE9E7)
            : cancelled
                ? const Color(0xFFE9ECE7)
                : const Color(0xFFFFF1D7);
    final icon = approved
        ? Icons.check_circle_outline
        : rejected
            ? Icons.block_outlined
            : cancelled
                ? Icons.cancel_outlined
                : Icons.hourglass_top_rounded;
    final label = status == 'pending'
        ? 'Awaiting approval'
        : status[0].toUpperCase() + status.substring(1);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingInfoPill extends StatelessWidget {
  const _BookingInfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFF3F5F0),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(label, style: Theme.of(context).textTheme.labelMedium),
            ],
          ),
        ),
      );
}
