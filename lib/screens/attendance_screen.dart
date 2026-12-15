import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../data/demo_schedule.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/scheduled_session.dart';
import '../services/schedule_repository.dart';
import '../theme.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({
    super.key,
    required this.user,
    required this.demoSessions,
    required this.firebaseReady,
  });

  final AppUser user;
  final List<ScheduledSession> demoSessions;
  final bool firebaseReady;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  late final Stream<List<ScheduledSession>> _sessionStream;
  final List<AttendanceRecord> _demoAttendance = [];
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = _initialDate();
    _sessionStream = widget.firebaseReady
        ? ScheduleRepository().watchClass(widget.user.classId)
        : const Stream.empty();
  }

  DateTime _initialDate() {
    final now = DateTime.now();
    if (widget.firebaseReady) return DateTime(now.year, now.month, now.day);
    final sessions =
        widget.demoSessions
            .where(
              (session) =>
                  session.classId == widget.user.classId && !session.cancelled,
            )
            .toList()
          ..sort((a, b) => a.startAt.compareTo(b.startAt));
    if (sessions.isEmpty) return DateTime(now.year, now.month, now.day);
    final today = DateTime(now.year, now.month, now.day);
    final nextSession = sessions.cast<ScheduledSession?>().firstWhere(
      (session) => !session!.startAt.isBefore(today),
      orElse: () => sessions.last,
    )!;
    return DateTime(
      nextSession.startAt.year,
      nextSession.startAt.month,
      nextSession.startAt.day,
    );
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
    );
    if (date != null) {
      setState(() {
        _selectedDate = DateTime(date.year, date.month, date.day);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.firebaseReady) {
      return _content(
        widget.demoSessions,
        const <QueryDocumentSnapshot<Map<String, dynamic>>>[],
        _demoAttendance,
        const <QueryDocumentSnapshot<Map<String, dynamic>>>[],
      );
    }
    return StreamBuilder<List<ScheduledSession>>(
      stream: _sessionStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _error('Chargement du pointage impossible.');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: ScheduleRepository().watchAttendance(widget.user.classId),
          builder: (context, attendance) {
            if (attendance.hasError) {
              return _error('Chargement des cumuls horaires impossible.');
            }
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('matieres')
                  .snapshots(),
              builder: (context, subjects) {
                if (subjects.hasError) {
                  return _error('Chargement des matières impossible.');
                }
                return _content(
                  snapshot.data!,
                  attendance.data?.docs ??
                      const <QueryDocumentSnapshot<Map<String, dynamic>>>[],
                  const [],
                  subjects.data?.docs ??
                      const <QueryDocumentSnapshot<Map<String, dynamic>>>[],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _error(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: EmigTheme.red),
      ),
    ),
  );

  Widget _content(
    List<ScheduledSession> sessions,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> attendanceDocs,
    List<AttendanceRecord> demoAttendance,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> subjectDocs,
  ) {
    final todaySessions =
        sessions
            .where(
              (session) =>
                  session.classId == widget.user.classId &&
                  !session.cancelled &&
                  session.startAt.year == _selectedDate.year &&
                  session.startAt.month == _selectedDate.month &&
                  session.startAt.day == _selectedDate.day,
            )
            .toList()
          ..sort((a, b) => a.startAt.compareTo(b.startAt));
    final minutesBySubject = <String, int>{};
    for (final document in attendanceDocs) {
      final data = document.data();
      if (data['teacherPresent'] != true ||
          data['actualStart'] is! Timestamp ||
          data['actualEnd'] is! Timestamp) {
        continue;
      }
      final start = (data['actualStart'] as Timestamp).toDate();
      final end = (data['actualEnd'] as Timestamp).toDate();
      if (!end.isAfter(start)) continue;
      final subjectId = data['subjectId'] as String? ?? '';
      minutesBySubject.update(
        subjectId,
        (value) => value + end.difference(start).inMinutes,
        ifAbsent: () => end.difference(start).inMinutes,
      );
    }
    for (final record in demoAttendance) {
      minutesBySubject.update(
        record.subjectId,
        (value) => value + record.creditedDuration.inMinutes,
        ifAbsent: () => record.creditedDuration.inMinutes,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Cahier de pointage',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            _RoleBadge(className: widget.user.className),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Séances du ${_formatFrenchDate(_selectedDate)} · '
          '${widget.user.className}',
          style: const TextStyle(color: EmigTheme.muted),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('attendance-date-selector'),
            onPressed: _selectDate,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(
              'Choisir une date · ${_formatFrenchDate(_selectedDate)}',
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (todaySessions.isEmpty)
          const _NoSession()
        else
          for (final session in todaySessions) ...[
            _AttendanceCard(
              key: ValueKey(session.id),
              session: session,
              delegateId: widget.user.id,
              firebaseReady: widget.firebaseReady,
              onSave: (record) async {
                if (widget.firebaseReady) {
                  await ScheduleRepository().recordAttendance(session, record);
                } else {
                  setState(() {
                    _demoAttendance.removeWhere(
                      (item) => item.sessionId == record.sessionId,
                    );
                    _demoAttendance.add(record);
                  });
                }
              },
            ),
            const SizedBox(height: 12),
          ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Cumul horaire par module',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const Text(
              'Semestre 3',
              style: TextStyle(color: EmigTheme.muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.firebaseReady && subjectDocs.isEmpty)
          const Text(
            'Aucune matière configurée.',
            style: TextStyle(color: EmigTheme.muted),
          )
        else if (widget.firebaseReady)
          for (final subject in subjectDocs) ...[
            _ModuleProgressCard(
              name: subject.data()['name'] as String? ?? subject.id,
              completedHours: (minutesBySubject[subject.id] ?? 0) / 60,
              targetHours:
                  (subject.data()['volumeHours'] as num?)?.toDouble() ?? 0,
            ),
            const SizedBox(height: 8),
          ]
        else if (widget.user.classId == 'm2-oigl')
          for (final module in demoModuleProgress) ...[
            _ModuleProgressCard(
              name: module.name,
              completedHours:
                  module.completed +
                  (minutesBySubject[_subjectId(module.name)] ?? 0) / 60,
              targetHours: module.target,
            ),
            const SizedBox(height: 8),
          ]
        else
          const Text(
            'Aucune matière configurée pour cette classe.',
            style: TextStyle(color: EmigTheme.muted),
          ),
      ],
    );
  }

  String _subjectId(String name) => switch (name) {
    'Développement Mobile Flutter' => 'flutter',
    'Architecture Cloud & Firebase' => 'cloud',
    'Sécurité des Systèmes' => 'security',
    _ => '',
  };
}

class _AttendanceCard extends StatefulWidget {
  const _AttendanceCard({
    super.key,
    required this.session,
    required this.delegateId,
    required this.firebaseReady,
    required this.onSave,
  });

  final ScheduledSession session;
  final String delegateId;
  final bool firebaseReady;
  final Future<void> Function(AttendanceRecord record) onSave;

  @override
  State<_AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends State<_AttendanceCard> {
  bool? _teacherPresent;
  late DateTime _actualStart;
  late DateTime _actualEnd;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _actualStart = widget.session.startAt;
    _actualEnd = widget.session.endAt;
  }

  Future<void> _selectTime({required bool start}) async {
    final current = start ? _actualStart : _actualEnd;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (selected == null) return;
    setState(() {
      final value = DateTime(
        widget.session.startAt.year,
        widget.session.startAt.month,
        widget.session.startAt.day,
        selected.hour,
        selected.minute,
      );
      if (start) {
        _actualStart = value;
      } else {
        _actualEnd = value;
      }
    });
  }

  Future<void> _save() async {
    if (_teacherPresent == null) {
      _showMessage('Indiquez si l’enseignant est présent ou absent.');
      return;
    }
    if (_teacherPresent! && !_actualEnd.isAfter(_actualStart)) {
      _showMessage('L’heure de fin doit être après l’heure de début.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(
        AttendanceRecord(
          sessionId: widget.session.id,
          subjectId: widget.session.subjectId,
          classId: widget.session.classId,
          teacherPresent: _teacherPresent!,
          actualStart: _teacherPresent! ? _actualStart : null,
          actualEnd: _teacherPresent! ? _actualEnd : null,
          delegateId: widget.delegateId,
        ),
      );
      if (mounted) _showMessage('Pointage enregistré.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage('Échec du pointage : ${error.message}');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: EmigTheme.outline),
    ),
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.session.subjectName,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.session.teacherName} · ${widget.session.roomName}',
            style: const TextStyle(color: EmigTheme.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          const Text(
            'Statut de l’enseignant',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            emptySelectionAllowed: true,
            segments: const [
              ButtonSegment(
                value: true,
                icon: Icon(Icons.check_circle_outline),
                label: Text('Présent'),
              ),
              ButtonSegment(
                value: false,
                icon: Icon(Icons.person_off_outlined),
                label: Text('Absent'),
              ),
            ],
            selected: _teacherPresent == null ? {} : {_teacherPresent!},
            onSelectionChanged: (value) =>
                setState(() => _teacherPresent = value.first),
          ),
          if (_teacherPresent != false) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _selectTime(start: true),
                    child: Text('Début · ${_formatTime(_actualStart)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _selectTime(start: false),
                    child: Text('Fin · ${_formatTime(_actualEnd)}'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.task_alt),
            label: Text(
              widget.firebaseReady
                  ? 'Valider le pointage'
                  : 'Valider le pointage (démo)',
            ),
          ),
        ],
      ),
    ),
  );
}

class _ModuleProgressCard extends StatelessWidget {
  const _ModuleProgressCard({
    required this.name,
    required this.completedHours,
    required this.targetHours,
  });

  final String name;
  final double completedHours;
  final double targetHours;

  @override
  Widget build(BuildContext context) {
    final fraction = targetHours <= 0
        ? 0.0
        : (completedHours / targetHours).clamp(0, 1).toDouble();
    final remaining = (targetHours - completedHours).clamp(0, targetHours);
    final color = remaining <= 2 ? EmigTheme.red : EmigTheme.blue;
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: EmigTheme.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${completedHours.toStringAsFixed(0)}h / '
                  '${targetHours.toStringAsFixed(0)}h',
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 7,
                color: color,
                backgroundColor: const Color(0xFFEDEDF4),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Effectuées : ${completedHours.toStringAsFixed(0)}h',
                  style: const TextStyle(color: EmigTheme.muted, fontSize: 12),
                ),
                Text(
                  'Restantes : ${remaining.toStringAsFixed(0)}h',
                  style: TextStyle(
                    color: remaining <= 2 ? EmigTheme.red : EmigTheme.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.className});

  final String className;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFEAF1FA),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        'Délégué $className',
        style: const TextStyle(
          color: EmigTheme.blue,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    ),
  );
}

class _NoSession extends StatelessWidget {
  const _NoSession();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 22),
    child: Text(
      'Aucune séance à pointer pour aujourd’hui.',
      textAlign: TextAlign.center,
      style: TextStyle(color: EmigTheme.muted),
    ),
  );
}

String _formatTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';

String _formatFrenchDate(DateTime value) {
  const weekdays = [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ];
  const months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
  return '${weekdays[value.weekday - 1]} '
      '${value.day.toString().padLeft(2, '0')} ${months[value.month - 1]}';
}
