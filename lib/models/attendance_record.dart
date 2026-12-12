class AttendanceRecord {
  const AttendanceRecord({
    required this.sessionId,
    required this.subjectId,
    required this.classId,
    required this.teacherPresent,
    required this.actualStart,
    required this.actualEnd,
    required this.delegateId,
  });

  final String sessionId;
  final String subjectId;
  final String classId;
  final bool teacherPresent;
  final DateTime? actualStart;
  final DateTime? actualEnd;
  final String delegateId;

  Duration get creditedDuration {
    if (!teacherPresent || actualStart == null || actualEnd == null) {
      return Duration.zero;
    }
    if (!actualEnd!.isAfter(actualStart!)) return Duration.zero;
    return actualEnd!.difference(actualStart!);
  }
}
