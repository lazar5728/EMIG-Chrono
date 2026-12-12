import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/scheduled_session.dart';
import '../services/schedule_repository.dart';
import '../services/timetable_pdf_service.dart';
import '../theme.dart';

final _weekStart = DateTime(2026, 12, 7);
const _weekDays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];

class TimetableScreen extends StatefulWidget {
  const TimetableScreen({
    super.key,
    required this.classId,
    required this.className,
    required this.demoSessions,
    required this.firebaseReady,
    this.teacherId,
  });

  final String classId;
  final String className;
  final String? teacherId;
  final List<ScheduledSession> demoSessions;
  final bool firebaseReady;

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  late Stream<List<ScheduledSession>> _sessionStream;
  bool _weekView = false;
  int _selectedDay = 0;

  @override
  void initState() {
    super.initState();
    _sessionStream = _makeStream();
  }

  @override
  void didUpdateWidget(covariant TimetableScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.classId != widget.classId ||
        oldWidget.teacherId != widget.teacherId ||
        oldWidget.firebaseReady != widget.firebaseReady) {
      _sessionStream = _makeStream();
    }
  }

  Stream<List<ScheduledSession>> _makeStream() {
    if (!widget.firebaseReady) return const Stream.empty();
    final repository = ScheduleRepository();
    if (widget.teacherId != null) {
      return repository.watchTeacher(widget.teacherId!);
    }
    return repository.watchClass(widget.classId);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.firebaseReady) {
      return _buildSchedule(widget.demoSessions, fromCache: true);
    }
    return StreamBuilder<List<ScheduledSession>>(
      stream: _sessionStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _errorView(snapshot.error!);
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return _buildSchedule(snapshot.data!, fromCache: false);
      },
    );
  }

  Widget _errorView(Object error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 36, color: EmigTheme.red),
          const SizedBox(height: 10),
          const Text(
            'Impossible de charger l’emploi du temps.',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            error is FirebaseException
                ? error.message ?? error.code
                : 'Vérifiez votre connexion ou réessayez.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: EmigTheme.muted),
          ),
        ],
      ),
    ),
  );

  Widget _buildSchedule(
    List<ScheduledSession> sessions, {
    required bool fromCache,
  }) {
    final visibleSessions = widget.teacherId == null
        ? sessions
        : sessions
              .where((session) => session.teacherId == widget.teacherId)
              .toList();
    final inWeek = visibleSessions.where(_belongsToWeek).toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    final daySessions = inWeek
        .where((session) => session.startAt.day == 7 + _selectedDay)
        .toList();
    final movedOrCancelled = inWeek
        .where(
          (session) => session.cancelled || session.previousRoomName != null,
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (movedOrCancelled.isNotEmpty && widget.teacherId == null) ...[
          _ChangeBanner(sessions: movedOrCancelled),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Jour')),
                  ButtonSegment(value: true, label: Text('Semaine')),
                ],
                selected: {_weekView},
                onSelectionChanged: (value) =>
                    setState(() => _weekView = value.first),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => _export(inWeek),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('PDF'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: EmigTheme.outline),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 17),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Semaine du 07 au 12 décembre 2026',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              Icon(
                fromCache ? Icons.cloud_done_outlined : Icons.sync,
                size: 17,
                color: EmigTheme.green,
              ),
              const SizedBox(width: 5),
              Text(
                fromCache ? 'Démo hors ligne' : 'Cache Firestore actif',
                style: const TextStyle(
                  color: EmigTheme.green,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_weekView)
          _WeekGrid(sessions: inWeek)
        else ...[
          _DaySelector(
            selectedDay: _selectedDay,
            onSelected: (index) => setState(() => _selectedDay = index),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_weekDays[_selectedDay]} ${_selectedDay + 7} décembre',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Text(
                '${daySessions.length} séance${daySessions.length == 1 ? '' : 's'}',
                style: const TextStyle(color: EmigTheme.muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (daySessions.isEmpty)
            const _EmptyDay()
          else
            for (final session in daySessions) ...[
              _SessionCard(session: session),
              const SizedBox(height: 10),
            ],
        ],
      ],
    );
  }

  bool _belongsToWeek(ScheduledSession session) {
    final start = DateTime(
      session.startAt.year,
      session.startAt.month,
      session.startAt.day,
    );
    return !start.isBefore(_weekStart) &&
        start.isBefore(_weekStart.add(const Duration(days: 6)));
  }

  Future<void> _export(List<ScheduledSession> sessions) async {
    try {
      await TimetablePdfService().shareWeek(
        sessions: sessions,
        className: widget.className,
      );
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export PDF impossible : $error')),
        );
      }
    }
  }
}

class _ChangeBanner extends StatelessWidget {
  const _ChangeBanner({required this.sessions});

  final List<ScheduledSession> sessions;

  @override
  Widget build(BuildContext context) {
    final descriptions = sessions
        .map((session) {
          if (session.cancelled) {
            return '${session.subjectName} (${_clock(session.startAt)}) est annulé.';
          }
          return '${session.subjectName} (${_clock(session.startAt)}) : '
              '${session.previousRoomName} → ${session.roomName}.';
        })
        .join(' ');
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: EmigTheme.redContainer,
        border: Border.all(color: EmigTheme.red),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.campaign_outlined, color: EmigTheme.red),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Changement en direct · M2 OIGL',
                  style: TextStyle(
                    color: Color(0xFF93000D),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  descriptions,
                  style: const TextStyle(
                    color: Color(0xFF93000D),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DaySelector extends StatelessWidget {
  const _DaySelector({required this.selectedDay, required this.onSelected});

  final int selectedDay;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (var index = 0; index < _weekDays.length; index++) ...[
          ChoiceChip(
            label: Text('${_weekDays[index].substring(0, 3)} ${index + 7}'),
            selected: selectedDay == index,
            onSelected: (_) => onSelected(index),
          ),
          const SizedBox(width: 6),
        ],
      ],
    ),
  );
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final ScheduledSession session;

  @override
  Widget build(BuildContext context) {
    final statusColor = session.cancelled
        ? Theme.of(context).colorScheme.error
        : session.previousRoomName == null
        ? EmigTheme.green
        : EmigTheme.amber;
    final statusLabel = session.cancelled
        ? 'Annulé'
        : session.previousRoomName == null
        ? 'Confirmé'
        : 'Salle modifiée';
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: session.cancelled || session.previousRoomName != null
              ? statusColor
              : EmigTheme.outline,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    session.timeRange,
                    style: const TextStyle(
                      color: EmigTheme.blue,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                _StatusBadge(label: statusLabel, color: statusColor),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              session.subjectName,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: session.cancelled ? EmigTheme.muted : EmigTheme.ink,
                decoration: session.cancelled
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${session.teacherName} · ${session.cancelled ? 'Rattrapage à programmer' : session.roomName}',
              style: const TextStyle(color: EmigTheme.muted, fontSize: 13),
            ),
            if (!session.cancelled && session.previousRoomName != null) ...[
              const SizedBox(height: 6),
              Text(
                'Salle modifiée : ${session.previousRoomName} → ${session.roomName}',
                style: const TextStyle(
                  color: EmigTheme.amber,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (!session.cancelled) ...[
              const Divider(height: 20),
              const Row(
                children: [
                  Icon(Icons.alarm_outlined, size: 16, color: EmigTheme.blue),
                  SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Rappel 15 min activé',
                      style: TextStyle(color: EmigTheme.blue, fontSize: 12),
                    ),
                  ),
                  Text(
                    '18h / 30h',
                    style: TextStyle(
                      color: EmigTheme.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({required this.sessions});

  final List<ScheduledSession> sessions;

  static const _slots = [
    _WeekSlot('08:00 – 10:00', 8, 0),
    _WeekSlot('10:00 – 10:15  ·  PAUSE', null, null, isBreak: true),
    _WeekSlot('10:15 – 12:15', 10, 15),
    _WeekSlot('12:15 – 14:30  ·  PAUSE', null, null, isBreak: true),
    _WeekSlot('14:30 – 16:30', 14, 30),
    _WeekSlot('16:30 – 16:45  ·  PAUSE', null, null, isBreak: true),
    _WeekSlot('16:45 – 18:45', 16, 45),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 1000,
        child: Table(
          columnWidths: const {
            0: FixedColumnWidth(115),
            1: FixedColumnWidth(147.5),
            2: FixedColumnWidth(147.5),
            3: FixedColumnWidth(147.5),
            4: FixedColumnWidth(147.5),
            5: FixedColumnWidth(147.5),
            6: FixedColumnWidth(147.5),
          },
          border: TableBorder.all(color: EmigTheme.outline, width: 0.6),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: EmigTheme.blue),
              children: [
                _gridCell('HORAIRES', header: true),
                for (var day = 0; day < 6; day++)
                  _gridCell(
                    '${_weekDays[day].toUpperCase()}\n${(day + 7).toString().padLeft(2, '0')} DÉC',
                    header: true,
                  ),
              ],
            ),
            for (final slot in _slots)
              TableRow(
                decoration: slot.isBreak
                    ? const BoxDecoration(color: Color(0xFFF3F3FA))
                    : null,
                children: [
                  _gridCell(slot.label, time: true, isBreak: slot.isBreak),
                  for (var day = 0; day < 6; day++)
                    slot.isBreak
                        ? _gridCell('', isBreak: true)
                        : _sessionCell(_findSession(sessions, day, slot)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  ScheduledSession? _findSession(
    List<ScheduledSession> sessions,
    int day,
    _WeekSlot slot,
  ) {
    for (final session in sessions) {
      if (session.startAt.day == 7 + day &&
          session.startAt.hour == slot.hour &&
          session.startAt.minute == slot.minute) {
        return session;
      }
    }
    return null;
  }

  Widget _sessionCell(ScheduledSession? session) {
    if (session == null) return const SizedBox(height: 96);
    final color = session.cancelled
        ? const Color(0xFFFFF0F0)
        : session.previousRoomName != null
        ? EmigTheme.amberContainer
        : Colors.white;
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      color: color,
      padding: const EdgeInsets.all(7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            session.subjectName,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: session.cancelled ? EmigTheme.red : EmigTheme.ink,
              decoration: session.cancelled ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            session.cancelled
                ? 'ANNULÉ'
                : '${session.teacherName}\n${session.roomName}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: session.cancelled ? EmigTheme.red : EmigTheme.muted,
              fontSize: 10,
            ),
          ),
          if (session.previousRoomName != null)
            const Text(
              'Salle modifiée',
              style: TextStyle(
                color: EmigTheme.amber,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }

  Widget _gridCell(
    String text, {
    bool header = false,
    bool time = false,
    bool isBreak = false,
  }) {
    return Container(
      constraints: BoxConstraints(minHeight: isBreak ? 30 : 44),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      child: Text(
        text,
        style: TextStyle(
          color: header
              ? Colors.white
              : time
              ? EmigTheme.blue
              : EmigTheme.muted,
          fontSize: header ? 10 : 9,
          fontWeight: header || time ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _WeekSlot {
  const _WeekSlot(this.label, this.hour, this.minute, {this.isBreak = false});

  final String label;
  final int? hour;
  final int? minute;
  final bool isBreak;
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
    ),
  );
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: EmigTheme.outline),
    ),
    child: const Column(
      children: [
        Icon(Icons.event_available_outlined, color: EmigTheme.blue, size: 30),
        SizedBox(height: 8),
        Text('Aucune séance programmée pour cette journée.'),
      ],
    ),
  );
}

String _clock(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
