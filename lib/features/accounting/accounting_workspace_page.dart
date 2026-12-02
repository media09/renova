import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';
import 'financial_reports_page.dart';

class AccountingWorkspacePage extends StatefulWidget {
 const AccountingWorkspacePage({super.key,required this.client});
 final SupabaseClient client;
 @override State<AccountingWorkspacePage> createState()=>_AccountingWorkspacePageState();
}
class _AccountingWorkspacePageState extends State<AccountingWorkspacePage>{
 late final WorkspaceRepository _workspace=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[];
 OrganizationSummary? _organization;
 List<Map<String,dynamic>> _accounts=[];
 List<Map<String,dynamic>> _entries=[];
 bool _loading=true,_canManage=false,_posting=false;
 String? _error;
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize() async{
  setState(()=>_loading=true);
  try{
   final orgs=await _workspace.organizations();
   if(!mounted)return;
   _organizations=orgs;
   _organization ??=orgs.isEmpty?null:orgs.first;
   await _loadOrganization();
  }catch(_){if(mounted)setState(()=>_error='Le plan comptable n’a pas pu être chargé. Vérifiez votre connexion puis réessayez.');}
  if(mounted)setState(()=>_loading=false);
 }
 Future<void> _loadOrganization() async{
  final org=_organization;if(org==null){setState(()=>_accounts=[]);return;}
  final results=await Future.wait<dynamic>([
   widget.client.from('ledger_accounts').select('id,code,name,account_class,currency_code,is_active').eq('organization_id',org.id).order('code'),
   widget.client.from('journal_entries').select('id,entry_number,entry_date,description,status').eq('organization_id',org.id).order('entry_date',ascending:false).limit(50),
   widget.client.rpc('has_organization_permission',params:{'p_organization_id':org.id,'p_permission':'finance.manage'}),
  ]);
  if(!mounted)return;
  setState((){
   _accounts=(results[0] as List).map((r)=>Map<String,dynamic>.from(r)).toList();
   _entries=(results[1] as List).map((r)=>Map<String,dynamic>.from(r)).toList();
   _canManage=results[2]==true;_error=null;
  });
 }
 @override Widget build(BuildContext context){
  final colors=Theme.of(context).colorScheme;
  return Scaffold(
   appBar:AppBar(title:const Text('Comptabilité'),actions:[IconButton(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>FinancialReportsPage(client:widget.client))),tooltip:'États financiers',icon:const Icon(Icons.analytics_outlined)),IconButton(onPressed:_refresh,tooltip:'Actualiser',icon:const Icon(Icons.refresh))]),
   floatingActionButton:_canManage&&_organization!=null?FloatingActionButton.extended(onPressed:_posting?null:_newEntry,icon:const Icon(Icons.add),label:const Text('Nouvelle écriture')):null,
   body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_ErrorView(message:_error!,onRetry:_refresh):_organizations.isEmpty?const _EmptyView(message:'Créez une organisation pour ouvrir son espace comptable.'):RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(20),children:[
    DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation',prefixIcon:Icon(Icons.business_outlined),border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState(()=>_organization=_organizations.firstWhere((o)=>o.id==id));await _loadOrganization();}),
    const SizedBox(height:22),
    Text('Plan comptable',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    const SizedBox(height:10),
    if(_accounts.isEmpty) const _EmptyView(message:'Aucun compte comptable disponible.')
    else ..._accounts.map((a)=>Card(child:ListTile(leading:CircleAvatar(backgroundColor:colors.primaryContainer,child:Text((a['code'] as String).substring(0,2),style:TextStyle(color:colors.primary,fontWeight:FontWeight.bold))),title:Text(a['name'] as String),subtitle:Text((a['code'] as String)+' • '+(a['account_class'] as String)),trailing:Text(a['currency_code'] as String)))),
    const SizedBox(height:24),
    Row(children:[Expanded(child:Text('Journal des écritures',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),Text(_entries.length.toString()+' récentes',style:Theme.of(context).textTheme.labelMedium)]),
    const SizedBox(height:10),
    if(_entries.isEmpty) const _EmptyView(message:'Aucune écriture comptable enregistrée.')
    else ..._entries.map((e)=>Card(child:ListTile(leading:const Icon(Icons.receipt_long_outlined),title:Text(e['description'] as String,maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text('N° '+e['entry_number'].toString()+' • '+e['entry_date'].toString()),trailing:const Icon(Icons.chevron_right),onTap:()=>_showEntry(e)))),
   ])),
  );
 }
 Future<void> _refresh() async{try{await _loadOrganization();}catch(_){if(mounted)RenovaFeedback.show(context,message:'La comptabilité n’a pas pu être actualisée. Réessayez.',kind:FeedbackKind.error);}}
 Future<void> _newEntry() async{
  final org=_organization;if(org==null||_accounts.length<2){RenovaFeedback.show(context,message:'Il faut au moins deux comptes actifs pour enregistrer une écriture.',kind:FeedbackKind.warning);return;}
  final result=await showDialog<_JournalDraft>(context:context,builder:(_)=>_JournalDialog(accounts:_accounts));
  if(result==null)return;
  setState(()=>_posting=true);
  try{
   final id=_uuidV4();
   await widget.client.rpc('post_journal_entry',params:{
    'p_organization_id':org.id,'p_entry_date':result.date,'p_description':result.description,
    'p_source_type':'manual','p_source_id':id,
    'p_lines':[
     {'account_id':result.debitAccount,'memo':result.description,'debit':result.amount,'credit':0},
     {'account_id':result.creditAccount,'memo':result.description,'debit':0,'credit':result.amount},
    ],
   });
   if(!mounted)return;
   RenovaFeedback.show(context,message:'Écriture enregistrée et équilibrée dans le journal comptable.',kind:FeedbackKind.success);
   await _loadOrganization();
  }catch(_){
   if(mounted)RenovaFeedback.show(context,message:'L’écriture n’a pas été enregistrée. Vérifiez les comptes, le montant et vos droits comptables.',kind:FeedbackKind.error);
  }finally{if(mounted)setState(()=>_posting=false);}
 }
 Future<void> _showEntry(Map<String,dynamic> entry) async{
  try{
   final lines=await widget.client.from('journal_entry_lines').select('id,memo,debit,credit,ledger_accounts(code,name)').eq('entry_id',entry['id'] as String);
   if(!mounted)return;
   await showDialog<void>(context:context,builder:(context)=>AlertDialog(title:Text(entry['description'] as String),content:SizedBox(width:460,child:Column(mainAxisSize:MainAxisSize.min,children:[
    Text('Écriture N° '+entry['entry_number'].toString()+' • '+entry['entry_date'].toString()),
    const SizedBox(height:14),
    ...lines.map((line){final account=line['ledger_accounts'] as Map;return ListTile(dense:true,title:Text(account['code'].toString()+' — '+account['name'].toString()),subtitle:Text(line['memo']?.toString()??''),trailing:Text((line['debit'] as num)>0?'Débit : '+line['debit'].toString()+' XAF':'Crédit : '+line['credit'].toString()+' XAF'));}),
   ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Fermer'))]));
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le détail de cette écriture n’a pas pu être chargé.',kind:FeedbackKind.error);}
 }
 String _uuidV4(){
  final random=Random.secure();final bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;
  final hex=bytes.map((b)=>b.toRadixString(16).padLeft(2,'0')).join();
  return hex.substring(0,8)+'-'+hex.substring(8,12)+'-'+hex.substring(12,16)+'-'+hex.substring(16,20)+'-'+hex.substring(20);
 }
}

class _JournalDraft{
 const _JournalDraft({required this.description,required this.date,required this.debitAccount,required this.creditAccount,required this.amount});
 final String description,date,debitAccount,creditAccount;final num amount;
}
class _JournalDialog extends StatefulWidget{
 const _JournalDialog({required this.accounts});final List<Map<String,dynamic>> accounts;
 @override State<_JournalDialog> createState()=>_JournalDialogState();
}
class _JournalDialogState extends State<_JournalDialog>{
 final _form=GlobalKey<FormState>();final _description=TextEditingController();final _amount=TextEditingController();
 late String _debit=_accountIds.first;late String _credit=_accountIds.length>1?_accountIds[1]:_accountIds.first;
 late String _date=DateTime.now().toIso8601String().substring(0,10);
 List<String> get _accountIds=>widget.accounts.where((a)=>a['is_active']==true).map((a)=>a['id'] as String).toList();
 @override void dispose(){_description.dispose();_amount.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Nouvelle écriture comptable'),content:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480,maxHeight:580),child:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
  TextFormField(controller:_description,decoration:const InputDecoration(labelText:'Libellé de l’écriture'),validator:(v)=>v==null||v.trim().length<3?'Saisissez un libellé explicite.':null),
  const SizedBox(height:12),
  TextFormField(controller:_amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Montant (FCFA)'),validator:(v){final n=num.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<=0?'Saisissez un montant positif et fini.':null;}),
  const SizedBox(height:12),
  DropdownButtonFormField<String>(value:_debit,decoration:const InputDecoration(labelText:'Compte à débiter'),items:widget.accounts.where((a)=>a['is_active']==true).map((a)=>DropdownMenuItem(value:a['id'] as String,child:Text((a['code'] as String)+' — '+(a['name'] as String),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>_debit=v!)),
  const SizedBox(height:12),
  DropdownButtonFormField<String>(value:_credit,decoration:const InputDecoration(labelText:'Compte à créditer'),items:widget.accounts.where((a)=>a['is_active']==true).map((a)=>DropdownMenuItem(value:a['id'] as String,child:Text((a['code'] as String)+' — '+(a['name'] as String),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>_credit=v!)),
  const SizedBox(height:12),
  ListTile(contentPadding:EdgeInsets.zero,title:const Text('Date de l’écriture'),subtitle:Text(_date),trailing:IconButton(icon:const Icon(Icons.calendar_month_outlined),onPressed:()async{final picked=await showDatePicker(context:context,initialDate:DateTime.tryParse(_date)??DateTime.now(),firstDate:DateTime(2000),lastDate:DateTime(2100));if(picked!=null)setState(()=>_date=picked.toIso8601String().substring(0,10));})),
 ])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){if(!_form.currentState!.validate())return;if(_debit==_credit){RenovaFeedback.show(context,message:'Le compte débité et le compte crédité doivent être différents.',kind:FeedbackKind.warning);return;}Navigator.pop(context,_JournalDraft(description:_description.text.trim(),date:_date,debitAccount:_debit,creditAccount:_credit,amount:num.parse(_amount.text.replaceAll(',','.'))));},child:const Text('Enregistrer'))]);
}
class _EmptyView extends StatelessWidget{const _EmptyView({required this.message});final String message;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(22),child:Text(message,textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodyMedium));}
class _ErrorView extends StatelessWidget{const _ErrorView({required this.message,required this.onRetry});final String message;final VoidCallback onRetry;@override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),const SizedBox(height:14),FilledButton.icon(onPressed:onRetry,icon:const Icon(Icons.refresh),label:const Text('Réessayer'))])));}
