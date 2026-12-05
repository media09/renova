import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';
import 'sales_pdf_service.dart';

class SalesWorkspacePage extends StatefulWidget{
 const SalesWorkspacePage({super.key,required this.client,this.initialLines});final SupabaseClient client;final List<Map<String,dynamic>>? initialLines;
 @override State<SalesWorkspacePage> createState()=>_SalesWorkspacePageState();
}
class _SalesWorkspacePageState extends State<SalesWorkspacePage>{
 late final WorkspaceRepository _workspace=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[];OrganizationSummary? _organization;
 List<Map<String,dynamic>> _clients=[],_quotes=[],_invoices=[],_materials=[];
 Map<String,Map<String,dynamic>> _shareResponses={};
 bool _loading=true,_canManage=false,_busy=false;int _tab=0;String? _error;
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize() async{
  setState(()=>_loading=true);
  try{_organizations=await _workspace.organizations();_organization??=_organizations.isEmpty?null:_organizations.first;await _loadData();}
  catch(_){_error='Les devis et factures n’ont pas pu être chargés.';}
  if(mounted)setState(()=>_loading=false);
  if(mounted && widget.initialLines!=null && widget.initialLines!.isNotEmpty){
   WidgetsBinding.instance.addPostFrameCallback((_) {
    if(mounted)_newQuotation(seedLines:widget.initialLines);
   });
  }
 }
 Future<void> _loadData() async{
  final org=_organization;if(org==null)return;
  final r=await Future.wait<dynamic>([
   widget.client.from('clients').select('id,display_name').eq('organization_id',org.id).order('display_name'),
   widget.client.from('quotations').select('id,client_id,project_id,number,status,issue_date,valid_until,subtotal,tax_total,discount_total,total,notes,currency_code,project_title,project_type,project_location,scope_description,estimated_duration_days,payment_terms,exclusions,assumptions,warranty_terms,revision_of,revision_number,clients(display_name)').eq('organization_id',org.id).order('created_at',ascending:false).limit(100),
   widget.client.from('invoices').select('id,client_id,number,status,issue_date,due_date,subtotal,discount_total,tax_total,total,amount_paid,notes,currency_code,clients(display_name)').eq('organization_id',org.id).order('created_at',ascending:false).limit(100),
   widget.client.rpc('has_organization_permission',params:{'p_organization_id':org.id,'p_permission':'finance.manage'}),
  ]);
  var materials=<Map<String,dynamic>>[];
  try {
   final rows=await widget.client.from('materials')
    .select('id,name,unit,default_unit_price,currency_code')
    .eq('organization_id',org.id)
    .eq('is_active',true)
    .eq('currency_code','XAF')
    .order('name')
    .limit(500);
   materials=rows.map((row)=>Map<String,dynamic>.from(row)).toList();
  } catch (_) {
   // Material pricing is an optional convenience; quotation entry remains available
   // when the current role does not have catalogue read access.
  }
  final shares=<String,Map<String,dynamic>>{};
  if(r[3]==true){
   try{
    final response=await widget.client.functions.invoke('quotation-share',body:{'action':'list','organizationId':org.id});
    final data=response.data;
    if(data is Map&&data['shares'] is List){
     for(final item in data['shares'] as List){
      if(item is Map&&item['quotationId'] is String&&!shares.containsKey(item['quotationId'] as String))shares[item['quotationId'] as String]=Map<String,dynamic>.from(item);
     }
    }
   }catch(_){}
  }
  if(!mounted)return;
  setState((){
   _clients=(r[0] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _materials=materials;
   _quotes=(r[1] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _invoices=(r[2] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _canManage=r[3]==true;_shareResponses=shares;_error=null;
  });
 }
 @override Widget build(BuildContext context){
  return Scaffold(appBar:AppBar(title:const Text('Devis et facturation'),actions:[IconButton(onPressed:_refresh,tooltip:'Actualiser',icon:const Icon(Icons.refresh))]),
   floatingActionButton:_canManage&&_tab==0&&_clients.isNotEmpty?FloatingActionButton.extended(onPressed:_busy?null:_newQuotation,icon:const Icon(Icons.add),label:const Text('Nouveau devis')):null,
   body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_Message(message:_error!,onRetry:_refresh):_organizations.isEmpty?const _Message(message:'Créez une organisation pour gérer les ventes.'):RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(18),children:[
    DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation',prefixIcon:Icon(Icons.business_outlined),border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState(()=>_organization=_organizations.firstWhere((o)=>o.id==id));await _loadData();}),
    const SizedBox(height:18),SegmentedButton<int>(segments:const [ButtonSegment(value:0,label:Text('Devis')),ButtonSegment(value:1,label:Text('Factures'))],selected:{_tab},onSelectionChanged:(s)=>setState(()=>_tab=s.first)),
    const SizedBox(height:14),
    if(_tab==0)...[
     if(_quotes.isEmpty)const _Message(message:'Aucun devis pour le moment. Créez un devis pour un client.')
     else ..._quotes.map(_quoteCard)
    ] else ...[
     if(_invoices.isEmpty)const _Message(message:'Aucune facture. Acceptez un devis pour le convertir en facture.')
     else ..._invoices.map(_invoiceCard)
    ]
   ])));
 }
 Widget _quoteCard(Map<String,dynamic> q){
  final status=q['status'].toString();final client=q['clients'] as Map?;
  final share=_shareResponses[q['id']];
  final shareStatus=share?['status']?.toString();
  final label=switch(status){'draft'=>'Brouillon','sent'=>'Envoyé','accepted'=>'Accepté','rejected'=>'Refusé','expired'=>'Expiré','converted'=>'Facturé','revised'=>'Remplacé par une révision',_=>status};
  return Card(margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:Text(q['number'].toString()+(q['revision_number']!=null&&q['revision_number']>1?' · Rév. '+q['revision_number'].toString():''),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),Text(label,style:const TextStyle(fontWeight:FontWeight.w700))]),
   const SizedBox(height:5),Text(client?['display_name']?.toString()??'Client'),
   const SizedBox(height:5),Text('Total : '+(q['total'] as num).toStringAsFixed(0)+' FCFA • Date : '+q['issue_date'].toString()),
   if(share!=null)...[
    const SizedBox(height:8),
    Row(children:[
     Chip(avatar:Icon(share['revokedAt']!=null?Icons.link_off_rounded:shareStatus=='accepted'?Icons.check_circle_rounded:shareStatus=='rejected'?Icons.cancel_rounded:shareStatus=='changes_requested'?Icons.edit_note_rounded:Icons.visibility_outlined,size:16),label:Text(share['revokedAt']!=null?'Lien révoqué':shareStatus=='accepted'?'Client : accepté':shareStatus=='rejected'?'Client : refusé':shareStatus=='changes_requested'?'Modification demandée':'Lien partagé')),
     const SizedBox(width:6),
     Text('${share['viewCount']??0} vue(s)',style:Theme.of(context).textTheme.labelSmall),
    ]),
    if(share['respondentName']!=null)Text('Réponse de ${share['respondentName']}${share['message']!=null?' : ${share['message']}':''}',style:Theme.of(context).textTheme.bodySmall),
   ],
   Wrap(spacing:8,children:[
    TextButton.icon(onPressed:_busy?null:()=>_printQuotation(q),icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('PDF')),
    if(_canManage&&status=='draft')TextButton.icon(onPressed:_busy?null:()=>_newQuotation(existing:q),icon:const Icon(Icons.edit_outlined),label:const Text('Modifier le brouillon')),
    if(_canManage&&(status=='draft'||status=='revised'))TextButton.icon(onPressed:_busy?null:()=>_viewQuotationHistory(q),icon:const Icon(Icons.history_rounded),label:const Text('Historique')),
    if(_canManage&&status=='draft')TextButton.icon(onPressed:_busy?null:()=>_quoteAction('send_quotation',q,'Le devis a été marqué comme envoyé.'),icon:const Icon(Icons.send_outlined),label:const Text('Marquer envoyé')),
    if(_canManage&&(status=='sent'||status=='accepted'||status=='rejected'||status=='expired')&&q['project_id']==null)TextButton.icon(onPressed:_busy?null:()=>_createQuotationRevision(q),icon:const Icon(Icons.history_rounded),label:const Text('Créer une révision')),
    if(_canManage&&(status=='sent'||status=='accepted'))TextButton.icon(onPressed:_busy?null:()=>_shareQuotation(q),icon:const Icon(Icons.link_rounded),label:const Text('Partager au client')),
    if(_canManage&&share!=null&&share['revokedAt']==null&&shareStatus=='pending')TextButton.icon(onPressed:_busy?null:()=>_revokeShare(share['id'] as String),icon:const Icon(Icons.link_off_rounded),label:const Text('Révoquer le lien')),
    if(_canManage&&status=='sent')TextButton.icon(onPressed:_busy?null:()=>_quoteAction('accept_quotation',q,'Le devis a été accepté.'),icon:const Icon(Icons.check_circle_outline),label:const Text('Accepter')),
    if(_canManage&&(status=='accepted'||status=='converted')&&q['project_id']==null)TextButton.icon(onPressed:_busy?null:()=>_convertToProject(q),icon:const Icon(Icons.construction_rounded),label:const Text('Créer le chantier')),
    if(_canManage&&status=='accepted')TextButton.icon(onPressed:_busy?null:()=>_createInvoice(q),icon:const Icon(Icons.receipt_long_outlined),label:const Text('Créer la facture')),
    if(q['project_id']!=null)const Chip(avatar:Icon(Icons.folder_open_rounded,size:16),label:Text('Projet associé')),
   ])
  ])));
 }
 Widget _invoiceCard(Map<String,dynamic> i){
  final status=i['status'].toString();final client=i['clients'] as Map?;final outstanding=(i['total'] as num)-(i['amount_paid'] as num);
  final label=switch(status){'draft'=>'Brouillon','issued'=>'Émise','partially_paid'=>'Partiellement payée','paid'=>'Payée','overdue'=>'En retard','cancelled'=>'Annulée',_=>status};
  return Card(margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:Text(i['number'].toString(),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),Text(label,style:const TextStyle(fontWeight:FontWeight.w700))]),
   const SizedBox(height:5),Text(client?['display_name']?.toString()??'Client'),
   const SizedBox(height:5),Text('Total : '+(i['total'] as num).toStringAsFixed(0)+' FCFA • Payé : '+(i['amount_paid'] as num).toStringAsFixed(0)+' FCFA'),
   if(status=='issued'||status=='partially_paid'||status=='overdue')Text('Reste à payer : '+outstanding.toStringAsFixed(0)+' FCFA',style:const TextStyle(fontWeight:FontWeight.w700)),
   Wrap(spacing:8,children:[
    TextButton.icon(onPressed:_busy?null:()=>_printInvoice(i),icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('PDF')),
    if(_canManage&&status=='draft')TextButton.icon(onPressed:_busy?null:()=>_issueInvoice(i),icon:const Icon(Icons.publish_outlined),label:const Text('Émettre et comptabiliser')),
    if(_canManage&&(status=='issued'||status=='partially_paid'||status=='overdue')&&outstanding>0)TextButton.icon(onPressed:_busy?null:()=>_recordPayment(i,outstanding),icon:const Icon(Icons.payments_outlined),label:const Text('Enregistrer paiement')),
   ])
  ])));
 }
 Future<void> _newQuotation({Map<String,dynamic>? existing,List<Map<String,dynamic>>? seedLines}) async{
  final org=_organization;
  if(org==null){if(seedLines!=null&&mounted)RenovaFeedback.show(context,message:'Créez ou rejoignez une organisation pour transformer ce calcul en devis.',kind:FeedbackKind.error);return;}
  if(_clients.isEmpty){if(mounted)RenovaFeedback.show(context,message:'Ajoutez d’abord un client avant de préparer ce devis.',kind:FeedbackKind.error);return;}
  if(!_canManage){if(mounted)RenovaFeedback.show(context,message:'Votre rôle ne permet pas de créer ou modifier des devis.',kind:FeedbackKind.error);return;}
  List<Map<String,dynamic>> initialLines=seedLines??[];
  if(existing!=null){
   try{
    final rows=await widget.client.from('quotation_lines')
      .select('description,unit,quantity,unit_price,discount_percent')
      .eq('quotation_id',existing['id']).order('position');
    initialLines=rows.map((row)=>Map<String,dynamic>.from(row)).toList();
   }catch(_){
    if(mounted)RenovaFeedback.show(context,message:'Les lignes du devis ne peuvent pas être chargées pour modification.',kind:FeedbackKind.error);
    return;
   }
  }
  final draft=await showDialog<_QuotationDraft>(
   context:context,
   builder:(_)=>_QuotationDialog(clients:_clients,materials:_materials,initialQuote:existing,initialLines:initialLines),
  );
  if(draft==null)return;
  setState(()=>_busy=true);
  try{
   if(existing==null){
    final number='DEV-'+DateTime.now().microsecondsSinceEpoch.toString();
    final quotationId=_uuidV4();
    await widget.client.rpc('create_quotation_with_details',params:{
     'p_organization_id':org.id,'p_client_id':draft.clientId,'p_number':number,'p_lines':draft.lines,
     'p_tax_total':draft.taxTotal,'p_notes':draft.notes,'p_quotation_id':quotationId,
     'p_project_title':draft.projectTitle,'p_project_type':draft.projectType,'p_project_location':draft.projectLocation,
     'p_scope_description':draft.scopeDescription,'p_estimated_duration_days':draft.estimatedDurationDays,
     'p_payment_terms':draft.paymentTerms,'p_exclusions':draft.exclusions,'p_assumptions':draft.assumptions,'p_warranty_terms':draft.warrantyTerms,
    });
    if(mounted)RenovaFeedback.show(context,message:'Le devis détaillé a été créé et enregistré en brouillon.',kind:FeedbackKind.success);
   }else{
    await widget.client.rpc('save_quotation_draft',params:{
     'p_quotation_id':existing['id'],'p_lines':draft.lines,'p_tax_total':draft.taxTotal,'p_notes':draft.notes,
     'p_project_title':draft.projectTitle,'p_project_type':draft.projectType,'p_project_location':draft.projectLocation,
     'p_scope_description':draft.scopeDescription,'p_estimated_duration_days':draft.estimatedDurationDays,
     'p_payment_terms':draft.paymentTerms,'p_exclusions':draft.exclusions,'p_assumptions':draft.assumptions,'p_warranty_terms':draft.warrantyTerms,
    });
    if(mounted)RenovaFeedback.show(context,message:'Le brouillon a été mis à jour. Une version précédente reste conservée dans l’historique.',kind:FeedbackKind.success);
   }
   await _loadData();
  }catch(_){
   if(mounted)RenovaFeedback.show(context,message:'Le devis n’a pas pu être enregistré. Vérifiez les lignes, les quantités, les montants et le statut brouillon.',kind:FeedbackKind.error);
  }finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _viewQuotationHistory(Map<String,dynamic> quote) async{
  try{
   final rows=await widget.client.from('quotation_revisions')
    .select('version_number,created_at,snapshot')
    .eq('quotation_id',quote['id']).order('version_number',ascending:false);
   if(!mounted)return;
   if(rows.isEmpty){
    RenovaFeedback.show(context,message:'Aucune version antérieure n’a encore été enregistrée pour ce devis.',kind:FeedbackKind.information);
    return;
   }
   await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
    title:Text('Historique · '+quote['number'].toString()),
    content:ConstrainedBox(
     constraints:const BoxConstraints(maxWidth:520,maxHeight:440),
     child:ListView.separated(
      shrinkWrap:true,
      itemCount:rows.length,
      separatorBuilder:(_,__)=>const Divider(height:1),
      itemBuilder:(context,index){
       final row=Map<String,dynamic>.from(rows[index]);
       final snapshot=Map<String,dynamic>.from(row['snapshot'] as Map);
       final previous=Map<String,dynamic>.from(snapshot['quotation'] as Map);
       final lines=(snapshot['lines'] as List? ?? const []).length;
       final date=DateTime.tryParse(row['created_at'].toString())?.toLocal();
       final dateLabel=date==null?'Date inconnue':'${date.day.toString().padLeft(2,'0')}/${date.month.toString().padLeft(2,'0')}/${date.year} à ${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}';
       return ListTile(
        leading:CircleAvatar(child:Text(row['version_number'].toString())),
        title:Text('Version ${row['version_number']}'),
        subtitle:Text('$dateLabel · $lines poste(s)'),
        trailing:Text('${(previous['total'] as num? ?? 0).toStringAsFixed(0)} FCFA',style:const TextStyle(fontWeight:FontWeight.w800)),
       );
      },
     ),
    ),
    actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Fermer'))],
   ));
  }catch(_){
   if(mounted)RenovaFeedback.show(context,message:'L’historique des versions n’a pas pu être chargé. Vérifiez vos droits financiers.',kind:FeedbackKind.error);
  }
 }
 Future<void> _createQuotationRevision(Map<String,dynamic> quote) async{
  setState(()=>_busy=true);
  try{
   final newId=_uuidV4();
   final result=await widget.client.rpc('create_quotation_revision',params:{
    'p_source_quotation_id':quote['id'],'p_new_quotation_id':newId,
   });
   final number=result is Map?result['number']?.toString()??'nouvelle révision':'nouvelle révision';
   if(mounted)RenovaFeedback.show(context,message:'La révision '+number+' a été créée en brouillon. Modifiez-la avant de la renvoyer au client.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){
   if(mounted)RenovaFeedback.show(context,message:'La révision n’a pas pu être créée. Vérifiez que le devis n’est pas déjà transformé en projet.',kind:FeedbackKind.error);
  }finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _revokeShare(String shareId) async{
  final org=_organization;if(org==null)return;
  final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
   title:const Text('Révoquer le lien ?'),
   content:const Text('Le client ne pourra plus ouvrir ce lien. Cette action ne modifie pas le devis.'),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Révoquer'))],
  ));
  if(confirmed!=true)return;
  setState(()=>_busy=true);
  try{
   await widget.client.functions.invoke('quotation-share',body:{'action':'revoke','organizationId':org.id,'shareId':shareId});
   if(mounted)RenovaFeedback.show(context,message:'Le lien de consultation a été révoqué.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le lien n’a pas pu être révoqué. Réessayez.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _shareQuotation(Map<String,dynamic> quote) async{
  setState(()=>_busy=true);
  try{
   final response=await widget.client.functions.invoke('quotation-share',body:{'quotationId':quote['id']});
   final data=response.data;
   if(data is! Map||data['shareUrl'] is! String)throw const FormatException('Lien manquant');
   final url=data['shareUrl'] as String;
   await _loadData();
   if(!mounted)return;
   await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
    title:const Text('Lien de consultation sécurisé'),
    content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Text('Le client peut consulter ce devis et répondre sans créer de compte. Le lien expire après 30 jours.'),
     const SizedBox(height:14),
     SelectableText(url,style:const TextStyle(fontSize:13)),
    ]),
    actions:[
     TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Fermer')),
     FilledButton.icon(onPressed:(){Clipboard.setData(ClipboardData(text:url));Navigator.pop(dialogContext);if(mounted)RenovaFeedback.show(context,message:'Lien copié. Vous pouvez le transmettre au client par WhatsApp.',kind:FeedbackKind.success);},icon:const Icon(Icons.copy_rounded),label:const Text('Copier le lien')),
    ],
   ));
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le lien sécurisé n’a pas pu être créé. Vérifiez que le devis est envoyé et réessayez.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _convertToProject(Map<String,dynamic> quote) async{
  final projectTitle=(quote['project_title']??'').toString().trim();
  final quotationNumber=quote['number'].toString();
  final project=TextEditingController(text:projectTitle.isEmpty?'Projet '+quotationNumber:projectTitle);
  final site=TextEditingController(text:'Chantier '+(projectTitle.isEmpty?quotationNumber:projectTitle));
  final address=TextEditingController(text:(quote['project_location']??'').toString());final city=TextEditingController();
  final form=GlobalKey<FormState>();
  final values=await showDialog<List<String>>(context:context,builder:(ctx)=>AlertDialog(
   title:const Text('Transformer le devis en projet'),
   content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    const Text('Le budget du projet sera repris du devis accepté. Vous pourrez ensuite organiser le chantier, les équipes et les étapes.'),
    const SizedBox(height:12),
    TextFormField(controller:project,decoration:const InputDecoration(labelText:'Nom du projet'),validator:(v)=>v==null||v.trim().length<2?'Indiquez un nom valide.':null),
    const SizedBox(height:10),
    TextFormField(controller:site,decoration:const InputDecoration(labelText:'Nom du chantier'),validator:(v)=>v==null||v.trim().length<2?'Indiquez un nom valide.':null),
    const SizedBox(height:10),
    TextField(controller:address,decoration:const InputDecoration(labelText:'Adresse du chantier (facultatif)')),
    const SizedBox(height:10),
    TextField(controller:city,decoration:const InputDecoration(labelText:'Ville (facultatif)')),
   ]))),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:(){if(form.currentState!.validate())Navigator.pop(ctx,[project.text.trim(),site.text.trim(),address.text.trim(),city.text.trim()]);},child:const Text('Créer le projet'))],
  ));
  project.dispose();site.dispose();address.dispose();city.dispose();
  if(values==null)return;
  setState(()=>_busy=true);
  try{
   final result=await widget.client.rpc('convert_accepted_quotation_to_project',params:{
    'p_quotation_id':quote['id'],'p_project_name':values[0],'p_site_name':values[1],
    'p_site_address':values[2].isEmpty?null:values[2],'p_site_city':values[3].isEmpty?null:values[3],
   });
   final alreadyCreated = result is Map && result['already_created'] == true;
   if(mounted)RenovaFeedback.show(context,message:alreadyCreated?'Ce devis est déjà associé à un projet.':'Le projet et son chantier ont été créés avec le budget du devis.',kind:FeedbackKind.success);
   if (!alreadyCreated && mounted) await _offerOwnerInvitation(quote, result);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le projet n’a pas pu être créé. Vérifiez les autorisations et le statut accepté du devis.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _offerOwnerInvitation(Map<String,dynamic> quote, dynamic conversion) async {
  final siteId = conversion is Map ? conversion['site_id']?.toString() : null;
  if (siteId == null || siteId.isEmpty) return;
  try {
   final clientRow = await widget.client.from('clients')
    .select('display_name,email')
    .eq('id', quote['client_id'])
    .single();
   final email = (clientRow['email'] ?? '').toString().trim();
   if (email.isEmpty || !mounted) return;
   final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
     title: const Text('Inviter le propriétaire au portail ?'),
     content: Text('Une adresse e-mail est enregistrée pour ${clientRow['display_name']}. Créez une invitation afin que le propriétaire puisse consulter les rapports, les documents autorisés et publier ses observations depuis son compte RENOVA. Les informations financières restent masquées par défaut.'),
     actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Plus tard')),
      FilledButton.icon(onPressed: () => Navigator.pop(dialogContext, true), icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Créer l’invitation')),
     ],
    ),
   );
   if (confirmed != true || !mounted) return;
   final response = await widget.client.functions.invoke(
    'create-site-invitation',
    body: {
     'siteId': siteId,
     'email': email,
     'role': 'owner',
     'canViewFinances': false,
     'canViewDocuments': true,
     'canPostObservations': true,
    },
   );
   final data = response.data;
   if (data is! Map || data['invitationUrl'] is! String) {
    throw const FormatException('Lien d’invitation manquant.');
   }
   final link = data['invitationUrl'] as String;
   if (!mounted) return;
   await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
     title: const Text('Invitation du propriétaire prête'),
     content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
       Text('Invitation créée pour $email. Le lien expire après 7 jours et doit être accepté avec cette adresse e-mail.'),
       const SizedBox(height: 12),
       SelectableText(link, style: const TextStyle(fontSize: 12)),
      ],
     ),
     actions: [
      TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fermer')),
      FilledButton.icon(
       onPressed: () {
        Clipboard.setData(ClipboardData(text: link));
        Navigator.pop(dialogContext);
        if (mounted) RenovaFeedback.show(context, message: 'Lien du portail copié. Envoyez-le au propriétaire.', kind: FeedbackKind.success);
       },
       icon: const Icon(Icons.copy_rounded),
       label: const Text('Copier le lien'),
      ),
     ],
    ),
   );
  } catch (_) {
   if (mounted) RenovaFeedback.show(context, message: 'Le chantier est créé, mais l’invitation du propriétaire n’a pas abouti. Vous pourrez la créer depuis le portail du chantier.', kind: FeedbackKind.warning);
  }
 }
 Future<void> _quoteAction(String rpc,Map<String,dynamic> quote,String message) async{
  setState(()=>_busy=true);
  try{await widget.client.rpc(rpc,params:{'p_quotation_id':quote['id']});if(mounted)RenovaFeedback.show(context,message:message,kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Le statut du devis n’a pas pu être modifié. Vérifiez son état et vos autorisations.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _createInvoice(Map<String,dynamic> quote) async{
  final due=await showDatePicker(context:context,initialDate:DateTime.now().add(const Duration(days:30)),firstDate:DateTime.now(),lastDate:DateTime(2100));
  if(due==null)return;setState(()=>_busy=true);
  try{
   await widget.client.rpc('create_invoice_from_quotation',params:{
    'p_quotation_id':quote['id'],'p_invoice_number':'FAC-'+DateTime.now().microsecondsSinceEpoch.toString(),
    'p_due_date':due.toIso8601String().substring(0,10),'p_invoice_id':_uuidV4(),
   });
   if(mounted)RenovaFeedback.show(context,message:'La facture brouillon a été créée à partir du devis accepté.',kind:FeedbackKind.success);
   setState(()=>_tab=1);await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'La facture n’a pas pu être créée. Vérifiez que le devis est accepté.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _issueInvoice(Map<String,dynamic> invoice) async{
  final confirmed=await showDialog<bool>(context:context,builder:(context)=>AlertDialog(title:const Text('Émettre cette facture ?'),content:const Text('L’émission enregistre aussi l’écriture comptable correspondante. Cette action ne doit être faite qu’après vérification des montants.'),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Vérifier encore')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Émettre la facture'))]));
  if(confirmed!=true)return;setState(()=>_busy=true);
  try{await widget.client.rpc('issue_invoice',params:{'p_invoice_id':invoice['id']});if(mounted)RenovaFeedback.show(context,message:'La facture est émise et son écriture a été comptabilisée.',kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'La facture n’a pas été émise. Vérifiez ses lignes, les comptes comptables et les autorisations.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _recordPayment(Map<String,dynamic> invoice,num outstanding) async{
  final draft=await showDialog<_PaymentDraft>(context:context,builder:(_)=>_PaymentDialog(outstanding:outstanding));
  if(draft==null)return;setState(()=>_busy=true);
  try{await widget.client.rpc('record_invoice_payment',params:{
   'p_invoice_id':invoice['id'],'p_payment_id':_uuidV4(),'p_amount':draft.amount,'p_payment_method':draft.method,
   'p_reference':draft.reference,'p_notes':draft.notes,'p_paid_at':DateTime.now().toUtc().toIso8601String(),
  });if(mounted)RenovaFeedback.show(context,message:'Le paiement est enregistré et l’écriture comptable a été créée.',kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Le paiement n’a pas été enregistré. Vérifiez le solde restant et le moyen de paiement.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _printQuotation(Map<String,dynamic> quote) async{
  try{
   final org=_organization;if(org==null)return;
   final result=await Future.wait<dynamic>([
    widget.client.from('organizations').select('name').eq('id',org.id).single(),
    widget.client.from('clients').select('display_name,email,phone,address').eq('id',quote['client_id']).single(),
    widget.client.from('quotation_lines').select('description,unit,quantity,unit_price,discount_percent,line_total').eq('quotation_id',quote['id']).order('position'),
   ]);
   await SalesPdfService.quotation(organization:Map<String,dynamic>.from(result[0] as Map),client:Map<String,dynamic>.from(result[1] as Map),document:quote,lines:(result[2] as List).map((x)=>Map<String,dynamic>.from(x)).toList());
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le PDF du devis n’a pas pu être préparé. Vérifiez les informations du client et les lignes.',kind:FeedbackKind.error);}
 }
 Future<void> _printInvoice(Map<String,dynamic> invoice) async{
  try{
   final org=_organization;if(org==null)return;
   final result=await Future.wait<dynamic>([
    widget.client.from('organizations').select('name').eq('id',org.id).single(),
    widget.client.from('clients').select('display_name,email,phone,address').eq('id',invoice['client_id']).single(),
    widget.client.from('invoice_lines').select('description,unit,quantity,unit_price,line_total').eq('invoice_id',invoice['id']).order('position'),
   ]);
   await SalesPdfService.invoice(organization:Map<String,dynamic>.from(result[0]),client:Map<String,dynamic>.from(result[1]),document:invoice,lines:(result[2] as List).map((x)=>Map<String,dynamic>.from(x)).toList());
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le PDF de la facture n’a pas pu être préparé. Vérifiez les informations du client et les lignes.',kind:FeedbackKind.error);}
 }
 Future<void> _refresh() async{try{await _loadData();}catch(_){if(mounted)RenovaFeedback.show(context,message:'Les données commerciales n’ont pas pu être actualisées.',kind:FeedbackKind.error);}}
 String _uuidV4(){final r=Random.secure();final b=List<int>.generate(16,(_)=>r.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return h.substring(0,8)+'-'+h.substring(8,12)+'-'+h.substring(12,16)+'-'+h.substring(16,20)+'-'+h.substring(20);}
}

class _QuotationDraft {
  const _QuotationDraft({
    required this.clientId, required this.lines, required this.taxTotal, required this.notes,
    required this.projectTitle, required this.projectType, required this.projectLocation,
    required this.scopeDescription, required this.estimatedDurationDays, required this.paymentTerms,
    required this.exclusions, required this.assumptions, required this.warrantyTerms,
  });
  final String clientId, notes, projectTitle, projectType, projectLocation;
  final String scopeDescription, paymentTerms, exclusions, assumptions, warrantyTerms;
  final List<Map<String,dynamic>> lines;
  final num taxTotal;
  final int? estimatedDurationDays;
}

class _QuotationLineInput {
  _QuotationLineInput() : description=TextEditingController(), unit=TextEditingController(text:'unité'),
    quantity=TextEditingController(text:'1'), price=TextEditingController(text:'0'), discount=TextEditingController(text:'0');
  _QuotationLineInput.fromMap(Map<String,dynamic> line)
    : description=TextEditingController(text:(line['description']??'').toString()),
      unit=TextEditingController(text:(line['unit']??'unité').toString()),
      quantity=TextEditingController(text:(line['quantity']??1).toString()),
      price=TextEditingController(text:(line['unit_price']??0).toString()),
      discount=TextEditingController(text:(line['discount_percent']??0).toString());
  final TextEditingController description,unit,quantity,price,discount;
  void dispose(){description.dispose();unit.dispose();quantity.dispose();price.dispose();discount.dispose();}
}

class _QuotationDialog extends StatefulWidget {
  const _QuotationDialog({required this.clients,this.materials=const [],this.initialQuote,this.initialLines=const []});
  final List<Map<String,dynamic>> clients;
  final List<Map<String,dynamic>> materials;
  final Map<String,dynamic>? initialQuote;
  final List<Map<String,dynamic>> initialLines;
  @override State<_QuotationDialog> createState()=>_QuotationDialogState();
}

class _QuotationDialogState extends State<_QuotationDialog> {
  final _form=GlobalKey<FormState>();
  final _tax=TextEditingController(text:'0'),_notes=TextEditingController();
  final _projectTitle=TextEditingController(),_projectLocation=TextEditingController(),_scope=TextEditingController();
  final _duration=TextEditingController();
  final _paymentTerms=TextEditingController(text:'30 % à la commande, 40 % en cours de travaux, 30 % à la réception.');
  final _exclusions=TextEditingController(),_assumptions=TextEditingController(),_warranty=TextEditingController();
  late String _client;
  String _projectType='building';
  late List<_QuotationLineInput> _lines;

  @override void initState(){
    super.initState();
    final quote=widget.initialQuote;
    _client=(quote?['client_id'] as String?)??widget.clients.first['id'] as String;
    _projectType=(quote?['project_type'] as String?)??'building';
    if(quote!=null){
      _tax.text=(quote['tax_total']??0).toString();
      _notes.text=(quote['notes']??'').toString();
      _projectTitle.text=(quote['project_title']??'').toString();
      _projectLocation.text=(quote['project_location']??'').toString();
      _scope.text=(quote['scope_description']??'').toString();
      _duration.text=(quote['estimated_duration_days']??'').toString();
      _paymentTerms.text=(quote['payment_terms']??'').toString();
      _exclusions.text=(quote['exclusions']??'').toString();
      _assumptions.text=(quote['assumptions']??'').toString();
      _warranty.text=(quote['warranty_terms']??'').toString();
    }
    _lines=widget.initialLines.isEmpty
      ? <_QuotationLineInput>[_QuotationLineInput()]
      : widget.initialLines.map(_QuotationLineInput.fromMap).toList();
  }

  void _add(){setState(()=>_lines.add(_QuotationLineInput()));}
  void _remove(int i){if(_lines.length==1)return;setState(()=>_lines.removeAt(i).dispose());}

  @override void dispose(){
    for(final controller in [_tax,_notes,_projectTitle,_projectLocation,_scope,_duration,_paymentTerms,_exclusions,_assumptions,_warranty]){controller.dispose();}
    for(final line in _lines){line.dispose();}
    super.dispose();
  }

  @override Widget build(BuildContext context)=>AlertDialog(
    title:Text(widget.initialQuote==null?'Préparer un devis BTP':'Modifier le brouillon '+widget.initialQuote!['number'].toString()),
    content:ConstrainedBox(
      constraints:const BoxConstraints(maxWidth:680,maxHeight:720),
      child:SingleChildScrollView(
        child:Form(
          key:_form,
          child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('1. Client et projet',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w900)),
            const SizedBox(height:10),
            DropdownButtonFormField<String>(
              initialValue:_client,
              decoration:const InputDecoration(labelText:'Client',prefixIcon:Icon(Icons.person_outline_rounded)),
              items:widget.clients.map((client)=>DropdownMenuItem(value:client['id'] as String,child:Text(client['display_name'].toString()))).toList(),
              onChanged:(value)=>setState(()=>_client=value??_client),
            ),
            const SizedBox(height:10),
            TextFormField(controller:_projectTitle,decoration:const InputDecoration(labelText:'Intitulé du projet',hintText:'Ex. Construction d’une villa R+1',prefixIcon:Icon(Icons.apartment_rounded)),validator:(value)=>value==null||value.trim().length<3?'Indiquez le projet concerné.':null),
            const SizedBox(height:10),
            DropdownButtonFormField<String>(
              initialValue:_projectType,
              decoration:const InputDecoration(labelText:'Nature des travaux',prefixIcon:Icon(Icons.category_outlined)),
              items:const [
                DropdownMenuItem(value:'building',child:Text('Construction neuve')),
                DropdownMenuItem(value:'renovation',child:Text('Rénovation / réhabilitation')),
                DropdownMenuItem(value:'architecture',child:Text('Études architecturales')),
                DropdownMenuItem(value:'engineering',child:Text('Études techniques / ingénierie')),
                DropdownMenuItem(value:'finishing',child:Text('Finitions et aménagement')),
                DropdownMenuItem(value:'roadworks',child:Text('Voirie et terrassement')),
                DropdownMenuItem(value:'other',child:Text('Autres travaux')),
              ],
              onChanged:(value)=>setState(()=>_projectType=value??'building'),
            ),
            const SizedBox(height:10),
            TextFormField(controller:_projectLocation,decoration:const InputDecoration(labelText:'Localisation du projet',hintText:'Quartier, ville, adresse')),
            const SizedBox(height:10),
            TextFormField(controller:_duration,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Durée estimée (jours)',prefixIcon:Icon(Icons.calendar_month_outlined)),validator:(value){if(value==null||value.trim().isEmpty)return null;final days=int.tryParse(value.trim());return days==null||days<1||days>3650?'Durée entre 1 et 3650 jours.':null;}),
            const SizedBox(height:18),
            Text('2. Périmètre et détail des travaux',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w900)),
            const SizedBox(height:10),
            TextFormField(controller:_scope,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'Description générale des travaux',hintText:'Décrivez le résultat attendu, les lots concernés et les principales prestations…')),
            const SizedBox(height:14),
            ..._lines.asMap().entries.map((entry){
              final line=entry.value;
              return Padding(
                padding:const EdgeInsets.only(bottom:10),
                child:Card(
                  child:Padding(
                    padding:const EdgeInsets.all(12),
                    child:Column(children:[
                      Row(children:[Expanded(child:Text('Poste ${entry.key+1}',style:const TextStyle(fontWeight:FontWeight.w900))),IconButton(onPressed:()=>_remove(entry.key),icon:const Icon(Icons.delete_outline_rounded),tooltip:'Supprimer ce poste')]),
                      TextFormField(controller:line.description,decoration:const InputDecoration(labelText:'Désignation du poste'),validator:(value)=>value==null||value.trim().length<2?'Désignation obligatoire.':null),
                      if(widget.materials.isNotEmpty)...[
                        const SizedBox(height:8),
                        DropdownButtonFormField<String>(
                          initialValue:null,
                          decoration:const InputDecoration(labelText:'Charger un matériau du catalogue',prefixIcon:Icon(Icons.inventory_2_outlined)),
                          items:widget.materials.map((material)=>DropdownMenuItem(
                            value:material['id'] as String,
                            child:Text('${material['name']} · ${(material['default_unit_price'] as num? ?? 0).toStringAsFixed(0)} FCFA/${material['unit']}'),
                          )).toList(),
                          onChanged:(id){
                            if(id==null)return;
                            final material=widget.materials.firstWhere((item)=>item['id']==id);
                            line.description.text=material['name'].toString();
                            line.unit.text=(material['unit']??'unité').toString();
                            line.price.text=((material['default_unit_price'] as num?)??0).toString();
                            FocusScope.of(context).unfocus();
                          },
                        ),
                      ],
                      const SizedBox(height:8),
                      Row(children:[
                        Expanded(child:TextFormField(controller:line.unit,decoration:const InputDecoration(labelText:'Unité'))),
                        const SizedBox(width:8),
                        Expanded(child:TextFormField(controller:line.quantity,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Quantité'),validator:_positive)),
                      ]),
                      const SizedBox(height:8),
                      Row(children:[
                        Expanded(child:TextFormField(controller:line.price,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Prix unitaire (FCFA)'),validator:_nonNegative)),
                        const SizedBox(width:8),
                        Expanded(child:TextFormField(controller:line.discount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Remise %'),validator:_discount)),
                      ]),
                    ]),
                  ),
                ),
              );
            }),
            Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:_add,icon:const Icon(Icons.add_circle_outline_rounded),label:const Text('Ajouter un poste au devis'))),
            const SizedBox(height:10),
            TextFormField(controller:_tax,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Taxes totales (FCFA)',prefixIcon:Icon(Icons.receipt_long_outlined)),validator:_nonNegative),
            const SizedBox(height:18),
            Text('3. Conditions contractuelles',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w900)),
            const SizedBox(height:10),
            TextFormField(controller:_paymentTerms,minLines:2,maxLines:3,decoration:const InputDecoration(labelText:'Modalités de paiement')),
            const SizedBox(height:10),
            TextFormField(controller:_exclusions,minLines:2,maxLines:3,decoration:const InputDecoration(labelText:'Prestations non incluses / exclusions')),
            const SizedBox(height:10),
            TextFormField(controller:_assumptions,minLines:2,maxLines:3,decoration:const InputDecoration(labelText:'Hypothèses et réserves techniques')),
            const SizedBox(height:10),
            TextFormField(controller:_warranty,minLines:2,maxLines:3,decoration:const InputDecoration(labelText:'Garantie / conditions de réception')),
            const SizedBox(height:10),
            TextFormField(controller:_notes,minLines:2,maxLines:3,decoration:const InputDecoration(labelText:'Notes complémentaires (facultatif)')),
          ]),
        ),
      ),
    ),
    actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),
      FilledButton.icon(
        onPressed:(){
          if(!_form.currentState!.validate())return;
          final lines=_lines.map((line)=><String,dynamic>{
            'description':line.description.text.trim(),
            'unit':line.unit.text.trim().isEmpty?'unité':line.unit.text.trim(),
            'quantity':num.parse(line.quantity.text.replaceAll(',','.')),
            'unit_price':num.parse(line.price.text.replaceAll(',','.')),
            'discount_percent':num.parse(line.discount.text.replaceAll(',','.')),
          }).toList();
          Navigator.pop(context,_QuotationDraft(
            clientId:_client,lines:lines,taxTotal:num.parse(_tax.text.replaceAll(',','.')),notes:_notes.text.trim(),
            projectTitle:_projectTitle.text.trim(),projectType:_projectType,projectLocation:_projectLocation.text.trim(),
            scopeDescription:_scope.text.trim(),estimatedDurationDays:_duration.text.trim().isEmpty?null:int.parse(_duration.text.trim()),
            paymentTerms:_paymentTerms.text.trim(),exclusions:_exclusions.text.trim(),assumptions:_assumptions.text.trim(),warrantyTerms:_warranty.text.trim(),
          ));
        },
        icon:const Icon(Icons.save_outlined),
        label:Text(widget.initialQuote==null?'Enregistrer le devis':'Enregistrer les modifications'),
      ),
    ],
  );

  String? _positive(String? value){final n=num.tryParse((value??'').replaceAll(',','.'));return n==null||!n.isFinite||n<=0?'Valeur positive requise.':null;}
  String? _nonNegative(String? value){final n=num.tryParse((value??'').replaceAll(',','.'));return n==null||!n.isFinite||n<0?'Montant invalide.':null;}
  String? _discount(String? value){final n=num.tryParse((value??'').replaceAll(',','.'));return n==null||!n.isFinite||n<0||n>100?'Remise entre 0 et 100 %.':null;}
}
class _PaymentDraft{const _PaymentDraft({required this.amount,required this.method,required this.reference,required this.notes});final num amount;final String method,reference,notes;}
class _PaymentDialog extends StatefulWidget{const _PaymentDialog({required this.outstanding});final num outstanding;@override State<_PaymentDialog> createState()=>_PaymentDialogState();}
class _PaymentDialogState extends State<_PaymentDialog>{
 final _form=GlobalKey<FormState>();final _amount=TextEditingController();final _reference=TextEditingController();final _notes=TextEditingController();String _method='cash';
 @override void dispose(){_amount.dispose();_reference.dispose();_notes.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Enregistrer un règlement'),content:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
  Text('Solde restant : '+widget.outstanding.toStringAsFixed(0)+' FCFA'),
  TextFormField(controller:_amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Montant reçu (FCFA)'),validator:(v){final n=num.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<=0||n>widget.outstanding?'Montant supérieur au solde ou invalide.':null;}),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_method,decoration:const InputDecoration(labelText:'Moyen de paiement'),items:const [DropdownMenuItem(value:'cash',child:Text('Espèces')),DropdownMenuItem(value:'bank_transfer',child:Text('Virement bancaire')),DropdownMenuItem(value:'mobile_money',child:Text('Mobile Money')),DropdownMenuItem(value:'cheque',child:Text('Chèque')),DropdownMenuItem(value:'card',child:Text('Carte')),DropdownMenuItem(value:'other',child:Text('Autre'))],onChanged:(v)=>setState(()=>_method=v!)),
  TextFormField(controller:_reference,decoration:const InputDecoration(labelText:'Référence (facultatif)')),
  TextFormField(controller:_notes,decoration:const InputDecoration(labelText:'Notes (facultatif)')),
 ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){if(!_form.currentState!.validate())return;Navigator.pop(context,_PaymentDraft(amount:num.parse(_amount.text.replaceAll(',','.')),method:_method,reference:_reference.text.trim(),notes:_notes.text.trim()));},child:const Text('Enregistrer'))]);
}
class _Message extends StatelessWidget{const _Message({required this.message,this.onRetry});final String message;final VoidCallback? onRetry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),if(onRetry!=null)TextButton.icon(onPressed:onRetry,icon:const Icon(Icons.refresh),label:const Text('Réessayer'))]));}
