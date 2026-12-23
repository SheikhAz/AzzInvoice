// lib/services.js: GSTR-1 rows, CSV text, backup file save and restore.
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/invoice.dart';
import 'gst.dart';

/// JavaScript's String(number), e.g. 18.0 -> '18'.
String _jsNum(num n) {
  final v = n.toDouble();
  if (v == v.roundToDouble() && v.abs() < 1e21) return v.toInt().toString();
  return v.toString();
}

/// `csvCell`
String csvCell(String? v) {
  final s = v ?? '';
  return RegExp(r'[",\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
}

String toCsv(List<List<String>> rows) => rows.map((r) => r.map(csvCell).join(',')).join('\n');

/// One row per invoice per GST rate, the shape most CAs ask for when filing GSTR-1.
List<List<String>> gstr1Rows(Iterable<Invoice> invoices) {
  const head = [
    'GSTIN of recipient',
    'Receiver name',
    'Invoice number',
    'Invoice date',
    'Invoice value',
    'Place of supply',
    'Rate %',
    'Taxable value',
    'IGST',
    'CGST',
    'SGST',
  ];
  final rows = <List<String>>[head];
  for (final inv in invoices.where((i) => i.mode == 'gst')) {
    final byRate = <double, ({double taxable, double igst, double cgst, double sgst})>{};
    for (final l in inv.calc.lines) {
      final r = byRate[l.gstRate] ?? (taxable: 0.0, igst: 0.0, cgst: 0.0, sgst: 0.0);
      byRate[l.gstRate] = (
        taxable: r.taxable + l.taxable,
        igst: r.igst + l.igst,
        cgst: r.cgst + l.cgst,
        sgst: r.sgst + l.sgst,
      );
    }
    for (final e in byRate.entries) {
      final r = e.value;
      final pos = '${inv.customer.stateCode}-${kStates[inv.customer.stateCode] ?? ''}';
      rows.add([
        inv.customer.gstin,
        inv.customer.legalName,
        inv.number,
        inv.date,
        inv.calc.grand.toStringAsFixed(2),
        pos,
        _jsNum(e.key),
        r.taxable.toStringAsFixed(2),
        r.igst.toStringAsFixed(2),
        r.cgst.toStringAsFixed(2),
        r.sgst.toStringAsFixed(2),
      ]);
    }
  }
  return rows;
}

/// `download()` of services.js: saves a text file. Returns false when the user cancels.
/// The browser downloads it; the phone opens the system save dialog.
Future<bool> saveTextFile(String name, String text, {String type = 'text/csv;charset=utf-8'}) async {
  final body = type.startsWith('text/csv') ? '\uFEFF$text' : text;
  final bytes = Uint8List.fromList(utf8.encode(body));
  final uri = await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: type.split(';').first);
  // The browser downloads the file and answers null. On a phone null means the user cancelled.
  return kIsWeb || uri != null;
}

/// The text of a picked JSON backup file. Null when the user cancels.
Future<String?> pickBackupFile() async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
  if (file == null) return null;
  return utf8.decode(await file.readAsBytes(), allowMalformed: true);
}
