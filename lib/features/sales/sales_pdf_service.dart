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
  final navy=PdfColor.fromHex('#10263D');final gold=PdfColor.fromHex('#FFB51B');final grey=PdfColor.fromHex('#667085');
  final currencyCode=(document['currency_code']??'XAF').toString();final currency=currencyCode=='XAF'?'FCFA':currencyCode;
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
    if((document['discount_total'] as num? ?? 0)>0)_totalRow('Remises',-((document['discount_total'] as num?)??0),currency,grey),
    _totalRow('Taxes',document['tax_total'],currency,grey),
    pw.Divider(color:gold,thickness:1.5),
    _totalRow('TOTAL',document['total'],currency,navy,bold:true),
    if(document['amount_paid']!=null)_totalRow('Déjà payé',document['amount_paid'],currency,grey),
    if(document['amount_paid']!=null)_totalRow('Reste à payer',((document['total'] as num)-(document['amount_paid'] as num)),currency,navy,bold:true),
   ]))),
   if(kind=='DEVIS' && ((document['project_title']??'').toString().isNotEmpty || (document['scope_description']??'').toString().isNotEmpty))
    _detailBlock('PRÉSENTATION DU PROJET',[
     if((document['project_title']??'').toString().isNotEmpty) 'Projet : ${document['project_title']}',
     if((document['project_type']??'').toString().isNotEmpty) 'Nature : ${_projectTypeLabel(document['project_type'].toString())}',
     if((document['project_location']??'').toString().isNotEmpty) 'Localisation : ${document['project_location']}',
     if(document['estimated_duration_days']!=null) 'Durée estimée : ${document['estimated_duration_days']} jour(s)',
     if((document['scope_description']??'').toString().isNotEmpty) 'Périmètre : ${document['scope_description']}',
    ]),
   if(kind=='DEVIS' && (document['payment_terms']??'').toString().isNotEmpty)
    _detailBlock('MODALITÉS DE PAIEMENT',[document['payment_terms'].toString()]),
   if(kind=='DEVIS' && (document['exclusions']??'').toString().isNotEmpty)
    _detailBlock('PRESTATIONS NON INCLUSES',[document['exclusions'].toString()]),
   if(kind=='DEVIS' && (document['assumptions']??'').toString().isNotEmpty)
    _detailBlock('HYPOTHÈSES ET RÉSERVES TECHNIQUES',[document['assumptions'].toString()]),
   if(kind=='DEVIS' && (document['warranty_terms']??'').toString().isNotEmpty)
    _detailBlock('GARANTIE ET RÉCEPTION',[document['warranty_terms'].toString()]),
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
 static pw.Widget _detailBlock(String title,List<String> lines)=>pw.Container(
  width:double.infinity,
  margin:const pw.EdgeInsets.only(top:14),
  padding:const pw.EdgeInsets.all(12),
  decoration:pw.BoxDecoration(
   color:PdfColor.fromHex('#F3F6F9'),
   border:pw.Border(left:pw.BorderSide(color:PdfColor.fromHex('#FFB51B'),width:3)),
  ),
  child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
   pw.Text(title,style:pw.TextStyle(fontSize:8,fontWeight:pw.FontWeight.bold,color:PdfColor.fromHex('#10263D'))),
   pw.SizedBox(height:6),
   ...lines.map((line)=>pw.Padding(padding:const pw.EdgeInsets.only(bottom:3),child:pw.Text(line,style:const pw.TextStyle(fontSize:9)))),
  ]),
 );
 static String _projectTypeLabel(String value)=>switch(value){
  'building'=>'Construction neuve','renovation'=>'Rénovation / réhabilitation',
  'architecture'=>'Études architecturales','engineering'=>'Études techniques / ingénierie',
  'finishing'=>'Finitions et aménagement','roadworks'=>'Voirie et terrassement',_=>'Autres travaux',
 };
 static pw.Widget _totalRow(String label,dynamic amount,String currency,PdfColor color,{bool bold=false})=>pw.Padding(padding:const pw.EdgeInsets.symmetric(vertical:3),child:pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[
  pw.Text(label,style:pw.TextStyle(fontSize:bold?10:8,fontWeight:bold?pw.FontWeight.bold:pw.FontWeight.normal,color:color)),
  pw.Text(_money(amount,currency),style:pw.TextStyle(fontSize:bold?10:8,fontWeight:bold?pw.FontWeight.bold:pw.FontWeight.normal,color:color)),
 ]));
 static String _money(dynamic value,String currency){final n=value is num?value:num.tryParse(value?.toString()??'0')??0;return n.toStringAsFixed(0)+' '+currency;}
}
