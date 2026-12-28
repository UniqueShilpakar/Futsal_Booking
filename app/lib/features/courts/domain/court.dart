class Court {
  const Court({
    required this.id,
    required this.name,
    required this.area,
    required this.price,
    required this.ownerId,
    required this.openHour,
    required this.closeHour,
    required this.eveningStartHour,
    required this.eveningSurcharge,
    required this.saturdaySurcharge,
  });

  final int id;
  final String name;
  final String area;
  final int price;
  final int ownerId;
  final int openHour;
  final int closeHour;
  final int eveningStartHour;
  final int eveningSurcharge;
  final int saturdaySurcharge;

  int priceAt(DateTime date, int hour) =>
      price +
      (hour >= eveningStartHour ? eveningSurcharge : 0) +
      (date.weekday == DateTime.saturday ? saturdaySurcharge : 0);

  factory Court.fromJson(Map<String, dynamic> json) => Court(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String? ?? 'Futsal court',
        area: json['area'] as String? ?? '',
        price: (json['price'] as num).toInt(),
        ownerId: (json['owner_id'] as num?)?.toInt() ?? 0,
        openHour: (json['open_hour'] as num?)?.toInt() ?? 6,
        closeHour: (json['close_hour'] as num?)?.toInt() ?? 20,
        eveningStartHour: (json['evening_start_hour'] as num?)?.toInt() ?? 17,
        eveningSurcharge: (json['evening_surcharge'] as num?)?.toInt() ?? 0,
        saturdaySurcharge: (json['saturday_surcharge'] as num?)?.toInt() ?? 0,
      );
}
