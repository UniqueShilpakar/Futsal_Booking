import '../../../core/network/api_client.dart';
import '../../bookings/domain/booking.dart';

class OwnerDashboard {
  const OwnerDashboard({
    required this.todayBookings,
    required this.pendingCount,
    required this.monthlyEarnings,
  });

  final List<Booking> todayBookings;
  final int pendingCount;
  final int monthlyEarnings;

  factory OwnerDashboard.fromJson(Map<String, dynamic> json) => OwnerDashboard(
        todayBookings: (json['today_bookings'] as List<dynamic>? ?? [])
            .map((item) =>
                Booking.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        pendingCount: (json['pending_count'] as num).toInt(),
        monthlyEarnings: (json['monthly_earnings'] as num).toInt(),
      );
}

class OwnerDashboardRepository {
  Future<OwnerDashboard> load() async {
    final response = await dio.get<Map<String, dynamic>>('/owner/dashboard');
    return OwnerDashboard.fromJson(response.data ?? const {});
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.bookingId,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final int bookingId;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: (json['id'] as num).toInt(),
        bookingId: (json['booking_id'] as num).toInt(),
        title: json['title'] as String,
        body: json['body'] as String,
        isRead: json['read_at'] != null,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class NotificationInbox {
  const NotificationInbox({
    required this.items,
    required this.unreadCount,
  });

  final List<AppNotification> items;
  final int unreadCount;

  factory NotificationInbox.fromJson(Map<String, dynamic> json) =>
      NotificationInbox(
        items: (json['items'] as List<dynamic>? ?? [])
            .map((item) => AppNotification.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
        unreadCount: (json['unread_count'] as num).toInt(),
      );
}

class NotificationRepository {
  Future<NotificationInbox> load() async {
    final response = await dio.get<Map<String, dynamic>>('/notifications');
    return NotificationInbox.fromJson(response.data ?? const {});
  }

  Future<void> markRead(int id) async {
    await dio.put<void>('/notifications/$id/read');
  }
}
