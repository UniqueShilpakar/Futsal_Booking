import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../data/court_repository.dart';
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
  bool _isLoading = true;
  String? _error;

  List<Court> get _visibleCourts {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _courts;
    return _courts
        .where(
          (court) =>
              court.name.toLowerCase().contains(query) ||
              court.area.toLowerCase().contains(query),
        )
        .toList();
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
      if (mounted) setState(() => _courts = courts);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addCourt() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final area = TextEditingController();
    final price = TextEditingController();
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('List your court'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Court name'),
                validator: (value) =>
                    value == null || value.trim().isEmpty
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
            ],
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
            child: const Text('Add court'),
          ),
        ],
      ),
    );
    if (shouldSave != true || !mounted) {
      name.dispose();
      area.dispose();
      price.dispose();
      return;
    }

    await runWithError(context, () async {
      await _repository.createCourt(
        name: name.text.trim(),
        area: area.text.trim(),
        price: int.parse(price.text),
      );
      if (mounted) showMessage(context, 'Court added successfully.');
      await _loadCourts();
    });
    name.dispose();
    area.dispose();
    price.dispose();
  }

  Future<void> _openCourt(Court court) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SlotsScreen(court: court)),
    );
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
                const SizedBox(height: 28),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isOwner ? 'Your venues' : 'Courts around you',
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
                                : 'Choose a court and get your team together.',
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
                        onPressed: _addCourt,
                        icon: const Icon(Icons.add),
                        label: const Text('Add court'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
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
                const SizedBox(height: 18),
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
                    onAddCourt: _addCourt,
                    onClearSearch: () {
                      _search.clear();
                      setState(() {});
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
                                index: index,
                                isOwner: isOwner,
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
          gradient: const LinearGradient(
            colors: [Color(0xFF0B3D2B), Color(0xFF176B49)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(28),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -34,
              child: Icon(
                Icons.sports_soccer,
                size: 190,
                color: Colors.white.withValues(alpha: 0.08),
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
                          isOwner ? 'FOR VENUE OWNERS' : 'PLAY MORE · BOOK SMARTER',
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
                              ? 'New courts are being added. Check back soon.'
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
    required this.index,
    required this.isOwner,
    required this.onTap,
  });

  final Court court;
  final int index;
  final bool isOwner;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CourtArtwork(index: index),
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
                          const _ListingBadge()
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
  const _CourtArtwork({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    const palettes = [
      [Color(0xFF154E3C), Color(0xFF2A8B61)],
      [Color(0xFF173E54), Color(0xFF347C80)],
      [Color(0xFF45422A), Color(0xFF8A8B46)],
    ];
    final palette = palettes[index % palettes.length];
    return Container(
      height: 132,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: 18,
            top: -22,
            child: Icon(
              Icons.sports_soccer,
              size: 150,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Positioned(
            left: 18,
            top: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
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
            bottom: 16,
            child: Icon(
              Icons.sports,
              color: Color(0xFFD5F477),
              size: 24,
            ),
          ),
        ],
      ),
    );
  }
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
    required this.onAddCourt,
    required this.onClearSearch,
  });

  final bool isOwner;
  final bool hasSearch;
  final VoidCallback onAddCourt;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    final title = hasSearch
        ? 'No courts found'
        : isOwner
            ? 'Your first court starts here'
            : 'No courts listed just yet';
    final message = hasSearch
        ? 'Try another venue name or area.'
        : isOwner
            ? 'Add your venue and make it easier for players to find you.'
            : 'Local venues will show up here as soon as they join.';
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
          if (hasSearch)
            OutlinedButton.icon(
              onPressed: onClearSearch,
              icon: const Icon(Icons.close),
              label: const Text('Clear search'),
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
