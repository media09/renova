import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class SalesPdfService{
 static Future<void> quotation({required Map<String,dynamic> organization,required Map<String,dynamic> client,required Map<String,dynamic> document,required List<Map<String,dynamic>> lines}) async{
  await _render(kind:'DEVIS',organization:organization,client:client,document:document,lines:lines);
 }
 static Future<void> invoice({required Map<String,dynamic> organization,required Map<String,dynamic> client,required Map<String,dynamic> document,required List<Map<String,dynamic>> lines}) async{
  await _render(kind:'FACTURE',organization:organization,client:client,document:document,lines:lines);
 }
 static Future<void> _render({required String kind,required Map<String,dynamic> organization,required Map<String,dynamic> client,required Map<String,dynamic> document,required List<Map<String,dynamic>> lines}) async{
  final pdf=pw.Document();
  final navy=PdfColor.fromHex('#101C2C');final gold=PdfColor.fromHex('#D9A441');final grey=PdfColor.fromHex('#667085');
  final currency=(document['currency_code']??'XAF').toString();
  pdf.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,margin:const pw.EdgeInsets.all(36),build:(context)=>[
   pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
    pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
     pw.Text('RENOVA',style:pw.TextStyle(fontSize:24,fontWeight:pw.FontWeight.bold,color:navy)),
     pw.Text('Construire mieux. Gérer intelligemment.',style:pw.TextStyle(fontSize:9,color:grey)),
     pw.SizedBox(height:8),
     pw.Text((organization['name']??'Entreprise').toString(),style:pw.TextStyle(fontSize:12,fontWeight:pw.FontWeight.bold)),
     if((organization['address']??'').toString().isNotEmpty)pw.Text(organization['address'].toString(),style:const pw.TextStyle(fontSize:9)),
     if((organization['phone']??'').toString().isNotEmpty)pw.Text(organization['phone'].toString(),style:const pw.TextStyle(fontSize:9)),
    ]),
    pw.Container(padding:const pw.EdgeInsets.symmetric(horizontal:14,vertical:10),decoration:pw.BoxDecoration(color:navy,borderRadius:pw.BorderRadius.circular(5)),child:pw.Text(kind,style:pw.TextStyle(fontSize:16,fontWeight:pw.FontWeight.bold,color:PdfColors.white))),
   ]),
   pw.SizedBox(height:24),
   pw.Container(height:3,color:gold),
   pw.SizedBox(height:18),
   pw.Row(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
    pw.Expanded(child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
     pw.Text('DESTINATAIRE',style:pw.TextStyle(fontSize:8,fontWeight:pw.FontWeight.bold,color:grey)),
     pw.SizedBox(height:5),
     pw.Text((client['display_name']??client['name']??'Client').toString(),style:pw.TextStyle(fontSize:12,fontWeight:pw.FontWeight.bold,color:navy)),
     if((client['address']??'').toString().isNotEmpty)pw.Text(client['address'].toString(),style:const pw.TextStyle(fontSize:9)),
     if((client['phone']??'').toString().isNotEmpty)pw.Text(client['phone'].toString(),style:const pw.TextStyle(fontSize:9)),
     if((client['email']??'').toString().isNotEmpty)pw.Text(client['email'].toString(),style:const pw.TextStyle(fontSize:9)),
    ])),
    pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.end,children:[
     pw.Text('N° '+(document['number']??'').toString(),style:pw.TextStyle(fontSize:11,fontWeight:pw.FontWeight.bold,color:navy)),
     pw.Text('Date : '+(document['issue_date']??DateTime.now().toIso8601String().substring(0,10)).toString(),style:const pw.TextStyle(fontSize:9)),
     if(document['valid_until']!=null)pw.Text('Validité : '+document['valid_until'].toString(),style:const pw.TextStyle(fontSize:9)),
     if(document['due_date']!=null)pw.Text('Échéance : '+document['due_date'].toString(),style:const pw.TextStyle(fontSize:9)),
    ]),
   ]),
   pw.SizedBox(height:22),
   pw.TableHelper.fromTextArray(
    headers:['Désignation','Unité','Quantité','Prix unitaire','Remise','Montant'],
    data:lines.map((l)=>[
     (l['description']??'').toString(),
     (l['unit']??'').toString(),
     (l['quantity']??0).toString(),
     _money(l['unit_price'],currency),
     (l['discount_percent']??0).toString()+' %',
     _money(l['line_total'],currency),
    ]).toList(),
    headerDecoration:pw.BoxDecoration(color:navy),
    headerStyle:pw.TextStyle(fontSize:8,fontWeight:pw.FontWeight.bold,color:PdfColors.white),
    cellStyle:const pw.TextStyle(fontSize:8),
    cellAlignments:{0:pw.Alignment.centerLeft,1:pw.Alignment.center,2:pw.Alignment.centerRight,3:pw.Alignment.centerRight,4:pw.Alignment.centerRight,5:pw.Alignment.centerRight},
    border:pw.TableBorder.all(color:PdfColors.grey300,width:.4),
    cellPadding:const pw.EdgeInsets.all(6),
   ),
   pw.SizedBox(height:18),
   pw.Align(alignment:pw.Alignment.centerRight,child:pw.Container(width:220,child:pw.Column(children:[
    _totalRow('Sous-total',document['subtotal'],currency,grey),
    if((document['discount_total'] as num? ?? 0)>0)_totalRow('Remises',document['discount_total'],currency,grey),
    _totalRow('Taxes',document['tax_total'],currency,grey),
    pw.Divider(color:gold,thickness:1.5),
    _totalRow('TOTAL',document['total'],currency,navy,bold:true),
    if(document['amount_paid']!=null)_totalRow('Déjà payé',document['amount_paid'],currency,grey),
    if(document['amount_paid']!=null)_totalRow('Reste à payer',((document['total'] as num)-(document['amount_paid'] as num)),currency,navy,bold:true),
   ]))),
   if((document['notes']??'').toString().isNotEmpty)pw.Padding(padding:const pw.EdgeInsets.only(top:24),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
    pw.Text('NOTES',style:pw.TextStyle(fontSize:8,fontWeight:pw.FontWeight.bold,color:grey)),
    pw.SizedBox(height:5),pw.Text(document['notes'].toString(),style:const pw.TextStyle(fontSize:9)),
   ])),
   pw.Divider(color:PdfColors.grey300),
   pw.Text('Document généré par RENOVA • Les montants sont exprimés en '+currency,style:pw.TextStyle(fontSize:8,color:grey)),
  ]));
  final bytes=await pdf.save();
  await Printing.layoutPdf(name:(document['number']??'renova-document').toString()+'.pdf',onLayout:(_) async=>bytes);
 }
 static pw.Widget _totalRow(String label,dynamic amount,String currency,PdfColor color,{bool bold=false})=>pw.Padding(padding:const pw.EdgeInsets.symmetric(vertical:3),child:pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[
  pw.Text(label,style:pw.TextStyle(fontSize:bold?10:8,fontWeight:bold?pw.FontWeight.bold:pw.FontWeight.normal,color:color)),
  pw.Text(_money(amount,currency),style:pw.TextStyle(fontSize:bold?10:8,fontWeight:bold?pw.FontWeight.bold:pw.FontWeight.normal,color:color)),
 ]));
 static String _money(dynamic value,String currency){final n=value is num?value:num.tryParse(value?.toString()??'0')??0;return n.toStringAsFixed(0)+' '+currency;}
}
