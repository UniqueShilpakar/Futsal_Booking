import '../../../core/network/api_client.dart';
import '../domain/court.dart';

class CourtRepository {
  Future<List<Court>> getCourts() async {
    final response = await dio.get<List<dynamic>>('/courts');
    return (response.data ?? [])
        .map((item) => Court.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<List<int>> getBookedHours(int courtId, String date) async {
    final response = await dio.get<List<dynamic>>(
      '/courts/$courtId/booked',
      queryParameters: {'date': date},
    );
    return (response.data ?? []).map((hour) => (hour as num).toInt()).toList();
  }

  Future<void> createCourt({
    required String name,
    required String area,
    required int price,
    required int openHour,
    required int closeHour,
    required int eveningStartHour,
    required int eveningSurcharge,
    required int saturdaySurcharge,
  }) async {
    await dio.post<void>(
      '/courts',
      data: {
        'name': name,
        'area': area,
        'price': price,
        'open_hour': openHour,
        'close_hour': closeHour,
        'evening_start_hour': eveningStartHour,
        'evening_surcharge': eveningSurcharge,
        'saturday_surcharge': saturdaySurcharge,
      },
    );
  }

  Future<void> updateCourt({
    required int courtId,
    required String name,
    required String area,
    required int price,
    required int openHour,
    required int closeHour,
    required int eveningStartHour,
    required int eveningSurcharge,
    required int saturdaySurcharge,
  }) async {
    await dio.put<void>(
      '/courts/$courtId',
      data: {
        'name': name,
        'area': area,
        'price': price,
        'open_hour': openHour,
        'close_hour': closeHour,
        'evening_start_hour': eveningStartHour,
        'evening_surcharge': eveningSurcharge,
        'saturday_surcharge': saturdaySurcharge,
      },
    );
  }

  Future<void> deleteCourt(int courtId) async {
    await dio.delete<void>('/courts/$courtId');
  }
}
