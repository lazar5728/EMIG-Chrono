import 'attendance_record.dart';

class SubjectProgress {
  const SubjectProgress({
    required this.subjectId,
    required this.subjectName,
    required this.targetHours,
    required this.completedHours,
  });

  final String subjectId;
  final String subjectName;
  final double targetHours;
  final double completedHours;

  double get remainingHours =>
      (targetHours - completedHours).clamp(0, targetHours);

  double get fraction =>
      targetHours <= 0 ? 0 : (completedHours / targetHours).clamp(0, 1);

  static double hoursFromRecords(Iterable<AttendanceRecord> records) {
    final minutes = records.fold<int>(
      0,
      (total, record) => total + record.creditedDuration.inMinutes,
    );
    return minutes / 60;
  }
}
