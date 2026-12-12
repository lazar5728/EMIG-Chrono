import 'package:cloud_firestore/cloud_firestore.dart';

class ScheduledSession {
  const ScheduledSession({
    required this.id,
    required this.classId,
    required this.className,
    required this.subjectId,
    required this.subjectName,
    required this.teacherId,
    required this.teacherName,
    required this.roomId,
    required this.roomName,
    required this.startAt,
    required this.endAt,
    this.cancelled = false,
    this.previousRoomName,
  });

  final String id;
  final String classId;
  final String className;
  final String subjectId;
  final String subjectName;
  final String teacherId;
  final String teacherName;
  final String roomId;
  final String roomName;
  final DateTime startAt;
  final DateTime endAt;
  final bool cancelled;
  final String? previousRoomName;

  ScheduledSession copyWith({
    String? roomId,
    String? roomName,
    DateTime? startAt,
    DateTime? endAt,
    bool? cancelled,
    String? previousRoomName,
    bool clearPreviousRoomName = false,
  }) {
    return ScheduledSession(
      id: id,
      classId: classId,
      className: className,
      subjectId: subjectId,
      subjectName: subjectName,
      teacherId: teacherId,
      teacherName: teacherName,
      roomId: roomId ?? this.roomId,
      roomName: roomName ?? this.roomName,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      cancelled: cancelled ?? this.cancelled,
      previousRoomName: clearPreviousRoomName
          ? null
          : previousRoomName ?? this.previousRoomName,
    );
  }

  Duration get duration => endAt.difference(startAt);

  String get dateKey =>
      '${startAt.year.toString().padLeft(4, '0')}-'
      '${startAt.month.toString().padLeft(2, '0')}-'
      '${startAt.day.toString().padLeft(2, '0')}';

  String get timeRange => '${_time(startAt)} - ${_time(endAt)}';

  static String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  factory ScheduledSession.fromMap(String id, Map<String, dynamic> data) {
    return ScheduledSession(
      id: id,
      classId: data['classId'] as String? ?? '',
      className: data['className'] as String? ?? '',
      subjectId: data['subjectId'] as String? ?? '',
      subjectName: data['subjectName'] as String? ?? '',
      teacherId: data['teacherId'] as String? ?? '',
      teacherName: data['teacherName'] as String? ?? '',
      roomId: data['roomId'] as String? ?? '',
      roomName: data['roomName'] as String? ?? '',
      startAt: _dateTime(data['startAt']),
      endAt: _dateTime(data['endAt']),
      cancelled: data['cancelled'] as bool? ?? false,
      previousRoomName: data['previousRoomName'] as String?,
    );
  }

  Map<String, Object?> toMap() => {
    'classId': classId,
    'className': className,
    'subjectId': subjectId,
    'subjectName': subjectName,
    'teacherId': teacherId,
    'teacherName': teacherName,
    'roomId': roomId,
    'roomName': roomName,
    'startAt': Timestamp.fromDate(startAt),
    'endAt': Timestamp.fromDate(endAt),
    'dateKey': dateKey,
    'cancelled': cancelled,
    if (previousRoomName != null) 'previousRoomName': previousRoomName,
  };

  static DateTime _dateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    throw const FormatException('Date de séance Firestore invalide.');
  }
}
