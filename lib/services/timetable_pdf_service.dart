import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/scheduled_session.dart';

class TimetablePdfService {
  static const _slots = [
    (start: (8, 0), label: '08:00 - 10:00', isBreak: false),
    (start: (10, 0), label: '10:00 - 10:15 · PAUSE', isBreak: true),
    (start: (10, 15), label: '10:15 - 12:15', isBreak: false),
    (start: (12, 15), label: '12:15 - 14:30 · PAUSE', isBreak: true),
    (start: (14, 30), label: '14:30 - 16:30', isBreak: false),
    (start: (16, 30), label: '16:30 - 16:45 · PAUSE', isBreak: true),
    (start: (16, 45), label: '16:45 - 18:45', isBreak: false),
  ];

  static const _days = [
    'LUNDI 07',
    'MARDI 08',
    'MERCREDI 09',
    'JEUDI 10',
    'VENDREDI 11',
    'SAMEDI 12',
  ];

  Future<void> shareWeek({
    required List<ScheduledSession> sessions,
    required String className,
  }) async {
    final document = pw.Document();
    final logoData = await rootBundle.load('assets/images/emig_logo.png');
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());
    final blue = PdfColor.fromInt(0xFF124C97);
    final paleBlue = PdfColor.fromInt(0xFFEAF1FA);
    final red = PdfColor.fromInt(0xFFEC1C24);
    final border = PdfColor.fromInt(0xFFC3C6D3);
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: pw.BoxDecoration(color: blue),
        children: [
          _cell(
            'HORAIRES',
            color: PdfColors.white,
            bold: true,
            background: blue,
          ),
          for (final day in _days)
            _cell(day, color: PdfColors.white, bold: true, background: blue),
        ],
      ),
    ];

    for (var slotIndex = 0; slotIndex < _slots.length; slotIndex++) {
      final slot = _slots[slotIndex];
      final background = slot.isBreak
          ? PdfColor.fromInt(0xFFEDEDF4)
          : slotIndex.isEven
          ? paleBlue
          : PdfColors.white;
      final cells = <pw.Widget>[
        _cell(
          slot.label,
          color: blue,
          bold: true,
          background: slotIndex.isEven ? paleBlue : PdfColors.white,
        ),
      ];
      for (var dayIndex = 0; dayIndex < _days.length; dayIndex++) {
        if (slot.isBreak) {
          cells.add(_cell('', background: background));
          continue;
        }
        final date = DateTime(2026, 12, 7 + dayIndex);
        final session = sessions.where((item) {
          return item.startAt.year == date.year &&
              item.startAt.month == date.month &&
              item.startAt.day == date.day &&
              item.startAt.hour == slot.start.$1 &&
              item.startAt.minute == slot.start.$2;
        }).firstOrNull;
        if (session == null) {
          cells.add(_cell('', background: background));
          continue;
        }
        final status = session.cancelled
            ? '\nANNULÉ'
            : session.previousRoomName == null
            ? ''
            : '\nSalle modifiée';
        final room = session.cancelled ? '' : '\n${session.roomName}';
        cells.add(
          _cell(
            '${session.subjectName}\n${session.teacherName}$room$status',
            color: session.cancelled ? red : PdfColors.black,
            background: background,
          ),
        );
      }
      rows.add(pw.TableRow(children: cells));
    }
    final totalMinutes = sessions.fold<int>(
      0,
      (total, session) =>
          total + (session.cancelled ? 0 : session.duration.inMinutes),
    );
    final totalHours = totalMinutes ~/ 60;
    final remainingMinutes = totalMinutes % 60;

    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Image(logo, width: 44, height: 44),
                pw.SizedBox(width: 10),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'ÉCOLE DES MINES, DE L’INDUSTRIE ET DE LA GÉOLOGIE (EMIG)',
                      style: pw.TextStyle(
                        color: blue,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'DIRECTION DES ÉTUDES · DÉPARTEMENT GÉNIE INFORMATIQUE',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      'EMPLOI DE TEMPS $className · SEMAINE DU 07 AU 12 DÉCEMBRE 2026',
                      style: pw.TextStyle(
                        color: blue,
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Expanded(
              child: pw.Table(
                border: pw.TableBorder.all(color: border, width: 0.6),
                columnWidths: {
                  0: const pw.FlexColumnWidth(1.05),
                  for (var index = 1; index <= 6; index++)
                    index: const pw.FlexColumnWidth(2),
                },
                children: rows,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'EMIG Chrono · Volume hebdomadaire : '
              '$totalHours h${remainingMinutes == 0 ? '' : ' $remainingMinutes min'} · '
              'Document généré depuis l’emploi du temps.',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => document.save());
  }

  static pw.Widget _cell(
    String text, {
    PdfColor color = PdfColors.black,
    PdfColor? background,
    bool bold = false,
  }) {
    return pw.Container(
      color: background,
      height: 48,
      padding: const pw.EdgeInsets.all(5),
      alignment: pw.Alignment.centerLeft,
      child: pw.Text(
        text,
        maxLines: 5,
        style: pw.TextStyle(
          color: color,
          fontSize: 7.3,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }
}
