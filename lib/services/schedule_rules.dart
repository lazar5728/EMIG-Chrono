import '../models/scheduled_session.dart';

class ScheduleConflictException implements Exception {
  const ScheduleConflictException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ScheduleRules {
  static void validate(
    ScheduledSession candidate,
    Iterable<ScheduledSession> existing,
  ) {
    if (!candidate.endAt.isAfter(candidate.startAt)) {
      throw const ScheduleConflictException(
        'L’heure de fin doit être après l’heure de début.',
      );
    }

    final otherDay =
        candidate.startAt.year != candidate.endAt.year ||
        candidate.startAt.month != candidate.endAt.month ||
        candidate.startAt.day != candidate.endAt.day;
    if (otherDay) {
      throw const ScheduleConflictException(
        'Une séance doit commencer et finir le même jour.',
      );
    }

    if (candidate.cancelled) return;
    for (final session in existing) {
      if (session.id == candidate.id || session.cancelled) continue;
      final sameDay =
          session.startAt.year == candidate.startAt.year &&
          session.startAt.month == candidate.startAt.month &&
          session.startAt.day == candidate.startAt.day;
      final overlaps =
          candidate.startAt.isBefore(session.endAt) &&
          session.startAt.isBefore(candidate.endAt);
      if (!sameDay || !overlaps) continue;

      if (candidate.roomId == session.roomId) {
        throw ScheduleConflictException(
          '${candidate.roomName} est déjà occupée par ${session.className} '
          '(${session.timeRange}).',
        );
      }
      if (candidate.teacherId == session.teacherId) {
        throw ScheduleConflictException(
          '${candidate.teacherName} a déjà un cours avec ${session.className} '
          '(${session.timeRange}).',
        );
      }
    }
  }
}
