class ScheduledPushNotification {
  final String id;
  final String title;
  final String body;
  final String dailyTime; // e.g. "09:00" or "19:00"
  final bool isEnabled;

  ScheduledPushNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.dailyTime,
    this.isEnabled = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'dailyTime': dailyTime,
      'isEnabled': isEnabled,
    };
  }

  factory ScheduledPushNotification.fromMap(Map<String, dynamic> map) {
    return ScheduledPushNotification(
      id: map['id'] ?? '',
      title: map['title'] ?? '📢 Notification',
      body: map['body'] ?? '',
      dailyTime: map['dailyTime'] ?? '09:00',
      isEnabled: map['isEnabled'] == true,
    );
  }
}
