import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/scheduled_session.dart';
import '../services/admin_repository.dart';
import '../services/local_auth_service.dart';
import '../services/schedule_repository.dart';
import '../services/schedule_rules.dart';
import '../theme.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    required this.demoSessions,
    required this.firebaseReady,
    required this.onSessionChanged,
    required this.authService,
    required this.currentUser,
  });

  final List<ScheduledSession> demoSessions;
  final bool firebaseReady;
  final ValueChanged<ScheduledSession> onSessionChanged;
  final LocalAuthService authService;
  final AppUser currentUser;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  Widget _sessionList() {
    if (!widget.firebaseReady) {
      return _sessionCards(widget.demoSessions);
    }
    return StreamBuilder<List<ScheduledSession>>(
      stream: ScheduleRepository().watchClass(_classId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Impossible de charger les séances. Vérifiez les règles Firestore.',
            style: TextStyle(color: EmigTheme.red),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return _sessionCards(snapshot.data!);
      },
    );
  }

  Widget _sessionCards(List<ScheduledSession> sessions) {
    final ordered = sessions.where((session) {
      return session.classId == _classId;
    }).toList()..sort((a, b) => a.startAt.compareTo(b.startAt));
    if (ordered.isEmpty) {
      return Text(
        'Aucune séance programmée pour $_className.',
        style: const TextStyle(color: EmigTheme.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Séances programmées · $_className · ${ordered.length}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        for (final session in ordered)
          Card(
            color: Colors.white,
            elevation: 0,
            child: ListTile(
              title: Text(
                session.subjectName,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration: session.cancelled
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              subtitle: Text(
                '${session.startAt.day.toString().padLeft(2, '0')}/'
                '${session.startAt.month.toString().padLeft(2, '0')} · '
                '${session.timeRange} · ${session.roomName}'
                '${session.cancelled ? ' · Annulée' : ''}',
              ),
              trailing: PopupMenuButton<String>(
                tooltip: 'Modifier la séance',
                onSelected: (action) {
                  if (action == 'cancel') {
                    _cancelSession(session);
                  } else {
                    _editSession(session);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Modifier salle / horaires'),
                  ),
                  if (!session.cancelled)
                    const PopupMenuItem(
                      value: 'cancel',
                      child: Text('Annuler la séance'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _editSession(ScheduledSession session) async {
    var roomId = session.roomId;
    var date = DateTime(
      session.startAt.year,
      session.startAt.month,
      session.startAt.day,
    );
    var start = TimeOfDay.fromDateTime(session.startAt);
    var end = TimeOfDay.fromDateTime(session.endAt);
    final result = await showDialog<_SessionEdit>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Modifier la séance'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: roomId,
                decoration: const InputDecoration(labelText: 'Salle'),
                items: [
                  if (!_catalogOptions['salles']!.any(
                    (item) => item.id == roomId,
                  ))
                    DropdownMenuItem(
                      value: roomId,
                      child: Text(session.roomName),
                    ),
                  for (final room in _catalogOptions['salles']!)
                    DropdownMenuItem(value: room.id, child: Text(room.name)),
                ],
                onChanged: (value) => updateDialog(() => roomId = value!),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final value = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (value != null) {
                    updateDialog(
                      () => date = DateTime(value.year, value.month, value.day),
                    );
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  '${date.day.toString().padLeft(2, '0')}/'
                  '${date.month.toString().padLeft(2, '0')}/${date.year}',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final value = await showTimePicker(
                          context: context,
                          initialTime: start,
                        );
                        if (value != null) {
                          updateDialog(() => start = value);
                        }
                      },
                      child: Text('Début · ${start.format(context)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final value = await showTimePicker(
                          context: context,
                          initialTime: end,
                        );
                        if (value != null) updateDialog(() => end = value);
                      },
                      child: Text('Fin · ${end.format(context)}'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                _SessionEdit(
                  roomId: roomId,
                  date: date,
                  start: start,
                  end: end,
                ),
              ),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    final room = _catalogOptions['salles']!.firstWhere(
      (item) => item.id == result.roomId,
      orElse: () =>
          (id: session.roomId, name: session.roomName, label: session.roomName),
    );
    final updated = session.copyWith(
      roomId: room.id,
      roomName: room.name,
      previousRoomName: room.id == session.roomId
          ? session.previousRoomName
          : room.name == session.previousRoomName
          ? null
          : session.roomName,
      clearPreviousRoomName:
          room.id != session.roomId && room.name == session.previousRoomName,
      startAt: DateTime(
        result.date.year,
        result.date.month,
        result.date.day,
        result.start.hour,
        result.start.minute,
      ),
      endAt: DateTime(
        result.date.year,
        result.date.month,
        result.date.day,
        result.end.hour,
        result.end.minute,
      ),
    );
    await _saveChangedSession(updated);
  }

  Future<void> _cancelSession(ScheduledSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler la séance ?'),
        content: Text(
          '${session.subjectName} · ${session.timeRange}. '
          'Les étudiants de la classe seront avertis.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Annuler la séance'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _saveChangedSession(session.copyWith(cancelled: true));
  }

  Future<void> _saveChangedSession(ScheduledSession session) async {
    try {
      if (widget.firebaseReady) {
        await ScheduleRepository().saveSession(session);
      } else {
        ScheduleRules.validate(session, widget.demoSessions);
        widget.onSessionChanged(session);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              session.cancelled
                  ? 'Séance annulée.'
                  : 'Séance modifiée et enregistrée.',
            ),
          ),
        );
      }
    } on ScheduleConflictException catch (error) {
      if (mounted) _showError(error.message);
    } on FirebaseException catch (error) {
      if (mounted) _showError('Échec de la modification : ${error.message}');
    }
  }

  static const _sections = [
    'Séances',
    'Matières',
    'Salles',
    'Enseignants',
    'Classes',
    'Comptes',
  ];
  static const _classes = [
    (id: 'm2-oigl', name: 'M2 OIGL'),
    (id: 'm1-oigl', name: 'M1 OIGL'),
    (id: 'l3-oigl', name: 'L3 OIGL'),
    (id: 'l2-oigl', name: 'L2 OIGL'),
  ];
  static const _subjects = [
    ('flutter', 'Développement Mobile Flutter', 30),
    ('cloud', 'Architecture Cloud & Firebase', 24),
    ('security', 'Sécurité des Systèmes', 20),
    ('nosql', 'Bases de données NoSQL', 24),
    ('agile', 'Gestion de Projet Agile', 20),
  ];
  static const _teachers = [
    ('teacher-saley', 'M. Oumarou Saley'),
    ('teacher-mahamane', 'Dr. Mahamane'),
    ('teacher-ibrahim', 'Pr. Ibrahim'),
    ('teacher-aissatou', 'Mme Aïssatou'),
  ];
  static const _rooms = [
    ('salle-102', 'Salle 102'),
    ('salle-204', 'Salle 204'),
    ('salle-105', 'Salle 105'),
    ('amphi-b', 'Amphi B'),
    ('labo-1', 'Labo 1'),
    ('labo-2', 'Labo 2'),
  ];

  final _formKey = GlobalKey<FormState>();
  int _section = 0;
  String _classId = 'm2-oigl';
  String _className = 'M2 OIGL';
  String _subjectId = 'flutter';
  String _teacherId = 'teacher-saley';
  String _roomId = 'salle-102';
  DateTime _date = DateTime(2026, 12, 7);
  TimeOfDay _start = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 10, minute: 0);
  bool _saving = false;
  late Future<List<AppUser>> _accountsFuture;
  final Map<String, List<String>> _demoRecords = {
    'classes': ['M2 OIGL', 'M1 OIGL', 'L3 OIGL', 'L2 OIGL'],
    'matieres': [
      'Développement Mobile Flutter · 30h',
      'Architecture Cloud & Firebase · 24h',
      'Sécurité des Systèmes · 20h',
    ],
    'salles': ['Salle 102', 'Salle 204', 'Amphi B', 'Labo 1', 'Labo 2'],
    'enseignants': [
      'M. Oumarou Saley',
      'Dr. Mahamane',
      'Pr. Ibrahim',
      'Mme Aïssatou',
    ],
  };
  late final Map<String, Stream<QuerySnapshot<Map<String, dynamic>>>>
  _catalogStreams;
  late final Map<String, List<_CatalogOption>> _catalogOptions;

  @override
  void initState() {
    super.initState();
    _accountsFuture = widget.authService.listAccounts();
    _catalogStreams = widget.firebaseReady
        ? {
            for (final collection in [
              'classes',
              'matieres',
              'salles',
              'enseignants',
            ])
              collection: FirebaseFirestore.instance
                  .collection(collection)
                  .snapshots(),
          }
        : {};
    _catalogOptions = {
      'classes': [
        (id: 'm2-oigl', name: 'M2 OIGL', label: 'M2 OIGL'),
        (id: 'm1-oigl', name: 'M1 OIGL', label: 'M1 OIGL'),
        (id: 'l3-oigl', name: 'L3 OIGL', label: 'L3 OIGL'),
        (id: 'l2-oigl', name: 'L2 OIGL', label: 'L2 OIGL'),
      ],
      'matieres': [
        for (final subject in _subjects)
          (
            id: subject.$1,
            name: subject.$2,
            label: '${subject.$2} (${subject.$3}h)',
          ),
      ],
      'salles': [
        for (final room in _rooms) (id: room.$1, name: room.$2, label: room.$2),
      ],
      'enseignants': [
        for (final teacher in _teachers)
          (id: teacher.$1, name: teacher.$2, label: teacher.$2),
      ],
    };
  }

  Future<void> _createSession() async {
    if (!_formKey.currentState!.validate()) return;
    final subject = _catalogOptions['matieres']!.firstWhere(
      (item) => item.id == _subjectId,
    );
    final teacher = _catalogOptions['enseignants']!.firstWhere(
      (item) => item.id == _teacherId,
    );
    final room = _catalogOptions['salles']!.firstWhere(
      (item) => item.id == _roomId,
    );
    final startAt = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _start.hour,
      _start.minute,
    );
    final endAt = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _end.hour,
      _end.minute,
    );
    final session = ScheduledSession(
      id:
          'm2-${_date.year}${_date.month}${_date.day}-'
          '${_start.hour}${_start.minute}-${DateTime.now().microsecondsSinceEpoch}',
      classId: _classId,
      className: _className,
      subjectId: subject.id,
      subjectName: subject.name,
      teacherId: teacher.id,
      teacherName: teacher.name,
      roomId: room.id,
      roomName: room.name,
      startAt: startAt,
      endAt: endAt,
    );
    setState(() => _saving = true);
    try {
      if (widget.firebaseReady) {
        await ScheduleRepository().saveSession(session);
      } else {
        ScheduleRules.validate(session, widget.demoSessions);
        widget.onSessionChanged(session);
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Séance enregistrée.')));
      }
    } on ScheduleConflictException catch (error) {
      if (mounted) _showError(error.message);
    } on FirebaseException catch (error) {
      if (mounted) _showError('Échec de l’enregistrement : ${error.message}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addRecord(String collection) async {
    final nameController = TextEditingController();
    final hoursController = TextEditingController();
    final userIdController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ajouter ${_entityLabel(collection)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nom'),
            ),
            if (collection == 'enseignants') ...[
              const SizedBox(height: 10),
              TextField(
                controller: userIdController,
                decoration: const InputDecoration(
                  labelText: 'UID Firebase Authentication',
                  hintText: 'Identifiant du compte enseignant',
                ),
              ),
            ],
            if (collection == 'matieres') ...[
              const SizedBox(height: 10),
              TextField(
                controller: hoursController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Volume horaire (heures)',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (nameController.text.trim().isEmpty) return;
              if (collection == 'matieres' &&
                  (double.tryParse(hoursController.text) ?? 0) <= 0) {
                return;
              }
              if (widget.firebaseReady &&
                  collection == 'enseignants' &&
                  userIdController.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(context, nameController.text.trim());
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    final volume = double.tryParse(hoursController.text);
    final teacherUid = userIdController.text.trim();
    nameController.dispose();
    hoursController.dispose();
    userIdController.dispose();
    if (name == null || !mounted) return;

    final id = collection == 'enseignants' && teacherUid.isNotEmpty
        ? teacherUid
        : name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final data = <String, Object?>{
      'name': name,
      if (collection == 'matieres') 'volumeHours': volume,
      if (collection == 'classes') 'year': '2026-2027',
    };
    try {
      if (widget.firebaseReady) {
        await AdminRepository().createRecord(
          collection: collection,
          id: id,
          data: data,
        );
      }
      setState(() => _demoRecords[collection]!.add(name));
    } on FirebaseException catch (error) {
      if (mounted) _showError('Échec de l’ajout : ${error.message}');
    }
  }

  Future<void> _editRecord({
    required String collection,
    required String id,
    required String initialName,
    double? initialVolume,
  }) async {
    final nameController = TextEditingController(text: initialName);
    final hoursController = TextEditingController(
      text: initialVolume?.toString() ?? '',
    );
    final result = await showDialog<_EntityEdit>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Modifier ${_entityLabel(collection)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nom'),
            ),
            if (collection == 'matieres') ...[
              const SizedBox(height: 10),
              TextField(
                controller: hoursController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Volume horaire (heures)',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              final hours = double.tryParse(hoursController.text);
              if (name.isEmpty ||
                  (collection == 'matieres' && (hours ?? 0) <= 0)) {
                return;
              }
              Navigator.pop(
                context,
                _EntityEdit(name: name, volumeHours: hours),
              );
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    nameController.dispose();
    hoursController.dispose();
    if (result == null || !mounted) return;

    final data = <String, Object?>{
      'name': result.name,
      if (collection == 'matieres') 'volumeHours': result.volumeHours,
    };
    try {
      if (widget.firebaseReady) {
        await AdminRepository().updateRecord(
          collection: collection,
          id: id,
          data: data,
        );
      }
      final records = _demoRecords[collection]!;
      final index = records.indexWhere((record) {
        return record == initialName ||
            record.startsWith('$initialName ·') ||
            record.startsWith('$initialName (');
      });
      setState(() {
        final display = collection == 'matieres'
            ? '${result.name} · ${result.volumeHours!.toStringAsFixed(0)}h'
            : result.name;
        if (index >= 0) {
          records[index] = display;
        } else {
          records.add(display);
        }
      });
    } on FirebaseException catch (error) {
      if (mounted) _showError('Échec de la modification : ${error.message}');
    }
  }

  Future<void> _deleteRecord({
    required String collection,
    required String id,
    required String name,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Supprimer ${_entityLabel(collection)} ?'),
        content: Text('« $name » sera supprimé.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Conserver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (widget.firebaseReady) {
        await AdminRepository().deleteRecord(collection: collection, id: id);
      }
      setState(() {
        _demoRecords[collection]!.removeWhere(
          (record) =>
              record == name ||
              record.startsWith('$name ·') ||
              record.startsWith('$name ('),
        );
      });
    } on FirebaseException catch (error) {
      if (mounted) _showError('Échec de la suppression : ${error.message}');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.error,
        content: Text(message),
      ),
    );
  }

  Future<void> _chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2026, 1),
      lastDate: DateTime(2027, 12, 31),
    );
    if (date != null) setState(() => _date = date);
  }

  Future<void> _chooseTime({required bool start}) async {
    final value = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (value != null) {
      setState(() {
        if (start) {
          _start = value;
        } else {
          _end = value;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Administration · Scolarité EMIG',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        const Text(
          'Gestion des séances, matières, salles, enseignants et promotions.',
          style: TextStyle(color: EmigTheme.muted),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var index = 0; index < _sections.length; index++) ...[
                ChoiceChip(
                  label: Text(_sections[index]),
                  selected: _section == index,
                  onSelected: (_) => setState(() => _section = index),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_section == 0) ...[
          _sessionForm(context),
          const SizedBox(height: 18),
          _sessionList(),
        ] else if (_section == 5) ...[
          _accountList(),
        ] else
          _entityList(context),
      ],
    );
  }

  Widget _sessionForm(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: EmigTheme.outline),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nouvelle séance',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const Text(
                  'M2 OIGL',
                  style: TextStyle(
                    color: EmigTheme.blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _entityDropdown(
              collection: 'classes',
              label: 'Classe',
              selectedId: _classId,
              onChanged: (item) => setState(() {
                _classId = item.id;
                _className = item.name;
              }),
            ),
            const SizedBox(height: 12),
            _entityDropdown(
              collection: 'matieres',
              label: 'Matière (volume horaire)',
              selectedId: _subjectId,
              onChanged: (item) => setState(() => _subjectId = item.id),
            ),
            const SizedBox(height: 12),
            _entityDropdown(
              collection: 'enseignants',
              label: 'Enseignant',
              selectedId: _teacherId,
              onChanged: (item) => setState(() => _teacherId = item.id),
            ),
            const SizedBox(height: 12),
            _entityDropdown(
              collection: 'salles',
              label: 'Salle',
              selectedId: _roomId,
              onChanged: (item) => setState(() => _roomId = item.id),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _chooseDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                '${_date.day.toString().padLeft(2, '0')}/'
                '${_date.month.toString().padLeft(2, '0')}/${_date.year}',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _chooseTime(start: true),
                    child: Text('Début · ${_start.format(context)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _chooseTime(start: false),
                    child: Text('Fin · ${_end.format(context)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _createSession,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add),
              label: const Text('Créer la séance'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _accountList() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Comptes sur cet appareil',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 6),
      const Text(
        'Les rôles et comptes locaux ne sont pas synchronisés avec les autres téléphones.',
        style: TextStyle(color: EmigTheme.muted),
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<AppUser>>(
        future: _accountsFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text(
              'Impossible de lire les comptes locaux : ${snapshot.error}',
              style: const TextStyle(color: EmigTheme.red),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return Column(
            children: [
              for (final account in snapshot.data!)
                Card(
                  color: Colors.white,
                  elevation: 0,
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(account.name),
                    subtitle: Text('${account.email} · ${account.role.label}'),
                    trailing: IconButton(
                      tooltip: 'Modifier le rôle',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _editAccount(account),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );

  Future<void> _editAccount(AppUser account) async {
    var role = account.role;
    var classId = _classes.any((item) => item.id == account.classId)
        ? account.classId
        : _classes.first.id;
    var teacherId = _teachers.any((item) => item.$1 == account.teacherId)
        ? account.teacherId!
        : _teachers.first.$1;
    String? errorMessage;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: Text('Accès · ${account.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<AppRole>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Rôle'),
                items: [
                  for (final item in AppRole.values)
                    DropdownMenuItem(value: item, child: Text(item.label)),
                ],
                onChanged: (value) {
                  if (value != null) updateDialog(() => role = value);
                },
              ),
              if (role == AppRole.student || role == AppRole.delegate)
                DropdownButtonFormField<String>(
                  initialValue: classId,
                  decoration: const InputDecoration(labelText: 'Classe'),
                  items: [
                    for (final item in _classes)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (value) {
                    if (value != null) updateDialog(() => classId = value);
                  },
                ),
              if (role == AppRole.teacher)
                DropdownButtonFormField<String>(
                  initialValue: teacherId,
                  decoration: const InputDecoration(
                    labelText: 'Profil enseignant',
                  ),
                  items: [
                    for (final item in _teachers)
                      DropdownMenuItem(value: item.$1, child: Text(item.$2)),
                  ],
                  onChanged: (value) {
                    if (value != null) updateDialog(() => teacherId = value);
                  },
                ),
              if (errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                updateDialog(() => errorMessage = null);
                try {
                  final selectedClass = _classes.firstWhere(
                    (item) => item.id == classId,
                  );
                  final selectedTeacher = _teachers.firstWhere(
                    (item) => item.$1 == teacherId,
                  );
                  await widget.authService.updateAccountRole(
                    actorId: widget.currentUser.id,
                    accountId: account.id,
                    role: role,
                    classId: role == AppRole.student || role == AppRole.delegate
                        ? selectedClass.id
                        : null,
                    className:
                        role == AppRole.student || role == AppRole.delegate
                        ? selectedClass.name
                        : null,
                    teacherId: role == AppRole.teacher
                        ? selectedTeacher.$1
                        : null,
                    teacherName: role == AppRole.teacher
                        ? selectedTeacher.$2
                        : null,
                  );
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext, true);
                  }
                } on LocalAuthException catch (error) {
                  updateDialog(() => errorMessage = error.message);
                } on FileSystemException catch (error) {
                  updateDialog(
                    () => errorMessage =
                        'Impossible d’enregistrer le rôle : ${error.message}',
                  );
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _accountsFuture = widget.authService.listAccounts());
    }
  }

  Widget _entityDropdown({
    required String collection,
    required String label,
    required String selectedId,
    required ValueChanged<_CatalogOption> onChanged,
  }) {
    Widget dropdown(List<_CatalogOption> options) {
      _catalogOptions[collection] = options;
      final selected = options.where((item) => item.id == selectedId);
      return DropdownButtonFormField<String>(
        initialValue: selected.isEmpty ? null : selected.first.id,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final option in options)
            DropdownMenuItem(
              value: option.id,
              child: Text(option.label, overflow: TextOverflow.ellipsis),
            ),
        ],
        validator: (value) => value == null
            ? 'Ajoutez d’abord un élément dans « ${_entityLabel(collection)} ».'
            : null,
        onChanged: (value) {
          if (value == null) return;
          final item = options.firstWhere((option) => option.id == value);
          onChanged(item);
        },
      );
    }

    if (!widget.firebaseReady) return dropdown(_catalogOptions[collection]!);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _catalogStreams[collection],
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(
            'Chargement de « $label » impossible.',
            style: const TextStyle(color: EmigTheme.red),
          );
        }
        if (!snapshot.hasData) return dropdown(_catalogOptions[collection]!);
        final options = snapshot.data!.docs.map((document) {
          final data = document.data();
          final name = data['name'] as String? ?? document.id;
          final volume = (data['volumeHours'] as num?)?.toDouble();
          return (
            id: document.id,
            name: name,
            label: collection == 'matieres' && volume != null
                ? '$name (${volume.toStringAsFixed(0)}h)'
                : name,
          );
        }).toList();
        return dropdown(options);
      },
    );
  }

  Widget _entityList(BuildContext context) {
    final collection = switch (_section) {
      1 => 'matieres',
      2 => 'salles',
      3 => 'enseignants',
      _ => 'classes',
    };
    final title = _entityLabel(collection);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _addRecord(collection),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.firebaseReady)
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection(collection)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text(
                  'Chargement des données impossible. Vérifiez les règles Firestore.',
                  style: TextStyle(color: EmigTheme.red),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.data!.docs.isEmpty) {
                return const Text(
                  'Aucune donnée enregistrée pour le moment.',
                  style: TextStyle(color: EmigTheme.muted),
                );
              }
              return Column(
                children: [
                  for (final document in snapshot.data!.docs)
                    _firestoreEntityTile(collection, document),
                ],
              );
            },
          )
        else
          for (final record in _demoRecords[collection] ?? const <String>[])
            _demoEntityTile(collection, record),
      ],
    );
  }

  Widget _firestoreEntityTile(
    String collection,
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final name = data['name'] as String? ?? document.id;
    final volume = (data['volumeHours'] as num?)?.toDouble();
    final display = collection == 'matieres' && volume != null
        ? '$name · ${volume.toStringAsFixed(0)}h'
        : name;
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        leading: Icon(_entityIcon(collection), color: EmigTheme.blue),
        title: Text(display),
        trailing: PopupMenuButton<String>(
          onSelected: (action) {
            if (action == 'edit') {
              _editRecord(
                collection: collection,
                id: document.id,
                initialName: name,
                initialVolume: volume,
              );
            } else {
              _deleteRecord(
                collection: collection,
                id: document.id,
                name: name,
              );
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('Modifier')),
            PopupMenuItem(value: 'delete', child: Text('Supprimer')),
          ],
        ),
      ),
    );
  }

  Widget _demoEntityTile(String collection, String record) {
    final name = collection == 'matieres' ? record.split(' · ').first : record;
    final hours = collection == 'matieres'
        ? double.tryParse(record.split(' · ').last.replaceAll('h', ''))
        : null;
    final id = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        leading: Icon(_entityIcon(collection), color: EmigTheme.blue),
        title: Text(record),
        trailing: PopupMenuButton<String>(
          onSelected: (action) {
            if (action == 'edit') {
              _editRecord(
                collection: collection,
                id: id,
                initialName: name,
                initialVolume: hours,
              );
            } else {
              _deleteRecord(collection: collection, id: id, name: name);
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('Modifier')),
            PopupMenuItem(value: 'delete', child: Text('Supprimer')),
          ],
        ),
      ),
    );
  }

  String _entityLabel(String collection) => switch (collection) {
    'classes' => 'Classes & promotions',
    'matieres' => 'Matières & volumes horaires',
    'salles' => 'Salles de cours',
    'enseignants' => 'Enseignants',
    _ => 'Élément',
  };

  IconData _entityIcon(String collection) => switch (collection) {
    'classes' => Icons.groups_outlined,
    'matieres' => Icons.menu_book_outlined,
    'salles' => Icons.meeting_room_outlined,
    _ => Icons.person_outline,
  };
}

class _SessionEdit {
  const _SessionEdit({
    required this.roomId,
    required this.date,
    required this.start,
    required this.end,
  });

  final String roomId;
  final DateTime date;
  final TimeOfDay start;
  final TimeOfDay end;
}

class _EntityEdit {
  const _EntityEdit({required this.name, this.volumeHours});

  final String name;
  final double? volumeHours;
}

typedef _CatalogOption = ({String id, String name, String label});
