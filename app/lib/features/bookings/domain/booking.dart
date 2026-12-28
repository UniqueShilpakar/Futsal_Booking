import '../../courts/domain/court.dart';

class Booking {
  const Booking({
    required this.id,
    required this.date,
    required this.hour,
    required this.status,
    required this.court,
    required this.amount,
  });

  final int id;
  final String date;
  final int hour;
  final String status;
  final Court court;
  final int amount;

  factory Booking.fromJson(Map<String, dynamic> json) => Booking(
        id: (json['id'] as num).toInt(),
        date: json['date'] as String,
        hour: (json['hour'] as num).toInt(),
        status: json['status'] as String? ?? 'pending',
        court: Court.fromJson(
          Map<String, dynamic>.from(json['court'] as Map),
        ),
        amount: (json['amount'] as num?)?.toInt() ?? 0,
      );
}
