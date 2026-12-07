import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';

class InventoryWorkspacePage extends StatefulWidget{
 const InventoryWorkspacePage({super.key,required this.client});final SupabaseClient client;
 @override State<InventoryWorkspacePage> createState()=>_InventoryWorkspacePageState();
}
class _InventoryWorkspacePageState extends State<InventoryWorkspacePage>{
 late final WorkspaceRepository _workspace=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[];OrganizationSummary? _organization;
 List<Map<String,dynamic>> _materials=[],_warehouses=[],_balances=[],_movements=[];
 bool _loading=true,_canManage=false,_saving=false;String? _error;
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize() async{
  setState(()=>_loading=true);
  try{_organizations=await _workspace.organizations();_organization??=_organizations.isEmpty?null:_organizations.first;await _loadData();}
  catch(_){_error='Les données de stock ne sont pas disponibles. Réessayez.';}
  if(mounted)setState(()=>_loading=false);
 }
 Future<void> _loadData() async{
  final org=_organization;if(org==null)return;
  final result=await Future.wait<dynamic>([
   widget.client.from('materials').select('id,name,unit,default_unit_price,is_active').eq('organization_id',org.id).eq('is_active',true).order('name'),
   widget.client.from('warehouses').select('id,name,address').eq('organization_id',org.id).order('name'),
   widget.client.from('inventory_balances').select('id,quantity_on_hand,updated_at,materials(name,unit),warehouses(name)').eq('organization_id',org.id).order('updated_at',ascending:false),
   widget.client.from('stock_movements').select('id,movement_type,quantity,unit_cost,moved_at,reference,materials(name,unit),warehouses(name)').eq('organization_id',org.id).order('moved_at',ascending:false).limit(30),
   widget.client.rpc('has_organization_permission',params:{'p_organization_id':org.id,'p_permission':'inventory.manage'}),
  ]);
  if(!mounted)return;
  setState((){
   _materials=(result[0] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
   _warehouses=(result[1] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
   _balances=(result[2] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
   _movements=(result[3] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
   _canManage=result[4]==true;_error=null;
  });
 }
 @override Widget build(BuildContext context){
  final colors=Theme.of(context).colorScheme;
  return Scaffold(appBar:AppBar(title:const Text('Gestion des stocks'),actions:[IconButton(onPressed:_refresh,tooltip:'Actualiser',icon:const Icon(Icons.refresh))]),
   floatingActionButton:_canManage&&_materials.isNotEmpty&&_warehouses.isNotEmpty?FloatingActionButton.extended(onPressed:_saving?null:_newMovement,icon:const Icon(Icons.add),label:const Text('Mouvement')):null,
   body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_MessageView(message:_error!,onRetry:_refresh):_organizations.isEmpty?const _MessageView(message:'Créez une organisation pour gérer son stock.'):RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(18),children:[
    DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation',prefixIcon:Icon(Icons.business_outlined),border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState(()=>_organization=_organizations.firstWhere((o)=>o.id==id));await _loadData();}),
    const SizedBox(height:20),
    Row(children:[Expanded(child:Text('Stock disponible',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),Text(_balances.length.toString()+' références',style:Theme.of(context).textTheme.labelMedium)]),
    const SizedBox(height:10),
    if(_balances.isEmpty)const _MessageView(message:'Aucun stock enregistré. Ajoutez d’abord des matériaux et un entrepôt, puis enregistrez une réception.')
    else ..._balances.map((b){final material=Map<String,dynamic>.from(b['materials'] as Map);final warehouse=Map<String,dynamic>.from(b['warehouses'] as Map);return Card(child:ListTile(leading:CircleAvatar(backgroundColor:colors.primaryContainer,child:Icon(Icons.inventory_2_outlined,color:colors.primary)),title:Text(material['name'].toString()),subtitle:Text(warehouse['name'].toString()+' • '+material['unit'].toString()),trailing:Text((b['quantity_on_hand'] as num).toStringAsFixed(3),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))));}),
    const SizedBox(height:24),
    Text('Catalogue des matériaux',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    const SizedBox(height:8),
    ..._materials.map((m)=>Card(child:ListTile(
      leading:const Icon(Icons.inventory_2_outlined),
      title:Text(m['name'].toString()),
      subtitle:Text(m['unit'].toString()+' • '+((m['default_unit_price'] as num?)?.toStringAsFixed(0)??'0')+' FCFA'),
      trailing:_canManage?PopupMenuButton<String>(onSelected:(action)=>_manageCatalogRecord('materials',m,action),itemBuilder:(_)=>const [
        PopupMenuItem(value:'edit',child:Text('Modifier')),
        PopupMenuItem(value:'archive',child:Text('Archiver')),
        PopupMenuItem(value:'delete',child:Text('Supprimer')),
      ]):null,
    ))),
    const SizedBox(height:24),
    Text('Entrepôts',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    const SizedBox(height:8),
    ..._warehouses.map((w)=>Card(child:ListTile(
      leading:const Icon(Icons.warehouse_outlined),
      title:Text(w['name'].toString()),
      subtitle:Text((w['address']??'Adresse non renseignée').toString()),
      trailing:_canManage?PopupMenuButton<String>(onSelected:(action)=>_manageCatalogRecord('warehouses',w,action),itemBuilder:(_)=>const [
        PopupMenuItem(value:'edit',child:Text('Modifier')),
        PopupMenuItem(value:'delete',child:Text('Supprimer')),
      ]):null,
    ))),
    const SizedBox(height:24),
    Row(children:[Expanded(child:Text('Mouvements récents',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),Text(_movements.length.toString(),style:Theme.of(context).textTheme.labelMedium)]),
    const SizedBox(height:10),
    if(_movements.isEmpty)const _MessageView(message:'Aucun mouvement de stock enregistré.')
    else ..._movements.map((m){final material=Map<String,dynamic>.from(m['materials'] as Map);final warehouse=Map<String,dynamic>.from(m['warehouses'] as Map);final type=m['movement_type'].toString();final incoming=type=='receipt'||type=='transfer_in'||type=='adjustment_in';final label=switch(type){'receipt'=>'Réception','issue'=>'Sortie / consommation','transfer_in'=>'Transfert entrant','transfer_out'=>'Transfert sortant','adjustment_in'=>'Ajustement positif','adjustment_out'=>'Ajustement négatif',_=>'Mouvement'};return Card(child:ListTile(leading:Icon(incoming?Icons.south_west:Icons.north_east,color:incoming?colors.primary:colors.error),title:Text(material['name'].toString()),subtitle:Text(warehouse['name'].toString()+' • '+label+' • '+(m['reference']??'Sans référence').toString()),trailing:Text((incoming?'+':'−')+(m['quantity'] as num).toStringAsFixed(2)+' '+material['unit'].toString(),style:const TextStyle(fontWeight:FontWeight.w700))));}),
    if(_canManage&&_warehouses.length>1)Padding(padding:const EdgeInsets.only(top:18),child:OutlinedButton.icon(onPressed:_saving?null:_transfer,icon:const Icon(Icons.swap_horiz),label:const Text('Transférer entre entrepôts'))),
   ])));
 }
 Future<void> _refresh() async{try{await _loadData();}catch(_){if(mounted)RenovaFeedback.show(context,message:'Le stock n’a pas pu être actualisé. Réessayez.',kind:FeedbackKind.error);}}
 Future<void> _manageCatalogRecord(String table,Map<String,dynamic> row,String action) async {
  if(!_canManage)return;
  if(action=='delete'||action=='archive'){
   final label=(row['name']??'cet élément').toString();
   final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    title:Text(action=='archive'?'Archiver ce matériau ?':'Supprimer cet élément ?'),
    content:Text('Voulez-vous traiter « $label » ? Les opérations déjà liées à cet élément peuvent empêcher sa suppression.'),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(action=='archive'?'Archiver':'Supprimer'))],
   ));
   if(confirm!=true)return;
   setState(()=>_saving=true);
   try{
    if(action=='archive'&&table=='materials'){
     await widget.client.from('materials').update({'is_active':false}).eq('id',row['id'].toString()).eq('organization_id',_organization!.id);
    }else{
     await widget.client.from(table).delete().eq('id',row['id'].toString()).eq('organization_id',_organization!.id);
    }
    if(mounted)RenovaFeedback.show(context,message:action=='archive'?'Matériau archivé.':'Élément supprimé.',kind:FeedbackKind.success);
    await _loadData();
   }catch(error){
    if(mounted)RenovaFeedback.show(context,message:error is PostgrestException&&error.code=='23503'?'Suppression impossible : cet élément est déjà utilisé dans l’historique des stocks ou des achats.':'Opération refusée. Vérifiez vos droits et les éléments associés.',kind:FeedbackKind.error);
   }finally{if(mounted)setState(()=>_saving=false);}
   return;
  }
  final name=TextEditingController(text:row['name']?.toString()??'');
  final address=TextEditingController(text:row['address']?.toString()??'');
  final unit=TextEditingController(text:row['unit']?.toString()??'');
  final price=TextEditingController(text:row['default_unit_price']?.toString()??'0');
  final form=GlobalKey<FormState>();
  final saved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
   title:Text('Modifier ${table=='materials'?'le matériau':'l’entrepôt'}'),
   content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextFormField(controller:name,decoration:const InputDecoration(labelText:'Nom'),validator:(v)=>v==null||v.trim().isEmpty?'Champ obligatoire.':null),
    TextFormField(controller:address,decoration:const InputDecoration(labelText:'Adresse')),
    if(table=='materials')TextFormField(controller:unit,decoration:const InputDecoration(labelText:'Unité'),validator:(v)=>v==null||v.trim().isEmpty?'Champ obligatoire.':null),
    if(table=='materials')TextFormField(controller:price,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Prix unitaire (FCFA)'),validator:(v)=>num.tryParse((v??'').replaceAll(',','.'))==null?'Prix invalide.':null),
   ]))),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:(){if(form.currentState!.validate())Navigator.pop(ctx,true);},child:const Text('Enregistrer'))],
  ));
  if(saved!=true){name.dispose();address.dispose();unit.dispose();price.dispose();return;}
  setState(()=>_saving=true);
  try{
   final changes=<String,dynamic>{'name':name.text.trim(),'address':address.text.trim().isEmpty?null:address.text.trim()};
   if(table=='materials'){changes['unit']=unit.text.trim();changes['default_unit_price']=num.parse(price.text.replaceAll(',','.'));}
   await widget.client.from(table).update(changes).eq('id',row['id'].toString()).eq('organization_id',_organization!.id);
   if(mounted)RenovaFeedback.show(context,message:'Modifications enregistrées.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Modification impossible. Vérifiez les champs et vos autorisations.',kind:FeedbackKind.error);}
  finally{name.dispose();address.dispose();unit.dispose();price.dispose();if(mounted)setState(()=>_saving=false);}
 }
 Future<void> _newMovement() async{
  final org=_organization;if(org==null)return;
  final draft=await showDialog<_StockDraft>(context:context,builder:(_)=>_StockMovementDialog(materials:_materials,warehouses:_warehouses));
  if(draft==null)return;setState(()=>_saving=true);
  try{
   await widget.client.rpc('record_stock_movement',params:{
    'p_organization_id':org.id,'p_material_id':draft.materialId,'p_warehouse_id':draft.warehouseId,
    'p_movement_type':draft.type,'p_quantity':draft.quantity,'p_unit_cost':draft.unitCost,
    'p_site_id':null,'p_reference':draft.reference,'p_notes':draft.notes,'p_movement_id':_uuidV4(),
   });
   if(mounted)RenovaFeedback.show(context,message:'Le mouvement de stock a été enregistré et le solde recalculé.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le mouvement n’a pas été enregistré. Vérifiez le stock disponible, le matériau et l’entrepôt.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_saving=false);}
 }
 Future<void> _transfer() async{
  final org=_organization;if(org==null)return;
  final draft=await showDialog<_TransferDraft>(context:context,builder:(_)=>_StockTransferDialog(materials:_materials,warehouses:_warehouses));
  if(draft==null)return;setState(()=>_saving=true);
  try{
   await widget.client.rpc('transfer_stock',params:{
    'p_organization_id':org.id,'p_material_id':draft.materialId,'p_from_warehouse_id':draft.fromId,
    'p_to_warehouse_id':draft.toId,'p_quantity':draft.quantity,'p_transfer_id':_uuidV4(),
    'p_unit_cost':draft.unitCost,'p_site_id':null,'p_reference':draft.reference,'p_notes':draft.notes,
   });
   if(mounted)RenovaFeedback.show(context,message:'Le transfert est enregistré. Les deux entrepôts ont été mis à jour dans la même transaction.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le transfert a été refusé. Vérifiez le stock disponible et les deux entrepôts.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_saving=false);}
 }
 String _uuidV4(){final random=Random.secure();final bytes=List<int>.generate(16,(_)=>random.nextInt(256));bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;final hex=bytes.map((b)=>b.toRadixString(16).padLeft(2,'0')).join();return hex.substring(0,8)+'-'+hex.substring(8,12)+'-'+hex.substring(12,16)+'-'+hex.substring(16,20)+'-'+hex.substring(20);}
}

class _StockDraft{const _StockDraft({required this.materialId,required this.warehouseId,required this.type,required this.quantity,required this.unitCost,required this.reference,required this.notes});final String materialId,warehouseId,type,reference,notes;final num quantity;final num? unitCost;}
class _TransferDraft{const _TransferDraft({required this.materialId,required this.fromId,required this.toId,required this.quantity,required this.unitCost,required this.reference,required this.notes});final String materialId,fromId,toId,reference,notes;final num quantity;final num? unitCost;}

class _StockMovementDialog extends StatefulWidget{
 const _StockMovementDialog({required this.materials,required this.warehouses});final List<Map<String,dynamic>> materials,warehouses;
 @override State<_StockMovementDialog> createState()=>_StockMovementDialogState();
}
class _StockMovementDialogState extends State<_StockMovementDialog>{
 final _form=GlobalKey<FormState>();final _quantity=TextEditingController();final _cost=TextEditingController();final _reference=TextEditingController();final _notes=TextEditingController();
 late String _material=widget.materials.first['id'] as String;late String _warehouse=widget.warehouses.first['id'] as String;String _type='receipt';
 @override void dispose(){_quantity.dispose();_cost.dispose();_reference.dispose();_notes.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Enregistrer un mouvement'),content:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460,maxHeight:590),child:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
  DropdownButtonFormField<String>(value:_material,decoration:const InputDecoration(labelText:'Matériau'),items:widget.materials.map((m)=>DropdownMenuItem(value:m['id'] as String,child:Text(m['name'].toString()))).toList(),onChanged:(v)=>setState(()=>_material=v!)),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_warehouse,decoration:const InputDecoration(labelText:'Entrepôt'),items:widget.warehouses.map((w)=>DropdownMenuItem(value:w['id'] as String,child:Text(w['name'].toString()))).toList(),onChanged:(v)=>setState(()=>_warehouse=v!)),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_type,decoration:const InputDecoration(labelText:'Type de mouvement'),items:const [DropdownMenuItem(value:'receipt',child:Text('Réception')),DropdownMenuItem(value:'issue',child:Text('Sortie / consommation')),DropdownMenuItem(value:'adjustment_in',child:Text('Ajustement positif')),DropdownMenuItem(value:'adjustment_out',child:Text('Ajustement négatif'))],onChanged:(v)=>setState(()=>_type=v!)),
  const SizedBox(height:10),TextFormField(controller:_quantity,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Quantité'),validator:(v){final n=num.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<=0?'Saisissez une quantité positive.':null;}),
  const SizedBox(height:10),TextFormField(controller:_cost,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Coût unitaire (facultatif)'),validator:(v){if(v==null||v.trim().isEmpty)return null;final n=num.tryParse(v.replaceAll(',','.'));return n==null||!n.isFinite||n<0?'Saisissez un coût valide.':null;}),
  const SizedBox(height:10),TextFormField(controller:_reference,decoration:const InputDecoration(labelText:'Référence (facultatif)')),
  const SizedBox(height:10),TextFormField(controller:_notes,decoration:const InputDecoration(labelText:'Notes (facultatif)')),
 ])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){if(!_form.currentState!.validate())return;final q=num.parse(_quantity.text.replaceAll(',','.'));final c=_cost.text.trim().isEmpty?null:num.parse(_cost.text.replaceAll(',','.'));Navigator.pop(context,_StockDraft(materialId:_material,warehouseId:_warehouse,type:_type,quantity:q,unitCost:c,reference:_reference.text.trim(),notes:_notes.text.trim()));},child:const Text('Enregistrer'))]);
}
class _StockTransferDialog extends StatefulWidget{
 const _StockTransferDialog({required this.materials,required this.warehouses});final List<Map<String,dynamic>> materials,warehouses;
 @override State<_StockTransferDialog> createState()=>_StockTransferDialogState();
}
class _StockTransferDialogState extends State<_StockTransferDialog>{
 final _form=GlobalKey<FormState>();final _quantity=TextEditingController();final _cost=TextEditingController();final _reference=TextEditingController();final _notes=TextEditingController();
 late String _material=widget.materials.first['id'] as String;late String _from=widget.warehouses.first['id'] as String;late String _to=widget.warehouses[1]['id'] as String;
 @override void dispose(){_quantity.dispose();_cost.dispose();_reference.dispose();_notes.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Transférer le stock'),content:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460,maxHeight:560),child:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
  DropdownButtonFormField<String>(value:_material,decoration:const InputDecoration(labelText:'Matériau'),items:widget.materials.map((m)=>DropdownMenuItem(value:m['id'] as String,child:Text(m['name'].toString()))).toList(),onChanged:(v)=>setState(()=>_material=v!)),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_from,decoration:const InputDecoration(labelText:'Entrepôt de départ'),items:widget.warehouses.map((w)=>DropdownMenuItem(value:w['id'] as String,child:Text(w['name'].toString()))).toList(),onChanged:(v)=>setState(()=>_from=v!)),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_to,decoration:const InputDecoration(labelText:'Entrepôt de destination'),items:widget.warehouses.map((w)=>DropdownMenuItem(value:w['id'] as String,child:Text(w['name'].toString()))).toList(),onChanged:(v)=>setState(()=>_to=v!)),
  const SizedBox(height:10),TextFormField(controller:_quantity,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Quantité à transférer'),validator:(v){final n=num.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<=0?'Saisissez une quantité positive.':null;}),
  const SizedBox(height:10),TextFormField(controller:_cost,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Coût unitaire (facultatif)'),validator:(v){if(v==null||v.trim().isEmpty)return null;final n=num.tryParse(v.replaceAll(',','.'));return n==null||!n.isFinite||n<0?'Saisissez un coût valide.':null;}),
  const SizedBox(height:10),TextFormField(controller:_reference,decoration:const InputDecoration(labelText:'Référence (facultatif)')),
  const SizedBox(height:10),TextFormField(controller:_notes,decoration:const InputDecoration(labelText:'Notes (facultatif)')),
 ])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){if(!_form.currentState!.validate())return;if(_from==_to){RenovaFeedback.show(context,message:'Choisissez deux entrepôts différents.',kind:FeedbackKind.warning);return;}final q=num.parse(_quantity.text.replaceAll(',','.'));final c=_cost.text.trim().isEmpty?null:num.parse(_cost.text.replaceAll(',','.'));Navigator.pop(context,_TransferDraft(materialId:_material,fromId:_from,toId:_to,quantity:q,unitCost:c,reference:_reference.text.trim(),notes:_notes.text.trim()));},child:const Text('Transférer'))]);
}
class _MessageView extends StatelessWidget{const _MessageView({required this.message,this.onRetry});final String message;final VoidCallback? onRetry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),if(onRetry!=null)Padding(padding:const EdgeInsets.only(top:12),child:OutlinedButton.icon(onPressed:onRetry,icon:const Icon(Icons.refresh),label:const Text('Réessayer')))]));}
