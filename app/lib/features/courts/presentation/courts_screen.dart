import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/booking_cache.dart';
import '../data/court_repository.dart';
import '../domain/bhaktapur_futsal_venue.dart';
import '../domain/court.dart';
import 'slots_screen.dart';

class CourtsScreen extends StatefulWidget {
  const CourtsScreen({super.key});

  @override
  State<CourtsScreen> createState() => _CourtsScreenState();
}

class _CourtsScreenState extends State<CourtsScreen> {
  final _repository = CourtRepository();
  final _search = TextEditingController();
  List<Court> _courts = [];
  Set<int> _savedCourtIds = {};
  bool _isLoading = true;
  bool _showSavedOnly = false;
  bool _sortByPrice = false;
  String? _error;

  List<Court> get _visibleCourts {
    final query = _search.text.trim().toLowerCase();
    final visible = _courts.where((court) {
      final matchesQuery = query.isEmpty ||
          court.name.toLowerCase().contains(query) ||
          court.area.toLowerCase().contains(query);
      final matchesSaved = !_showSavedOnly || _savedCourtIds.contains(court.id);
      return matchesQuery && matchesSaved;
    }).toList();
    if (_sortByPrice) visible.sort((a, b) => a.price.compareTo(b.price));
    return visible;
  }

  @override
  void initState() {
    super.initState();
    _loadCourts();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadCourts() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final courts = await _repository.getCourts();
      final savedIds = await BookingCache.instance.readSavedCourtIds(
        currentEmail,
      );
      if (mounted) {
        setState(() {
          _courts = courts;
          _savedCourtIds = savedIds;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _editCourt([Court? existing]) async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: existing?.name ?? '');
    final area = TextEditingController(text: existing?.area ?? '');
    final price = TextEditingController(
      text: existing == null ? '' : '${existing.price}',
    );
    final eveningSurcharge = TextEditingController(
      text: '${existing?.eveningSurcharge ?? 0}',
    );
    final saturdaySurcharge = TextEditingController(
      text: '${existing?.saturdaySurcharge ?? 0}',
    );
    var openHour = existing?.openHour ?? 6;
    var closeHour = existing?.closeHour ?? 20;
    var eveningStartHour = existing?.eveningStartHour ?? 17;
    final openHours = List<int>.generate(24, (index) => index);
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null ? 'List your court' : 'Edit your court'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 420,
            height: 480,
            child: ListView(
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Court name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a court name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: area,
                  decoration: const InputDecoration(labelText: 'Area or city'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a location'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Price per hour (Rs)',
                  ),
                  validator: (value) {
                    final amount = int.tryParse(value ?? '');
                    return amount == null || amount <= 0
                        ? 'Enter a price above zero'
                        : null;
                  },
                ),
                const SizedBox(height: 12),
                StatefulBuilder(
                  builder: (context, setDialogState) => Column(
                    children: [
                      DropdownButtonFormField<int>(
                        initialValue: openHour,
                        decoration:
                            const InputDecoration(labelText: 'Opening time'),
                        items: openHours
                            .map((hour) => DropdownMenuItem(
                                  value: hour,
                                  child: Text(
                                    '${hour.toString().padLeft(2, '0')}:00',
                                  ),
                                ))
                            .toList(),
                        onChanged: (value) => setDialogState(() {
                          openHour = value!;
                          if (eveningStartHour < openHour) {
                            eveningStartHour = openHour;
                          }
                          if (closeHour < openHour) closeHour = openHour;
                        }),
                      ),
                      DropdownButtonFormField<int>(
                        initialValue: closeHour,
                        decoration: const InputDecoration(
                          labelText: 'Last bookable hour',
                        ),
                        items: openHours
                            .where((hour) => hour >= openHour)
                            .map((hour) => DropdownMenuItem(
                                  value: hour,
                                  child: Text(
                                    '${hour.toString().padLeft(2, '0')}:00',
                                  ),
                                ))
                            .toList(),
                        onChanged: (value) => setDialogState(() {
                          closeHour = value!;
                          if (eveningStartHour > closeHour) {
                            eveningStartHour = closeHour;
                          }
                        }),
                      ),
                      DropdownButtonFormField<int>(
                        initialValue: eveningStartHour,
                        decoration: const InputDecoration(
                          labelText: 'Evening rate starts',
                        ),
                        items: openHours
                            .where(
                                (hour) => hour >= openHour && hour <= closeHour)
                            .map((hour) => DropdownMenuItem(
                                  value: hour,
                                  child: Text(
                                    '${hour.toString().padLeft(2, '0')}:00',
                                  ),
                                ))
                            .toList(),
                        onChanged: (value) =>
                            setDialogState(() => eveningStartHour = value!),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: eveningSurcharge,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Evening surcharge per hour (Rs)',
                  ),
                  validator: _validateSurcharge,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: saturdaySurcharge,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Saturday surcharge per hour (Rs)',
                  ),
                  validator: _validateSurcharge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Surcharges are added to the base price. The evening rate '
                  'also applies on Saturdays.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text(existing == null ? 'Add court' : 'Save changes'),
          ),
        ],
      ),
    );
    if (shouldSave != true || !mounted) {
      name.dispose();
      area.dispose();
      price.dispose();
      eveningSurcharge.dispose();
      saturdaySurcharge.dispose();
      return;
    }

    await runWithError(context, () async {
      if (existing == null) {
        await _repository.createCourt(
          name: name.text.trim(),
          area: area.text.trim(),
          price: int.parse(price.text),
          openHour: openHour,
          closeHour: closeHour,
          eveningStartHour: eveningStartHour,
          eveningSurcharge: int.parse(eveningSurcharge.text),
          saturdaySurcharge: int.parse(saturdaySurcharge.text),
        );
      } else {
        await _repository.updateCourt(
          courtId: existing.id,
          name: name.text.trim(),
          area: area.text.trim(),
          price: int.parse(price.text),
          openHour: openHour,
          closeHour: closeHour,
          eveningStartHour: eveningStartHour,
          eveningSurcharge: int.parse(eveningSurcharge.text),
          saturdaySurcharge: int.parse(saturdaySurcharge.text),
        );
      }
      if (mounted) {
        showMessage(
          context,
          existing == null ? 'Court added successfully.' : 'Court updated.',
        );
      }
      await _loadCourts();
    });
    name.dispose();
    area.dispose();
    price.dispose();
    eveningSurcharge.dispose();
    saturdaySurcharge.dispose();
  }

  String? _validateSurcharge(String? value) {
    final amount = int.tryParse(value ?? '');
    return amount == null || amount < 0 ? 'Enter zero or more' : null;
  }

  Future<void> _deleteCourt(Court court) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this court?'),
        content: Text(
          '${court.name} will no longer appear in court search. '
          'Existing booking history will be kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep court'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove court'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await runWithError(context, () async {
      await _repository.deleteCourt(court.id);
      if (mounted) showMessage(context, 'Court removed. Booking history kept.');
      await _loadCourts();
    });
  }

  Future<void> _openCourt(Court court) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SlotsScreen(court: court)),
    );
  }

  Future<void> _toggleSaved(Court court) async {
    final shouldSave = !_savedCourtIds.contains(court.id);
    await runWithError(context, () async {
      await BookingCache.instance.setCourtSaved(
        email: currentEmail,
        courtId: court.id,
        saved: shouldSave,
      );
      if (!mounted) return;
      setState(() {
        if (shouldSave) {
          _savedCourtIds.add(court.id);
        } else {
          _savedCourtIds.remove(court.id);
        }
      });
      showMessage(
        context,
        shouldSave
            ? 'Court saved to your favourites.'
            : 'Court removed from saved.',
      );
    });
  }

  Future<void> _openMap(BhaktapurFutsalVenue venue) async {
    await runWithError(context, () async {
      final opened = await launchUrl(
        Uri.parse(venue.mapUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        showMessage(context, 'Could not open Maps on this device.');
      }
    });
  }

  Future<void> _openOsmRecord(BhaktapurFutsalVenue venue) async {
    await runWithError(context, () async {
      final opened = await launchUrl(
        Uri.parse(venue.osmUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        showMessage(context, 'Could not open the OpenStreetMap record.');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleCourts = _visibleCourts;
    final isOwner = currentRole == 'owner';
    return RefreshIndicator(
      onRefresh: _loadCourts,
      child: _isLoading
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 180),
                const Center(child: CircularProgressIndicator()),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
              children: [
                _DiscoveryBanner(
                  isOwner: isOwner,
                  courtCount: _courts.length,
                ),
                if (!isOwner) ...[
                  const SizedBox(height: 26),
                  _sectionHeading(
                    context,
                    'Near Bhaktapur',
                    'Local places to explore',
                  ),
                  const SizedBox(height: 12),
                  _NearbyVenuesSection(
                    onOpenMap: _openMap,
                    onOpenOsmRecord: _openOsmRecord,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Names and locations from OpenStreetMap. Photos are '
                    'illustrative, not photos of these specific venues.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse('https://www.openstreetmap.org/copyright'),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new, size: 15),
                      label: const Text('OpenStreetMap contributors'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        textStyle: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isOwner ? 'Your venues' : 'Bookable on this app',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isOwner
                                ? 'Keep your listings ready for players.'
                                : 'Courts listed by owners using Futsal Booking.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (isOwner) ...[
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: () => _editCourt(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add court'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by court or area',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                if (!isOwner) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('All courts'),
                        selected: !_showSavedOnly,
                        onSelected: (_) =>
                            setState(() => _showSavedOnly = false),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.favorite_border, size: 17),
                        label: Text('Saved (${_savedCourtIds.length})'),
                        selected: _showSavedOnly,
                        onSelected: (_) =>
                            setState(() => _showSavedOnly = true),
                      ),
                      FilterChip(
                        avatar: Icon(
                          _sortByPrice ? Icons.arrow_upward : Icons.swap_vert,
                          size: 17,
                        ),
                        label: Text(
                          _sortByPrice ? 'Price: low to high' : 'Sort by price',
                        ),
                        selected: _sortByPrice,
                        onSelected: (selected) =>
                            setState(() => _sortByPrice = selected),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (_error != null)
                  _NoticePanel(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load courts',
                    message: _error!,
                    action: OutlinedButton.icon(
                      onPressed: _loadCourts,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                  )
                else if (visibleCourts.isEmpty)
                  _EmptyCourts(
                    isOwner: isOwner,
                    hasSearch: _search.text.trim().isNotEmpty,
                    showSavedOnly: _showSavedOnly,
                    onAddCourt: () => _editCourt(),
                    onClearSearch: () {
                      _search.clear();
                      setState(() {
                        _showSavedOnly = false;
                        _sortByPrice = false;
                      });
                    },
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      '${visibleCourts.length} '
                      '${visibleCourts.length == 1 ? 'court' : 'courts'} '
                      'available',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 1080
                          ? 3
                          : constraints.maxWidth >= 680
                              ? 2
                              : 1;
                      const gap = 16.0;
                      final cardWidth =
                          (constraints.maxWidth - gap * (columns - 1)) /
                              columns;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (var index = 0;
                              index < visibleCourts.length;
                              index++)
                            SizedBox(
                              width: cardWidth,
                              child: _CourtCard(
                                court: visibleCourts[index],
                                isOwner: isOwner,
                                isSaved: _savedCourtIds
                                    .contains(visibleCourts[index].id),
                                onEdit: () => _editCourt(visibleCourts[index]),
                                onDelete: () =>
                                    _deleteCourt(visibleCourts[index]),
                                onToggleSaved: isOwner
                                    ? null
                                    : () => _toggleSaved(visibleCourts[index]),
                                onTap: isOwner
                                    ? null
                                    : () => _openCourt(visibleCourts[index]),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
    );
  }
}

Widget _sectionHeading(BuildContext context, String title, String subtitle) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );

class _DiscoveryBanner extends StatelessWidget {
  const _DiscoveryBanner({
    required this.isOwner,
    required this.courtCount,
  });

  final bool isOwner;
  final int courtCount;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 188),
        decoration: BoxDecoration(
          image: const DecorationImage(
            image: AssetImage('assets/images/futsal_court.jpg'),
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          borderRadius: BorderRadius.circular(28),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xEB082D20),
                      Color(0xB8175439),
                      Color(0x60175439),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        child: Text(
                          isOwner
                              ? 'FOR VENUE OWNERS'
                              : 'BHAKTAPUR · PLAY MORE',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: const Color(0xFFD5F477),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                  ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isOwner
                          ? 'Bring your court\nto the game.'
                          : 'Your next game\nstarts here.',
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                                letterSpacing: -0.8,
                              ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isOwner
                          ? 'List your venue and welcome more players.'
                          : courtCount == 0
                              ? 'Discover Bhaktapur venues and find bookable courts.'
                              : '$courtCount ${courtCount == 1 ? 'court' : 'courts'} ready for your next match.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _CourtCard extends StatelessWidget {
  const _CourtCard({
    required this.court,
    required this.isOwner,
    required this.isSaved,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleSaved,
    required this.onTap,
  });

  final Court court;
  final bool isOwner;
  final bool isSaved;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onToggleSaved;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CourtArtwork(
                isSaved: isSaved,
                onToggleSaved: onToggleSaved,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      court.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 17,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            court.area,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PRICE PER HOUR',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Rs ${court.price}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        if (isOwner)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const _ListingBadge(),
                              PopupMenuButton<String>(
                                tooltip: 'Court actions',
                                onSelected: (action) {
                                  if (action == 'edit') onEdit();
                                  if (action == 'delete') onDelete();
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.edit_outlined),
                                      title: Text('Edit court'),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.delete_outline),
                                      title: Text('Remove court'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          )
                        else
                          FilledButton.tonalIcon(
                            onPressed: onTap,
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: const Text('Book a slot'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _CourtArtwork extends StatelessWidget {
  const _CourtArtwork({
    required this.isSaved,
    required this.onToggleSaved,
  });

  final bool isSaved;
  final VoidCallback? onToggleSaved;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 132,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/futsal_court.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0x8A10291E), Colors.transparent],
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            top: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.38),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text(
                  'FUTSAL COURT',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 18,
            bottom: 14,
            child: Text(
              'ILLUSTRATIVE COURT PHOTO',
              style: TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
          ),
          if (onToggleSaved != null)
            Positioned(
              right: 12,
              top: 12,
              child: IconButton.filled(
                tooltip: isSaved ? 'Remove from saved' : 'Save court',
                onPressed: onToggleSaved,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.94),
                  foregroundColor: isSaved
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.primary,
                ),
                icon: Icon(
                  isSaved ? Icons.favorite : Icons.favorite_border,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NearbyVenuesSection extends StatelessWidget {
  const _NearbyVenuesSection({
    required this.onOpenMap,
    required this.onOpenOsmRecord,
  });

  final Future<void> Function(BhaktapurFutsalVenue) onOpenMap;
  final Future<void> Function(BhaktapurFutsalVenue) onOpenOsmRecord;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 300,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: bhaktapurFutsalVenues.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, index) {
            final venue = bhaktapurFutsalVenues[index];
            return SizedBox(
              width: 276,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 124,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/images/futsal_court.jpg',
                            fit: BoxFit.cover,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Color(0x0010291E),
                                  Color(0x7510291E),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'ILLUSTRATIVE PHOTO',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              venue.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              venue.area,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const Spacer(),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => onOpenMap(venue),
                                icon: const Icon(
                                  Icons.map_outlined,
                                  size: 17,
                                ),
                                label: const Text('Photos & directions'),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 9),
                                  textStyle:
                                      Theme.of(context).textTheme.labelMedium,
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: () => onOpenOsmRecord(venue),
                                style: TextButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 2),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('OpenStreetMap source'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _ListingBadge extends StatelessWidget {
  const _ListingBadge();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFE8F3DF),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Your listing',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      );
}

class _EmptyCourts extends StatelessWidget {
  const _EmptyCourts({
    required this.isOwner,
    required this.hasSearch,
    required this.showSavedOnly,
    required this.onAddCourt,
    required this.onClearSearch,
  });

  final bool isOwner;
  final bool hasSearch;
  final bool showSavedOnly;
  final VoidCallback onAddCourt;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    final title = showSavedOnly && !hasSearch
        ? 'No saved courts yet'
        : hasSearch
            ? 'No courts found'
            : isOwner
                ? 'Your first court starts here'
                : 'No bookable courts yet';
    final message = showSavedOnly && !hasSearch
        ? 'Tap the heart on a court to keep it here for later.'
        : hasSearch
            ? 'Try another venue name or area.'
            : isOwner
                ? 'Add your venue and make it easier for players to find you.'
                : 'Nearby Bhaktapur venues are shown above. Bookings will be '
                    'available here when a venue joins the app.';
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 30),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEFC),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE5EAE2)),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F3DF),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              hasSearch
                  ? Icons.search_off_rounded
                  : Icons.sports_soccer_rounded,
              size: 38,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          const SizedBox(height: 18),
          if (hasSearch || showSavedOnly)
            OutlinedButton.icon(
              onPressed: onClearSearch,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Clear filters'),
            )
          else if (isOwner)
            FilledButton.icon(
              onPressed: onAddCourt,
              icon: const Icon(Icons.add),
              label: const Text('Add your first court'),
            ),
        ],
      ),
    );
  }
}

class _NoticePanel extends StatelessWidget {
  const _NoticePanel({
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFEFC),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE5EAE2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 34, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            action,
          ],
        ),
      );
}
