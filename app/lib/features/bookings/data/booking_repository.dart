import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/booking_cache.dart';
import '../domain/booking.dart';

class BookingRepository {
  final BookingCache _cache = BookingCache.instance;

  Future<List<Booking>> getBookings() async {
    try {
      final response = await dio.get<List<dynamic>>('/bookings');
      final data = (response.data ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      await _cache.saveBookings(currentEmail, data);
      return data.map(Booking.fromJson).toList();
    } on DioException catch (error) {
      if (error.response != null) rethrow;
      final cached = await _cache.readBookings(currentEmail);
      if (cached == null) rethrow;
      return cached.map(Booking.fromJson).toList();
    }
  }

  Future<void> createBooking({
    required int courtId,
    required String date,
    required int hour,
  }) async {
    await dio.post<void>(
      '/bookings',
      data: {'court_id': courtId, 'date': date, 'hour': hour},
    );
  }

  Future<void> approveBooking(int bookingId) async {
    await dio.put<void>('/bookings/$bookingId/approve');
  }

  Future<void> rejectBooking(int bookingId) async {
    await dio.put<void>('/bookings/$bookingId/reject');
  }

  Future<void> cancelBooking(int bookingId) async {
    await dio.delete<void>('/bookings/$bookingId');
  }
}
