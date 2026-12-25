class Court {
  const Court({
    required this.id,
    required this.name,
    required this.area,
    required this.price,
    required this.ownerId,
  });

  final int id;
  final String name;
  final String area;
  final int price;
  final int ownerId;

  factory Court.fromJson(Map<String, dynamic> json) => Court(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String? ?? 'Futsal court',
        area: json['area'] as String? ?? '',
        price: (json['price'] as num).toInt(),
        ownerId: (json['owner_id'] as num?)?.toInt() ?? 0,
      );
}
