import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';

class PurchaseOrdersPage extends StatefulWidget{
 const PurchaseOrdersPage({super.key,required this.client});final SupabaseClient client;
 @override State<PurchaseOrdersPage> createState()=>_PurchaseOrdersPageState();
}
class _PurchaseOrdersPageState extends State<PurchaseOrdersPage>{
 late final WorkspaceRepository _workspace=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[];OrganizationSummary? _organization;
 List<Map<String,dynamic>> _suppliers=[],_materials=[],_warehouses=[],_orders=[];
 bool _loading=true,_canManage=false,_canApprove=false,_busy=false;String? _error;
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize() async{
  setState(()=>_loading=true);
  try{_organizations=await _workspace.organizations();_organization??=_organizations.isEmpty?null:_organizations.first;await _loadData();}
  catch(_){_error='Les commandes fournisseurs n’ont pas pu être chargées.';}
  if(mounted)setState(()=>_loading=false);
 }
 Future<void> _loadData() async{
  final org=_organization;if(org==null)return;
  final r=await Future.wait<dynamic>([
   widget.client.from('suppliers').select('id,name').eq('organization_id',org.id).eq('is_active',true).order('name'),
   widget.client.from('materials').select('id,name,unit,default_unit_price').eq('organization_id',org.id).eq('is_active',true).order('name'),
   widget.client.from('warehouses').select('id,name').eq('organization_id',org.id).order('name'),
   widget.client.from('purchase_orders').select('id,number,status,order_date,expected_date,total,suppliers(name)').eq('organization_id',org.id).order('created_at',ascending:false).limit(100),
   widget.client.rpc('has_organization_permission',params:{'p_organization_id':org.id,'p_permission':'inventory.manage'}),
   widget.client.rpc('has_organization_permission',params:{'p_organization_id':org.id,'p_permission':'projects.manage'}),
  ]);
  if(!mounted)return;
  setState((){
   _suppliers=(r[0] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _materials=(r[1] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _warehouses=(r[2] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _orders=(r[3] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _canManage=r[4]==true;_canApprove=r[5]==true;_error=null;
  });
 }
 @override Widget build(BuildContext context){
  return Scaffold(appBar:AppBar(title:const Text('Achats et fournisseurs'),actions:[IconButton(onPressed:_refresh,tooltip:'Actualiser',icon:const Icon(Icons.refresh))]),
   floatingActionButton:_canManage&&_materials.isNotEmpty?FloatingActionButton.extended(onPressed:_busy?null:_newOrder,icon:const Icon(Icons.add),label:const Text('Nouvelle commande')):null,
   body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_Message(message:_error!,onRetry:_refresh):_organizations.isEmpty?const _Message(message:'Créez une organisation pour gérer les achats.'):RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(18),children:[
    DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation',prefixIcon:Icon(Icons.business_outlined),border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState(()=>_organization=_organizations.firstWhere((o)=>o.id==id));await _loadData();}),
    const SizedBox(height:20),Text('Commandes fournisseurs',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    const SizedBox(height:10),
    if(_orders.isEmpty)const _Message(message:'Aucune commande créée. Créez une commande pour commencer le suivi des achats.')
    else ..._orders.map(_orderCard),
   ])));
 }
 Widget _orderCard(Map<String,dynamic> order){
  final status=order['status'].toString();final supplier=order['suppliers'] as Map?;
  final statusLabel=switch(status){'draft'=>'Brouillon','submitted'=>'À approuver','approved'=>'Approuvée','partially_received'=>'Partiellement reçue','received'=>'Réceptionnée','cancelled'=>'Annulée',_=>status};
  final color=switch(status){'received'=>Colors.green,'cancelled'=>Colors.red,'approved'=>Colors.blue,'partially_received'=>Colors.orange,_=>Theme.of(context).colorScheme.onSurfaceVariant};
  return Card(margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:Text(order['number'].toString(),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),Text(statusLabel,style:TextStyle(color:color,fontWeight:FontWeight.w700))]),
   const SizedBox(height:5),Text(supplier?['name']?.toString()??'Fournisseur non précisé'),
   const SizedBox(height:5),Text('Date : '+order['order_date'].toString()+' • Total : '+(order['total'] as num).toStringAsFixed(0)+' XAF'),
   if(_canManage||_canApprove)Wrap(spacing:8,runSpacing:4,children:[
    if(status=='draft'&&_canManage)TextButton.icon(onPressed:_busy?null:()=>_submit(order),icon:const Icon(Icons.send_outlined),label:const Text('Soumettre')),
    if(status=='submitted'&&_canApprove)TextButton.icon(onPressed:_busy?null:()=>_approve(order),icon:const Icon(Icons.verified_outlined),label:const Text('Approuver')),
    if((status=='approved'||status=='partially_received')&&_canManage)TextButton.icon(onPressed:_busy?null:()=>_receive(order),icon:const Icon(Icons.inventory_2_outlined),label:const Text('Réceptionner')),
   ]),
  ])));
 }
 Future<void> _newOrder() async{
  final org=_organization;if(org==null)return;
  final draft=await showDialog<_OrderDraft>(context:context,builder:(_)=>_OrderDialog(materials:_materials,suppliers:_suppliers));
  if(draft==null)return;setState(()=>_busy=true);
  try{
   final stamp=DateTime.now().microsecondsSinceEpoch.toString();
   await widget.client.rpc('create_purchase_order',params:{
    'p_organization_id':org.id,'p_supplier_id':draft.supplierId,'p_number':'BC-'+stamp,
    'p_lines':draft.lines,'p_site_id':null,'p_expected_date':null,'p_notes':draft.notes,'p_purchase_order_id':_uuidV4(),
   });
   if(mounted)RenovaFeedback.show(context,message:'La commande fournisseur a été créée en brouillon.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'La commande n’a pas été créée. Vérifiez les articles, les quantités et les prix.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _submit(Map<String,dynamic> order) async{await _runOrderAction('submit_purchase_order',order,'La commande a été soumise pour approbation.');}
 Future<void> _approve(Map<String,dynamic> order) async{await _runOrderAction('approve_purchase_order',order,'La commande a été approuvée.');}
 Future<void> _runOrderAction(String rpc,Map<String,dynamic> order,String message) async{
  setState(()=>_busy=true);
  try{await widget.client.rpc(rpc,params:{'p_purchase_order_id':order['id']});if(mounted)RenovaFeedback.show(context,message:message,kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Cette étape de la commande n’a pas pu être enregistrée. Vérifiez son statut et vos droits.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _receive(Map<String,dynamic> order) async{
  if(_warehouses.isEmpty){RenovaFeedback.show(context,message:'Créez un entrepôt avant de réceptionner une commande.',kind:FeedbackKind.warning);return;}
  try{
   final lines=await widget.client.from('purchase_order_lines').select('id,description,quantity,received_quantity,unit_price,material_id,materials(name,unit)').eq('purchase_order_id',order['id']);
   if(!mounted)return;
   final draft=await showDialog<_ReceiptDraft>(context:context,builder:(_)=>_ReceiptDialog(lines:lines.map((x)=>Map<String,dynamic>.from(x)).toList(),warehouses:_warehouses));
   if(draft==null)return;setState(()=>_busy=true);
   await widget.client.rpc('receive_purchase_order',params:{
    'p_purchase_order_id':order['id'],'p_receipt_id':_uuidV4(),'p_warehouse_id':draft.warehouseId,
    'p_lines':draft.lines,'p_receipt_number':null,'p_notes':draft.notes,
   });
   if(mounted)RenovaFeedback.show(context,message:'Réception enregistrée. Le stock du dépôt a été mis à jour automatiquement.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'La réception n’a pas été enregistrée. Vérifiez les quantités restantes et l’entrepôt.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _refresh() async{try{await _loadData();}catch(_){if(mounted)RenovaFeedback.show(context,message:'Les commandes n’ont pas pu être actualisées.',kind:FeedbackKind.error);}}
 String _uuidV4(){final random=Random.secure();final bytes=List<int>.generate(16,(_)=>random.nextInt(256));bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;final h=bytes.map((b)=>b.toRadixString(16).padLeft(2,'0')).join();return h.substring(0,8)+'-'+h.substring(8,12)+'-'+h.substring(12,16)+'-'+h.substring(16,20)+'-'+h.substring(20);}
}

class _OrderDraft{const _OrderDraft({required this.supplierId,required this.lines,required this.notes});final String? supplierId;final List<Map<String,dynamic>> lines;final String notes;}
class _OrderLineInput{_OrderLineInput(this.materialId,this.quantity,this.price);String materialId;final TextEditingController quantity,price;void dispose(){quantity.dispose();price.dispose();}}
class _OrderDialog extends StatefulWidget{
 const _OrderDialog({required this.materials,required this.suppliers});final List<Map<String,dynamic>> materials,suppliers;
 @override State<_OrderDialog> createState()=>_OrderDialogState();
}
class _OrderDialogState extends State<_OrderDialog>{
 final _form=GlobalKey<FormState>();final _notes=TextEditingController();String? _supplier;
 late final List<_OrderLineInput> _lines=[_newLine(widget.materials.first)];
 _OrderLineInput _newLine(Map<String,dynamic> m)=>_OrderLineInput(m['id'] as String,TextEditingController(text:'1'),TextEditingController(text:(m['default_unit_price'] as num).toString()));
 void _addLine(){setState(()=>_lines.add(_newLine(widget.materials.first)));}
 void _removeLine(int i){if(_lines.length==1)return;setState(()=>_lines.removeAt(i).dispose());}
 @override void dispose(){_notes.dispose();for(final l in _lines){l.dispose();}super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Nouvelle commande fournisseur'),content:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520,maxHeight:620),child:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
  DropdownButtonFormField<String?>(value:_supplier,decoration:const InputDecoration(labelText:'Fournisseur (facultatif)'),items:[const DropdownMenuItem<String?>(value:null,child:Text('Non précisé')),...widget.suppliers.map((s)=>DropdownMenuItem<String?>(value:s['id'] as String,child:Text(s['name'].toString())))],onChanged:(v)=>setState(()=>_supplier=v)),
  const SizedBox(height:12),..._lines.asMap().entries.map((entry){final i=entry.key;final line=entry.value;return Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
   Row(children:[Expanded(child:Text('Article '+(i+1).toString(),style:const TextStyle(fontWeight:FontWeight.w700))),IconButton(onPressed:()=>_removeLine(i),icon:const Icon(Icons.delete_outline))]),
   DropdownButtonFormField<String>(value:line.materialId,decoration:const InputDecoration(labelText:'Matériau'),items:widget.materials.map((m)=>DropdownMenuItem(value:m['id'] as String,child:Text(m['name'].toString()))).toList(),onChanged:(v)=>setState(()=>line.materialId=v!)),
   Row(children:[Expanded(child:TextFormField(controller:line.quantity,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Quantité'),validator:_positive)),const SizedBox(width:8),Expanded(child:TextFormField(controller:line.price,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Prix unitaire'),validator:_nonNegative))]),
  ])));}),
  Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:_addLine,icon:const Icon(Icons.add),label:const Text('Ajouter un article'))),
  TextFormField(controller:_notes,decoration:const InputDecoration(labelText:'Notes de commande (facultatif)')),
 ])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){if(!_form.currentState!.validate())return;final payload=_lines.map((l){final m=widget.materials.firstWhere((m)=>m['id']==l.materialId);return <String,dynamic>{'material_id':l.materialId,'description':m['name'],'unit':m['unit'],'quantity':num.parse(l.quantity.text.replaceAll(',','.')),'unit_price':num.parse(l.price.text.replaceAll(',','.'))};}).toList();Navigator.pop(context,_OrderDraft(supplierId:_supplier,lines:payload,notes:_notes.text.trim()));},child:const Text('Créer le brouillon'))]);
 String? _positive(String? v){final n=num.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<=0?'Valeur positive requise.':null;}
 String? _nonNegative(String? v){final n=num.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<0?'Prix invalide.':null;}
}
class _ReceiptDraft{const _ReceiptDraft({required this.warehouseId,required this.lines,required this.notes});final String warehouseId;final List<Map<String,dynamic>> lines;final String notes;}
class _ReceiptLineInput{_ReceiptLineInput(this.lineId,this.remaining):quantity=TextEditingController(text:remaining.toStringAsFixed(2));final String lineId;final num remaining;final TextEditingController quantity;void dispose()=>quantity.dispose();}
class _ReceiptDialog extends StatefulWidget{
 const _ReceiptDialog({required this.lines,required this.warehouses});final List<Map<String,dynamic>> lines,warehouses;
 @override State<_ReceiptDialog> createState()=>_ReceiptDialogState();
}
class _ReceiptDialogState extends State<_ReceiptDialog>{
 final _form=GlobalKey<FormState>();final _notes=TextEditingController();late String _warehouse=widget.warehouses.first['id'] as String;late final List<_ReceiptLineInput> _lines=widget.lines.map((l)=>_ReceiptLineInput(l['id'] as String,(l['quantity'] as num)-(l['received_quantity'] as num))).toList();
 @override void dispose(){_notes.dispose();for(final l in _lines){l.dispose();}super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Réception de la commande'),content:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520,maxHeight:620),child:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
  DropdownButtonFormField<String>(value:_warehouse,decoration:const InputDecoration(labelText:'Entrepôt de réception'),items:widget.warehouses.map((w)=>DropdownMenuItem(value:w['id'] as String,child:Text(w['name'].toString()))).toList(),onChanged:(v)=>setState(()=>_warehouse=v!)),
  const SizedBox(height:12),..._lines.asMap().entries.map((e){final line=_lines[e.key];final data=widget.lines[e.key];final material=data['materials'] as Map?;return Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(material?['name']?.toString()??data['description'].toString(),style:const TextStyle(fontWeight:FontWeight.w700)),
   Text('Commandé : '+data['quantity'].toString()+' • Déjà reçu : '+data['received_quantity'].toString()+' • Reste : '+line.remaining.toString()),
   TextFormField(controller:line.quantity,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Quantité reçue maintenant'),validator:(v){final n=num.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<0||n>line.remaining?'La quantité doit être comprise entre zéro et le reste à recevoir.':null;}),
  ])));}),
  TextFormField(controller:_notes,decoration:const InputDecoration(labelText:'Notes de réception (facultatif)')),
 ])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){if(!_form.currentState!.validate())return;final payload=<Map<String,dynamic>>[];for(final l in _lines){final q=num.parse(l.quantity.text.replaceAll(',','.'));if(q>0)payload.add({'purchase_order_line_id':l.lineId,'quantity':q});}if(payload.isEmpty){RenovaFeedback.show(context,message:'Saisissez au moins une quantité reçue.',kind:FeedbackKind.warning);return;}Navigator.pop(context,_ReceiptDraft(warehouseId:_warehouse,lines:payload,notes:_notes.text.trim()));},child:const Text('Confirmer la réception'))]);
}
class _Message extends StatelessWidget{const _Message({required this.message,this.onRetry});final String message;final VoidCallback? onRetry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),if(onRetry!=null)TextButton.icon(onPressed:onRetry,icon:const Icon(Icons.refresh),label:const Text('Réessayer'))]));}
