import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../bookings/data/booking_repository.dart';
import '../data/court_repository.dart';
import '../domain/court.dart';

class SlotsScreen extends StatefulWidget {
  const SlotsScreen({super.key, required this.court});

  final Court court;

  @override
  State<SlotsScreen> createState() => _SlotsScreenState();
}

class _SlotsScreenState extends State<SlotsScreen> {
  final _courtRepository = CourtRepository();
  final _bookingRepository = BookingRepository();
  DateTime _day = DateTime.now();
  List<int> _bookedHours = [];
  bool _isLoading = true;
  String? _error;

  String get _date => '${_day.year.toString().padLeft(4, '0')}-'
      '${_day.month.toString().padLeft(2, '0')}-'
      '${_day.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _loadBookedHours();
  }

  Future<void> _loadBookedHours() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final hours = await _courtRepository.getBookedHours(
        widget.court.id,
        _date,
      );
      if (mounted) setState(() => _bookedHours = hours);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isPastHour(int hour) {
    final now = DateTime.now();
    final selectedDay = DateTime(_day.year, _day.month, _day.day);
    final today = DateTime(now.year, now.month, now.day);
    return selectedDay.isBefore(today) ||
        (selectedDay == today && hour <= now.hour);
  }

  Future<void> _chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return;
    setState(() {
      _day = date;
      _bookedHours = [];
    });
    await _loadBookedHours();
  }

  Future<void> _book(int hour) async {
    await runWithError(context, () async {
      await _bookingRepository.createBooking(
        courtId: widget.court.id,
        date: _date,
        hour: hour,
      );
      if (!mounted) return;
      showMessage(context, 'Request sent. Awaiting approval.');
      await _loadBookedHours();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            'Book a court',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
              children: [
                _CourtBookingBanner(court: widget.court),
                const SizedBox(height: 24),
                Text(
                  'Choose your game day',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: _chooseDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F3DF),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              Icons.calendar_month_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SELECTED DATE',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                      ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _date,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.edit_calendar_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pick a time',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Open ${widget.court.openHour.toString().padLeft(2, '0')}:00 · '
                      'Last start ${widget.court.closeHour.toString().padLeft(2, '0')}:00',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(42),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.cloud_off_outlined),
                      title: Text(_error!),
                      trailing: IconButton(
                        tooltip: 'Retry',
                        onPressed: _loadBookedHours,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (var hour = widget.court.openHour;
                          hour <= widget.court.closeHour;
                          hour++)
                        _TimeSlot(
                          hour: hour,
                          booked: _bookedHours.contains(hour),
                          past: _isPastHour(hour),
                          price: widget.court.priceAt(_day, hour),
                          onPressed: () => _book(hour),
                        ),
                    ],
                  ),
                const SizedBox(height: 18),
                const Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: [
                    _Legend(color: Color(0xFF136B45), label: 'Available'),
                    _Legend(color: Color(0xFFD9DED7), label: 'Unavailable'),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Your booking request will be sent to the venue owner.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _CourtBookingBanner extends StatelessWidget {
  const _CourtBookingBanner({required this.court});

  final Court court;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0B3D2B), Color(0xFF176B49)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(26),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -20,
              top: -34,
              child: Icon(
                Icons.sports_soccer,
                size: 190,
                color: Colors.white.withValues(alpha: 0.1),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'COURT DETAILS',
                  style: TextStyle(
                    color: Color(0xFFD5F477),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  court.name,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: Color(0xFFD5F477),
                      size: 18,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      court.area,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Rs ${court.price} / hour',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: const Color(0xFFD5F477),
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _TimeSlot extends StatelessWidget {
  const _TimeSlot({
    required this.hour,
    required this.booked,
    required this.past,
    required this.price,
    required this.onPressed,
  });

  final int hour;
  final bool booked;
  final bool past;
  final int price;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final unavailable = booked || past;
    final status = booked
        ? 'Booked'
        : past
            ? 'Passed'
            : 'Available';
    final color = unavailable
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : Theme.of(context).colorScheme.primary;
    return Material(
      color: unavailable ? const Color(0xFFE9ECE7) : const Color(0xFFE7F3E5),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: unavailable ? null : onPressed,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 102,
          height: 80,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                unavailable ? Icons.lock_outline : Icons.access_time_rounded,
                size: 17,
                color: color,
              ),
              const SizedBox(height: 3),
              Text(
                '${hour.toString().padLeft(2, '0')}:00',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
              ),
              Text(
                status,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: color,
                    ),
              ),
              if (!unavailable)
                Text(
                  'Rs $price',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label),
        ],
      );
}
