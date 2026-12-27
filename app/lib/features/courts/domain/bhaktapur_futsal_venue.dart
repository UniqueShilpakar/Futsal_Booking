class BhaktapurFutsalVenue {
  const BhaktapurFutsalVenue({
    required this.name,
    required this.area,
    required this.latitude,
    required this.longitude,
    required this.osmUrl,
  });

  final String name;
  final String area;
  final double latitude;
  final double longitude;
  final String osmUrl;

  String get mapUrl {
    final query = Uri.encodeComponent(
      '$name Bhaktapur Nepal $latitude,$longitude',
    );
    return 'https://www.google.com/maps/search/?api=1&query=$query';
  }
}

const bhaktapurFutsalVenues = [
  BhaktapurFutsalVenue(
    name: 'Khwopa Futsal',
    area: 'Ghalate · Suryabinayak-6',
    latitude: 27.6622,
    longitude: 85.4235,
    osmUrl: 'https://www.openstreetmap.org/way/322254921',
  ),
  BhaktapurFutsalVenue(
    name: 'Healthy Futsal Pvt. Ltd.',
    area: 'Itabu Road · Suryabinayak-8',
    latitude: 27.6637,
    longitude: 85.4299,
    osmUrl: 'https://www.openstreetmap.org/node/7707028904',
  ),
  BhaktapurFutsalVenue(
    name: 'Bhaktapur Futsal',
    area: 'Srijana Nagar · Suryabinayak-5',
    latitude: 27.6692,
    longitude: 85.4101,
    osmUrl: 'https://www.openstreetmap.org/way/300443067',
  ),
];
