import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/models/salary_model.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Membuat slip gaji bersih (A5) lalu membuka dialog cetak / simpan PDF.
Future<void> printPayslip(SalaryModel salary) async {
  final pdf = pw.Document();
  const black = PdfColor.fromInt(0xFF111111);
  const cream = PdfColor.fromInt(0xFFF5F1E8);

  final period = '${_monthName(salary.periodMonth)} ${salary.periodYear}';
  final labelStyle = pw.TextStyle(
    font: pw.Font.helveticaBold(),
    fontSize: 9,
    color: black,
  );
  final valueStyle = pw.TextStyle(
    font: pw.Font.helvetica(),
    fontSize: 10,
    color: black,
  );

  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(24),
      build: (context) {
        return pw.Container(
          decoration: pw.BoxDecoration(
            color: cream,
            border: pw.Border.all(color: black, width: 2),
          ),
          padding: const pw.EdgeInsets.all(20),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                color: black,
                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'KERJAKITA',
                      style: pw.TextStyle(
                        font: pw.Font.helveticaBold(),
                        fontSize: 16,
                        color: cream,
                      ),
                    ),
                    pw.Text(
                      'SLIP GAJI',
                      style: pw.TextStyle(
                        font: pw.Font.helveticaBold(),
                        fontSize: 12,
                        color: cream,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    period,
                    style: pw.TextStyle(
                      font: pw.Font.helveticaBold(),
                      fontSize: 14,
                      color: black,
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: pw.BoxDecoration(border: pw.Border.all(color: black, width: 1)),
                    child: pw.Text(salary.statusLabel.toUpperCase(), style: labelStyle),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
              _infoRow('Nama', salary.employeeName, labelStyle, valueStyle),
              _infoRow('Kode', salary.employeeCode, labelStyle, valueStyle),
              _infoRow('Departemen', salary.departmentName, labelStyle, valueStyle),
              _infoRow('Jenis Gaji', salary.salaryTypeName, labelStyle, valueStyle),
              pw.SizedBox(height: 12),
              pw.Divider(color: black, thickness: 1.5),
              _amountRow('Gaji Pokok', Utils.formatRupiah(salary.basicSalary), labelStyle, valueStyle),
              _amountRow('Lembur', Utils.formatRupiah(salary.overtimeAmount), labelStyle, valueStyle),
              _amountRow('Bonus', Utils.formatRupiah(salary.bonusAmount), labelStyle, valueStyle),
              _amountRow(
                'Potongan',
                '- ${Utils.formatRupiah(salary.deductionAmount)}',
                labelStyle,
                valueStyle,
              ),
              pw.Divider(color: black, thickness: 1.5),
              pw.SizedBox(height: 4),
              pw.Container(
                color: black,
                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'GAJI BERSIH',
                      style: pw.TextStyle(
                        font: pw.Font.helveticaBold(),
                        fontSize: 11,
                        color: cream,
                      ),
                    ),
                    pw.Text(
                      Utils.formatRupiah(salary.netSalary),
                      style: pw.TextStyle(
                        font: pw.Font.helveticaBold(),
                        fontSize: 16,
                        color: cream,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 32),
              pw.Text(
                salary.notes.isEmpty ? 'Dokumen dibuat oleh KerjaKita.' : salary.notes,
                style: pw.TextStyle(
                  font: pw.Font.helvetica(),
                  fontSize: 8,
                  color: black,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  await Printing.layoutPdf(
    onLayout: (format) => pdf.save(),
    name: 'Slip-Gaji-${salary.employeeCode}-${salary.periodYear}-${salary.periodMonth}.pdf',
  );
}

pw.Widget _infoRow(String label, String value, pw.TextStyle labelStyle, pw.TextStyle valueStyle) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      children: [
        pw.SizedBox(width: 80, child: pw.Text(label.toUpperCase(), style: labelStyle)),
        pw.Expanded(child: pw.Text(value, style: valueStyle)),
      ],
    ),
  );
}

pw.Widget _amountRow(String label, String value, pw.TextStyle labelStyle, pw.TextStyle valueStyle) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 5),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: labelStyle),
        pw.Text(value, style: valueStyle),
      ],
    ),
  );
}

String _monthName(int month) {
  const names = [
    '',
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return (month >= 1 && month <= 12) ? names[month] : '$month';
}
