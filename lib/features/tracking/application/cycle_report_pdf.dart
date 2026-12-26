import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../period_care/domain/body_svg.dart';
import '../domain/cycle_report.dart';

// Drawn on the phone from the bundled fonts. Nothing is fetched and nothing
// is written here: the caller decides where the bytes go.

const _ink = PdfColor.fromInt(0xFF2B2230);
const _muted = PdfColor.fromInt(0xFF6B6170);
const _line = PdfColor.fromInt(0xFFD9D2DC);
const _fill = PdfColor.fromInt(0xFF9E3D5C);

Future<Uint8List> buildCycleReportPdf(
  CycleReport report, {
  required ByteData regular,
  required ByteData bold,
}) async {
  // The bundled font covers Latin scripts. Say so instead of printing boxes
  // when a note uses another script or an emoji.
  final glyphs = TtfParser(regular).charToGlyphIndexMap;
  var replaced = false;
  String safe(String text) {
    final out = StringBuffer();
    for (final rune in text.runes) {
      if (rune == 0x0A || glyphs.containsKey(rune)) {
        out.writeCharCode(rune);
      } else {
        replaced = true;
        out.write('?');
      }
    }
    return out.toString();
  }

  final title =
      'Cycle report, ${reportDay(report.start)} to '
      '${reportDay(report.end)}';
  final document = pw.Document(
    title: title,
    creator: 'CycleCare',
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
    ),
  );

  pw.Widget heading(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 5),
    child: pw.Text(
      safe(text),
      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
    ),
  );

  final body = <pw.Widget>[
    if (report.name != null)
      pw.Text(
        safe('Name: ${report.name}'),
        style: const pw.TextStyle(fontSize: 11, color: _ink),
      ),
    pw.Text(
      'Made on ${reportDay(report.created)}. ${CycleReport.disclaimer}',
      style: const pw.TextStyle(fontSize: 9, color: _muted),
    ),
    for (final section in report.sections) ...[
      // Keeps a heading with the start of its section.
      pw.NewPage(freeSpace: 90),
      heading(section.title),
      for (final block in section.blocks)
        ...switch (block) {
          ReportLines(:final lines) => [
            for (final line in lines)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text(
                  safe(line),
                  style: const pw.TextStyle(fontSize: 10, color: _ink),
                  // A long note may need more than one page.
                  overflow: pw.TextOverflow.span,
                ),
              ),
          ],
          ReportTable() => [_table(block, safe)],
          ReportBleedingStrip() => _strip(block),
          ReportPainChart() => [_painChart(block)],
          ReportBodyMap(:final levels) => [
            pw.SvgImage(svg: bodySvg(levels), height: 250),
          ],
        },
    ],
  ];
  if (replaced) {
    body.add(
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Text(
          'Some characters could not be printed and appear as "?". The plain '
          'text report keeps them.',
          style: const pw.TextStyle(fontSize: 9, color: _muted),
        ),
      ),
    );
  }

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(42, 40, 42, 40),
      // A year of daily medicines runs to several pages; the package stops
      // at 20 by default.
      maxPages: 200,
      header: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 10),
        child: pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: context.pageNumber == 1 ? 18 : 9,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ),
      footer: (context) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'CycleCare. Self-recorded. Not a diagnosis.',
            style: const pw.TextStyle(fontSize: 8, color: _muted),
          ),
          pw.Text(
            '${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: _muted),
          ),
        ],
      ),
      build: (_) => body,
    ),
  );
  return document.save();
}

pw.Widget _table(ReportTable table, String Function(String) safe) =>
    pw.TableHelper.fromTextArray(
      headers: [for (final header in table.headers) safe(header)],
      data: [
        for (final row in table.rows) [for (final cell in row) safe(cell)],
      ],
      border: const pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _line, width: 0.5),
        bottom: pw.BorderSide(color: _line, width: 0.5),
      ),
      headerStyle: pw.TextStyle(
        fontSize: 9,
        color: _muted,
        fontWeight: pw.FontWeight.bold,
      ),
      cellStyle: const pw.TextStyle(fontSize: 10, color: _ink),
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4),
      cellAlignment: pw.Alignment.topLeft,
      headerAlignment: pw.Alignment.topLeft,
    );

List<pw.Widget> _strip(ReportBleedingStrip strip) {
  pw.Widget row(String label, List<pw.Widget> cells) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 1.5),
    child: pw.Row(
      children: [
        pw.SizedBox(
          width: 58,
          child: pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
        ),
        ...cells,
      ],
    ),
  );
  const cell = 9.6;
  return [
    row('Cycle day', [
      for (var day = 1; day <= reportStripDays; day++)
        pw.SizedBox(
          width: cell,
          child: pw.Text(
            day == 1 || day % 5 == 0 ? '$day' : '',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 6, color: _muted),
          ),
        ),
    ]),
    for (final line in strip.rows)
      row(reportDay(line.start), [
        for (final mark in line.days)
          pw.Container(
            width: cell,
            height: 11,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              color: mark.strength == 0
                  ? PdfColors.white
                  : _blend(mark.strength),
              border: pw.Border.all(color: _line, width: 0.4),
            ),
            child: pw.Text(
              mark.letter,
              style: pw.TextStyle(
                fontSize: 6.5,
                color: mark.strength > 0.5 ? PdfColors.white : _ink,
              ),
            ),
          ),
      ]),
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 3),
      child: pw.Text(
        ReportBleedingStrip.legend,
        style: const pw.TextStyle(fontSize: 8, color: _muted),
      ),
    ),
  ];
}

PdfColor _blend(double strength) {
  double mix(double channel) => 1 - (1 - channel) * strength;
  return PdfColor(mix(_fill.red), mix(_fill.green), mix(_fill.blue));
}

pw.Widget _painChart(ReportPainChart chart) {
  final byDay = {for (final day in chart.days) day.cycleDay: day};
  final last = chart.days.last.cycleDay < 28 ? 28 : chart.days.last.cycleDay;
  const height = 60.0, cell = 11.0;
  pw.Widget labels(String Function(int day) label) => pw.Row(
    children: [
      for (var day = 1; day <= last; day++)
        pw.SizedBox(
          width: cell,
          child: pw.Text(
            label(day),
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 6, color: _muted),
          ),
        ),
    ],
  );
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(height: 6),
      pw.Text(
        'Average pain by cycle day, 0 to 10. Under each bar: the cycle day, '
        'then how many days it averages.',
        style: const pw.TextStyle(fontSize: 8, color: _muted),
      ),
      pw.SizedBox(height: 4),
      pw.Container(
        width: last * cell,
        height: height + 10,
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _muted, width: 0.5)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            for (var day = 1; day <= last; day++)
              pw.SizedBox(
                width: cell,
                child: byDay[day] == null
                    ? pw.SizedBox()
                    : pw.Column(
                        mainAxisSize: pw.MainAxisSize.min,
                        children: [
                          pw.Text(
                            byDay[day]!.average.toStringAsFixed(0),
                            style: const pw.TextStyle(fontSize: 6),
                          ),
                          pw.Container(
                            width: 8,
                            height: 1 + (height - 1) * byDay[day]!.average / 10,
                            color: _fill,
                          ),
                        ],
                      ),
              ),
          ],
        ),
      ),
      labels((day) => day == 1 || day % 5 == 0 ? '$day' : ''),
      pw.SizedBox(height: 2),
      labels((day) => byDay[day] == null ? '' : '${byDay[day]!.levels.length}'),
    ],
  );
}
