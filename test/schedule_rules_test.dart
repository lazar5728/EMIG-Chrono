import 'package:flutter_test/flutter_test.dart';

import 'package:emig_chrono/data/demo_schedule.dart';
import 'package:emig_chrono/models/attendance_record.dart';
import 'package:emig_chrono/models/scheduled_session.dart';
import 'package:emig_chrono/models/subject_progress.dart';
import 'package:emig_chrono/services/schedule_rules.dart';

void main() {
  group('ScheduleRules', () {
    final existing = demoSchedule.first;

    test('rejects overlapping sessions in the same room', () {
      final candidate = _session(
        existing,
        id: 'room-conflict',
        roomId: existing.roomId,
        teacherId: 'other-teacher',
      );
      expect(
        () => ScheduleRules.validate(candidate, [existing]),
        throwsA(isA<ScheduleConflictException>()),
      );
    });

    test('rejects overlapping sessions for the same teacher', () {
      final candidate = _session(
        existing,
        id: 'teacher-conflict',
        roomId: 'other-room',
        teacherId: existing.teacherId,
      );
      expect(
        () => ScheduleRules.validate(candidate, [existing]),
        throwsA(isA<ScheduleConflictException>()),
      );
    });

    test('allows adjacent sessions and ignores cancelled sessions', () {
      final adjacent = ScheduledSession(
        id: 'adjacent',
        classId: existing.classId,
        className: 'M1 Info',
        subjectId: 'other-subject',
        subjectName: 'Autre matière',
        teacherId: 'other-teacher',
        teacherName: 'Autre enseignant',
        roomId: existing.roomId,
        roomName: existing.roomName,
        startAt: existing.endAt,
        endAt: existing.endAt.add(const Duration(hours: 1)),
      );
      expect(
        () => ScheduleRules.validate(adjacent, [existing]),
        returnsNormally,
      );

      final cancelled = _session(
        existing,
        id: 'cancelled',
        cancelled: true,
        roomId: 'other-room',
      );
      final overlapping = _session(
        existing,
        id: 'overlapping',
        roomId: 'other-room',
      );
      expect(
        () => ScheduleRules.validate(overlapping, [cancelled]),
        returnsNormally,
      );
    });
  });

  test('credits attendance duration only when the teacher is present', () {
    final record = AttendanceRecord(
      sessionId: 'session',
      subjectId: 'flutter',
      classId: 'm2-oigl',
      teacherPresent: true,
      actualStart: DateTime(2026, 12, 9, 8, 5),
      actualEnd: DateTime(2026, 12, 9, 10),
      delegateId: 'delegate',
    );
    expect(record.creditedDuration.inMinutes, 115);

    final absent = AttendanceRecord(
      sessionId: 'absent',
      subjectId: 'flutter',
      classId: 'm2-oigl',
      teacherPresent: false,
      actualStart: DateTime(2026, 12, 9, 8),
      actualEnd: DateTime(2026, 12, 9, 10),
      delegateId: 'delegate',
    );
    expect(absent.creditedDuration, Duration.zero);
  });

  test('computes completed and remaining module hours from pointages', () {
    final records = [
      AttendanceRecord(
        sessionId: 'one',
        subjectId: 'flutter',
        classId: 'm2-oigl',
        teacherPresent: true,
        actualStart: DateTime(2026, 12, 9, 8),
        actualEnd: DateTime(2026, 12, 9, 10),
        delegateId: 'delegate',
      ),
      AttendanceRecord(
        sessionId: 'two',
        subjectId: 'flutter',
        classId: 'm2-oigl',
        teacherPresent: true,
        actualStart: DateTime(2026, 12, 10, 8),
        actualEnd: DateTime(2026, 12, 10, 9, 30),
        delegateId: 'delegate',
      ),
    ];
    final completed = SubjectProgress.hoursFromRecords(records);
    final progress = SubjectProgress(
      subjectId: 'flutter',
      subjectName: 'Développement Mobile Flutter',
      targetHours: 30,
      completedHours: completed,
    );
    expect(completed, 3.5);
    expect(progress.remainingHours, 26.5);
    expect(progress.fraction, closeTo(3.5 / 30, 0.0001));
  });
}

ScheduledSession _session(
  ScheduledSession base, {
  required String id,
  required String roomId,
  String? teacherId,
  bool cancelled = false,
}) {
  return ScheduledSession(
    id: id,
    classId: 'm1-info',
    className: 'M1 Info',
    subjectId: 'other-subject',
    subjectName: 'Autre matière',
    teacherId: teacherId ?? 'other-teacher',
    teacherName: 'Autre enseignant',
    roomId: roomId,
    roomName: 'Autre salle',
    startAt: base.startAt.add(const Duration(minutes: 30)),
    endAt: base.endAt,
    cancelled: cancelled,
  );
}
