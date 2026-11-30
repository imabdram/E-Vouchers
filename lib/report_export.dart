import 'dart:io';

import 'package:excel_plus/excel_plus.dart' as xls;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'vouchers.dart';
import 'widgets.dart';

const _headerHex = 'FF0F1B2A';
const _brandHex = 'FFE11929';

xls.CellStyle get _headerStyle => xls.CellStyle(
      bold: true,
      fontSize: 11,
      fontColorHex: xls.ExcelColor.white,
      backgroundColorHex: xls.ExcelColor.fromHexString(_headerHex),
      horizontalAlign: xls.HorizontalAlign.Center,
      verticalAlign: xls.VerticalAlign.Center,
      bottomBorder: xls.Border(borderStyle: xls.BorderStyle.Thin),
    );

xls.CellStyle get _titleStyle => xls.CellStyle(
      bold: true,
      fontSize: 16,
      fontColorHex: xls.ExcelColor.fromHexString(_headerHex),
    );

xls.CellStyle get _labelStyle => xls.CellStyle(
      bold: true,
      fontSize: 11,
      fontColorHex: xls.ExcelColor.fromHexString('FF73808F'),
    );

xls.CellStyle get _moneyStyle => xls.CellStyle(
      fontSize: 11,
      bold: true,
      fontColorHex: xls.ExcelColor.fromHexString(_brandHex),
    );

/// Builds the monthly workbook and returns the file path.
///
/// Sheets: Summary, Daily, Senders and Transactions.
Future<String> writeMonthWorkbook({
  required int year,
  required int month,
  required List<Voucher> allVouchers,
}) async {
  final report = buildMonthReport(allVouchers, year, month);
  final vouchers = vouchersInMonth(allVouchers, year, month)
    ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
  final imported = vouchers.where((v) => v.isImported).length;

  final excel = xls.Excel.createExcel();
  final summary = excel['Summary'];
  final daily = excel['Daily'];
  final senders = excel['Senders'];
  final list = excel['Transactions'];

  void width(xls.Sheet sheet, List<double> widths) {
    for (var i = 0; i < widths.length; i++) {
      sheet.setColumnWidth(i, widths[i]);
    }
  }

  void header(xls.Sheet sheet, List<String> labels) {
    sheet.appendRow(labels.map<xls.CellValue>(xls.TextCellValue.new).toList());
    final row = sheet.maxRows - 1;
    sheet.setRowHeight(row, 22);
    for (var c = 0; c < labels.length; c++) {
      sheet
          .cell(xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row))
          .cellStyle = _headerStyle;
    }
  }

  // ----- Summary -----------------------------------------------------------
  width(summary, [30, 40]);
  summary.appendRow([xls.TextCellValue('E-VOUCHER MONTHLY REPORT')]);
  summary.cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).cellStyle =
      _titleStyle;
  summary.appendRow([xls.TextCellValue('${monthLabel(month)} $year')]);
  summary.cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).cellStyle =
      _labelStyle;
  summary.appendRow([]);

  void summaryRow(String label, xls.CellValue value, {bool money = false}) {
    summary.appendRow([xls.TextCellValue(label), value]);
    final row = summary.maxRows - 1;
    summary
        .cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row))
        .cellStyle = _labelStyle;
    summary
        .cell(xls.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row))
        .cellStyle = money ? _moneyStyle : xls.CellStyle(fontSize: 11);
  }

  summaryRow('Total amount', xls.DoubleCellValue(report.total), money: true);
  summaryRow('Vouchers', xls.IntCellValue(report.count));
  summaryRow('Senders', xls.IntCellValue(report.senders.length));
  summaryRow('Imported from statement', xls.IntCellValue(imported));
  summaryRow('Average per day', xls.DoubleCellValue(report.averagePerDay),
      money: true);
  summaryRow('Average per voucher',
      xls.DoubleCellValue(report.averagePerVoucher), money: true);
  summary.appendRow([]);
  summaryRow('Generated',
      xls.TextCellValue(DateTime.now().toString().substring(0, 19)));

  // ----- Daily -------------------------------------------------------------
  width(daily, [16, 14, 12, 16]);
  header(daily, ['Date', 'Day', 'Vouchers', 'Amount']);
  for (var day = 1; day <= report.days; day++) {
    final date = DateTime(year, month, day);
    daily.appendRow([
      xls.TextCellValue(formatDate(date)),
      xls.TextCellValue(weekdayNames[date.weekday - 1]),
      xls.IntCellValue(report.byDayCount[day] ?? 0),
      xls.DoubleCellValue(report.byDay[day] ?? 0),
    ]);
  }
  final totalRow = daily.maxRows;
  daily.appendRow([
    xls.TextCellValue('TOTAL'),
    xls.TextCellValue(''),
    xls.IntCellValue(report.count),
    xls.DoubleCellValue(report.total),
  ]);
  for (var c = 0; c < 4; c++) {
    daily
        .cell(xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: totalRow))
        .cellStyle = xls.CellStyle(bold: true, fontSize: 11);
  }

  // ----- Senders -----------------------------------------------------------
  width(senders, [6, 24, 18, 12, 14, 10]);
  header(senders, ['#', 'Sender', 'Number', 'Vouchers', 'Amount', 'Share']);
  for (var i = 0; i < report.senders.length; i++) {
    final s = report.senders[i];
    senders.appendRow([
      xls.IntCellValue(i + 1),
      xls.TextCellValue(s.label),
      xls.TextCellValue(s.number),
      xls.IntCellValue(s.count),
      xls.DoubleCellValue(s.total),
      xls.TextCellValue(
          report.total == 0 ? '0%' : '${(s.total / report.total * 100).round()}%'),
    ]);
  }

  // ----- Transactions ------------------------------------------------------
  width(list, [14, 10, 12, 14, 14, 24]);
  header(list, ['Date', 'Time', 'Sender', 'Amount', 'Source', 'Reference']);
  for (final v in vouchers) {
    list.appendRow([
      xls.TextCellValue(formatDate(v.receivedAt)),
      xls.TextCellValue(formatTime(v.receivedAt)),
      xls.TextCellValue(v.displaySender),
      xls.DoubleCellValue(v.amount),
      xls.TextCellValue(v.sourceLabel),
      xls.TextCellValue(v.transactionId.isNotEmpty ? v.transactionId : v.messageId),
    ]);
  }

  if (excel.tables.containsKey('Sheet1')) excel.delete('Sheet1');
  excel.setDefaultSheet('Summary');

  final bytes = excel.save();
  if (bytes == null) throw Exception('Could not build the Excel file');

  final dir = await getTemporaryDirectory();
  final file = File(p.join(
    dir.path,
    'E-Vouchers_${year}_${month.toString().padLeft(2, '0')}.xlsx',
  ));
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// Builds the workbook and opens the Android share sheet.
Future<void> shareMonthReport({
  required int year,
  required int month,
  required List<Voucher> vouchers,
}) async {
  final path = await writeMonthWorkbook(
    year: year,
    month: month,
    allVouchers: vouchers,
  );
  await SharePlus.instance.share(ShareParams(
    files: [
      XFile(path,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
    ],
    subject: 'E-vouchers ${monthLabel(month)} $year',
    text: 'E-voucher report for ${monthLabel(month)} $year',
  ));
}
