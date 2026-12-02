import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';

class FinancialReportsPage extends StatefulWidget{
 const FinancialReportsPage({super.key,required this.client});final SupabaseClient client;
 @override State<FinancialReportsPage> createState()=>_FinancialReportsPageState();
}
class _FinancialReportsPageState extends State<FinancialReportsPage>{
 late final WorkspaceRepository _workspace=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[];OrganizationSummary? _organization;
 DateTime _start=DateTime(DateTime.now().year,1,1),_end=DateTime.now();
 List<Map<String,dynamic>> _trialBalance=[];Map<String,dynamic> _income={},_balance={},_cash={};
 bool _loading=true;int _tab=0;String? _error;
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize() async{
  try{_organizations=await _workspace.organizations();_organization??=_organizations.isEmpty?null:_organizations.first;await _loadReports();}
  catch(_){_error='Les états financiers ne peuvent pas être chargés.';}
  if(mounted)setState(()=>_loading=false);
 }
 Future<void> _loadReports() async{
  final org=_organization;if(org==null)return;
  setState(()=>_loading=true);
  try{
   final start=_start.toIso8601String().substring(0,10),end=_end.toIso8601String().substring(0,10);
   final r=await Future.wait([
    widget.client.rpc('get_trial_balance',params:{'p_organization_id':org.id,'p_start_date':start,'p_end_date':end}),
    widget.client.rpc('get_income_statement',params:{'p_organization_id':org.id,'p_start_date':start,'p_end_date':end}),
    widget.client.rpc('get_balance_sheet',params:{'p_organization_id':org.id,'p_end_date':end}),
    widget.client.rpc('get_cash_flow',params:{'p_organization_id':org.id,'p_start_date':start,'p_end_date':end}),
   ]);
   if(!mounted)return;
   setState((){
    _trialBalance=(r[0] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
    _income=Map<String,dynamic>.from(r[1] as Map);_balance=Map<String,dynamic>.from(r[2] as Map);_cash=Map<String,dynamic>.from(r[3] as Map);_error=null;
   });
  }catch(_){if(mounted)setState(()=>_error='Les états financiers n’ont pas pu être calculés. Vérifiez vos droits et la période sélectionnée.');}
  finally{if(mounted)setState(()=>_loading=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('États financiers'),actions:[IconButton(onPressed:_loadReports,tooltip:'Actualiser',icon:const Icon(Icons.refresh))]),body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_Message(_error!,_loadReports):_organizations.isEmpty?const _Message('Aucune organisation disponible.',_loadReports):RefreshIndicator(onRefresh:_loadReports,child:ListView(padding:const EdgeInsets.all(18),children:[
  DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation',border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState(()=>_organization=_organizations.firstWhere((o)=>o.id==id));await _loadReports();}),
  const SizedBox(height:12),Row(children:[
   Expanded(child:OutlinedButton.icon(onPressed:()=>_pickDate(true),icon:const Icon(Icons.calendar_today_outlined),label:Text('Du '+_start.toIso8601String().substring(0,10)))),
   const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:()=>_pickDate(false),icon:const Icon(Icons.event_outlined),label:Text('Au '+_end.toIso8601String().substring(0,10)))),
  ]),
  const SizedBox(height:14),SegmentedButton<int>(segments:const [
   ButtonSegment(value:0,label:Text('Balance')),
   ButtonSegment(value:1,label:Text('Résultat')),
   ButtonSegment(value:2,label:Text('Bilan')),
   ButtonSegment(value:3,label:Text('Trésorerie')),
  ],selected:{_tab},onSelectionChanged:(s)=>setState(()=>_tab=s.first)),
  const SizedBox(height:16),
  if(_tab==0)_trialBalanceView(context),
  if(_tab==1)_summaryView(context,'Compte de résultat',[
   ('Produits',_income['income']),('Charges',_income['expenses']),('Résultat net',_income['net_result']),
  ]),
  if(_tab==2)_summaryView(context,'Bilan au '+(_balance['as_of']??''),[
   ('Actif',_balance['assets']),('Passif',_balance['liabilities']),('Capitaux propres et résultat',_balance['equity']),
   ('Total passif + capitaux propres',_balance['total_liabilities_and_equity']),('Écart de bilan',_balance['difference']),
  ]),
  if(_tab==3)_summaryView(context,'Flux de trésorerie',[
   ('Entrées',_cash['cash_inflows']),('Sorties',_cash['cash_outflows']),('Variation nette',_cash['net_change']),
  ]),
 ])));
 Widget _trialBalanceView(BuildContext context){
  final debit=_trialBalance.fold<num>(0,(s,r)=>s+(r['debit_total'] as num));final credit=_trialBalance.fold<num>(0,(s,r)=>s+(r['credit_total'] as num));
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text('Balance générale',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
   const SizedBox(height:8),Text('Total débits : '+_money(debit)+' • Total crédits : '+_money(credit)),
   const SizedBox(height:12),..._trialBalance.map((r)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(r['account_code'].toString()+' · '+r['account_name'].toString(),style:const TextStyle(fontWeight:FontWeight.w700)),
    const SizedBox(height:5),Row(children:[Expanded(child:Text('Débit '+_money(r['debit_total'] as num))),Expanded(child:Text('Crédit '+_money(r['credit_total'] as num)))]),
    Text('Solde débiteur '+_money(r['debit_balance'] as num)+' · créditeur '+_money(r['credit_balance'] as num),style:Theme.of(context).textTheme.bodySmall),
   ])))),
  ]);
 }
 Widget _summaryView(BuildContext context,String title,List<(String,dynamic)> rows)=>Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Text(title,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),const SizedBox(height:12),
  ...rows.map((r)=>Padding(padding:const EdgeInsets.symmetric(vertical:9),child:Row(children:[Expanded(child:Text(r.$1)),Text(_money((r.$2 as num?)??0),style:const TextStyle(fontWeight:FontWeight.w700))]))),
 ])));
 Future<void> _pickDate(bool start) async{
  final picked=await showDatePicker(context:context,initialDate:start?_start:_end,firstDate:DateTime(2000),lastDate:DateTime(2100));
  if(picked==null)return;
  if(start){if(picked.isAfter(_end)){RenovaFeedback.show(context,message:'La date de début doit précéder la date de fin.',kind:FeedbackKind.warning);return;}_start=picked;}
  else{if(picked.isBefore(_start)){RenovaFeedback.show(context,message:'La date de fin doit suivre la date de début.',kind:FeedbackKind.warning);return;}_end=picked;}
  await _loadReports();
 }
 String _money(num value)=>value.toStringAsFixed(0)+' XAF';
}
class _Message extends StatelessWidget{const _Message(this.message,this.retry);final String message;final VoidCallback retry;@override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),TextButton(onPressed:retry,child:const Text('Réessayer'))])));}
