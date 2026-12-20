/// One daily reminder.
///
/// Stored as a JSON list in `app_meta`, so users can have
/// many reminders in one day (morning, afternoon, evening) without schema changes
/// databases.
class Reminder {
  const Reminder({
    required this.id,
    required this.hour,
    required this.minute,
    required this.message,
    this.active = true,
  });

  final String id;
  final int hour;
  final int minute;
  final String message;
  final bool active;

  /// Minutes since midnight; used to sort schedules.
  int get minuteDayThis => hour * 60 + minute;

  Reminder copy({int? hour, int? minute, String? message, bool? active}) =>
      Reminder(
        id: id,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        message: message ?? this.message,
        active: active ?? this.active,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'message': message,
    'active': active,
  };

  /// Reading one entry; `null` if the data is damaged then one entry is defective
  /// does not delete the entire list.
  static Reminder? from(Object? data) {
    if (data is! Map) return null;
    final id = data['id'];
    if (id is! String || id.isEmpty) return null;

    final hour = data['hour'];
    final minute = data['minute'];
    if (hour is! int || minute is! int) return null;

    return Reminder(
      id: id,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
      message: data['message'] is String ? data['message'] as String : '',
      active: data['active'] is bool ? data['active'] as bool : true,
    );
  }
}
