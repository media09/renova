import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class TenderPdfService {
  static Future<void> printTender({
    required Map<String, dynamic> organization,
    required Map<String, dynamic> tender,
    required List<Map<String, dynamic>> items,
  }) async {
    final pdf = pw.Document();
    final navy = PdfColor.fromHex('#123B78');
    final gold = PdfColor.fromHex('#FFB000');
    String money(dynamic value) {
      final n = value is num ? value : num.tryParse(value?.toString() ?? '') ?? 0;
      return n.toStringAsFixed(0) + ' FCFA';
    }
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(34),
      build: (context) => [
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('RENOVA', style: pw.TextStyle(fontSize: 25, fontWeight: pw.FontWeight.bold, color: navy)),
            pw.Text('OFFRE TECHNIQUE ET FINANCIÈRE', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: gold)),
            pw.SizedBox(height: 8),
            pw.Text(organization['name']?.toString() ?? 'Entreprise', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            if ((organization['city'] ?? '').toString().isNotEmpty) pw.Text(organization['city'].toString()),
          ]),
          pw.Container(padding: const pw.EdgeInsets.all(12), color: navy, child: pw.Text(tender['reference'].toString(), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold))),
        ]),
        pw.SizedBox(height: 16),
        pw.Container(height: 3, color: gold),
        pw.SizedBox(height: 18),
        pw.Text(tender['title'].toString(), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: navy)),
        pw.SizedBox(height: 10),
        pw.Text('MAÎTRE D’OUVRAGE', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: navy)),
        pw.Text(tender['client_name'].toString(), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        if ((tender['client_contact'] ?? '').toString().isNotEmpty) pw.Text(tender['client_contact'].toString()),
        if ((tender['project_location'] ?? '').toString().isNotEmpty) pw.Text('Lieu : ' + tender['project_location'].toString()),
        if (tender['submission_deadline'] != null) pw.Text('Date limite : ' + tender['submission_deadline'].toString()),
        if (tender['estimated_duration_days'] != null) pw.Text('Durée prévisionnelle : ' + tender['estimated_duration_days'].toString() + ' jours'),
        if ((tender['description'] ?? '').toString().isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text('1. OBJET ET PÉRIMÈTRE', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: navy)),
          pw.SizedBox(height: 5),
          pw.Text(tender['description'].toString()),
        ],
        if ((tender['technical_methodology'] ?? '').toString().isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.Text('2. MÉTHODOLOGIE TECHNIQUE', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: navy)),
          pw.SizedBox(height: 5),
          pw.Text(tender['technical_methodology'].toString()),
        ],
        pw.SizedBox(height: 16),
        pw.Text('3. DÉTAIL QUANTITATIF ET ESTIMATIF (DQE)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: navy)),
        pw.SizedBox(height: 8),
        pw.TableHelper.fromTextArray(
          headers: ['Lot / désignation', 'Unité', 'Qté', 'Prix unitaire', 'Total'],
          data: items.map((item) => [
            item['lot_name'].toString() + '\n' + item['description'].toString(),
            item['unit'].toString(),
            item['quantity'].toString(),
            money(item['unit_price']),
            money((item['quantity'] as num) * (item['unit_price'] as num)),
          ]).toList(),
          headerDecoration: pw.BoxDecoration(color: navy),
          headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 8),
          cellStyle: const pw.TextStyle(fontSize: 8),
          border: pw.TableBorder.all(color: PdfColors.grey300, width: .4),
          cellPadding: const pw.EdgeInsets.all(6),
        ),
        pw.SizedBox(height: 14),
        pw.Align(alignment: pw.Alignment.centerRight, child: pw.Container(width: 240, child: pw.Column(children: [
          _total('Coût direct', tender['direct_cost'], money, false),
          _total('Frais généraux', tender['overhead_amount'], money, false),
          _total('Imprévus', tender['contingency_amount'], money, false),
          _total('Marge bénéficiaire', tender['profit_amount'], money, false),
          pw.Divider(color: gold, thickness: 1.5),
          _total('MONTANT TOTAL PROPOSÉ', tender['proposed_total'], money, true),
        ]))),
        if ((tender['payment_terms'] ?? '').toString().isNotEmpty) ...[
          pw.SizedBox(height: 18),
          pw.Text('4. CONDITIONS DE PAIEMENT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: navy)),
          pw.SizedBox(height: 5),
          pw.Text(tender['payment_terms'].toString()),
        ],
        pw.SizedBox(height: 28),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Column(children: [pw.Text('Pour l’entreprise'), pw.SizedBox(height: 38), pw.Text('Signature et cachet')]),
          pw.Column(children: [pw.Text('Pour le maître d’ouvrage'), pw.SizedBox(height: 38), pw.Text('Bon pour accord')]),
        ]),
        pw.Divider(color: PdfColors.grey300),
        pw.Text('Dossier généré par RENOVA · Montants exprimés en FCFA', style: const pw.TextStyle(fontSize: 8)),
      ],
    ));
    final bytes = await pdf.save();
    await Printing.layoutPdf(
      name: (tender['reference']?.toString() ?? 'RENOVA-soumission') + '.pdf',
      onLayout: (_) async => bytes,
    );
  }

  static pw.Widget _total(String label, dynamic amount, String Function(dynamic) money, bool bold) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Expanded(child: pw.Text(label, style: pw.TextStyle(fontSize: bold ? 9 : 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
        pw.Text(money(amount), style: pw.TextStyle(fontSize: bold ? 9 : 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
      ]),
    );
  }
}
