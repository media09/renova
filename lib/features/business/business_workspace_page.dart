import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/feedback/renova_feedback.dart';
import '../accounting/accounting_workspace_page.dart';
import '../inventory/inventory_workspace_page.dart';
import '../procurement/purchase_orders_page.dart';
import '../sales/sales_workspace_page.dart';
import '../tenders/tender_workspace_page.dart';
import '../documents/documents_workspace_page.dart';
import '../workforce/workforce_workspace_page.dart';
import '../marketplace/marketplace_page.dart';
import '../technical_library/technical_library_page.dart';
import '../projects/data/workspace_repository.dart';
import '../notifications/notifications_page.dart';

class _BusinessModule {
 const _BusinessModule(this.title,this.subtitle,this.table,this.icon,this.permission,this.fields);
 final String title,subtitle,table,permission; final IconData icon; final List<_FieldSpec> fields;
}
class _FieldSpec {
 const _FieldSpec(this.key,this.label,{this.required=true,this.numeric=false,this.defaultValue='' });
 final String key,label,defaultValue; final bool required,numeric;
}
const _modules=[
 _BusinessModule('Clients','Répertoire des maîtres d’ouvrage','clients',Icons.person_pin_outlined,'projects.manage',[
  _FieldSpec('display_name','Nom du client'),_FieldSpec('email','Adresse e-mail',required:false),_FieldSpec('phone','Téléphone',required:false),_FieldSpec('address','Adresse',required:false)]),
 _BusinessModule('Fournisseurs','Répertoire des partenaires','suppliers',Icons.local_shipping_outlined,'inventory.manage',[
  _FieldSpec('name','Nom du fournisseur'),_FieldSpec('phone','Téléphone',required:false),_FieldSpec('email','Adresse e-mail',required:false),_FieldSpec('address','Adresse',required:false),_FieldSpec('city','Ville',required:false),_FieldSpec('tax_id','Identifiant fiscal',required:false),_FieldSpec('notes','Notes',required:false)]),
 _BusinessModule('Entrepôts','Dépôts et magasins','warehouses',Icons.warehouse_outlined,'inventory.manage',[
  _FieldSpec('name','Nom de l’entrepôt'),_FieldSpec('address','Adresse',required:false)]),
 _BusinessModule('Matériaux','Catalogue et prix unitaires','materials',Icons.inventory_2_outlined,'inventory.manage',[
  _FieldSpec('name','Désignation'),_FieldSpec('category','Catégorie',required:false),_FieldSpec('unit','Unité',defaultValue:'unité'),_FieldSpec('default_unit_price','Prix unitaire (FCFA)',numeric:true,defaultValue:'0'),_FieldSpec('sku','Référence / code',required:false)]),
 _BusinessModule('Dépenses','Dépenses enregistrées','expenses',Icons.receipt_long_outlined,'finance.manage',[
  _FieldSpec('category','Catégorie'),_FieldSpec('description','Description'),_FieldSpec('amount','Montant (FCFA)',numeric:true)]),
 _BusinessModule('Personnel','Équipe et collaborateurs','employees',Icons.groups_outlined,'members.manage',[
  _FieldSpec('full_name','Nom complet'),_FieldSpec('job_title','Fonction',required:false),_FieldSpec('phone','Téléphone',required:false),_FieldSpec('employee_number','Matricule',required:false)]),
 _BusinessModule('Comptabilité','Plan de comptes et journal','journal_entries',Icons.account_balance_outlined,'finance.read',const []),
 _BusinessModule('Appels d’offres et soumissions','DQE, offres techniques et financières, suivi des marchés','tenders',Icons.gavel_outlined,'projects.manage',const []),
 _BusinessModule('Devis','Propositions commerciales','quotations',Icons.request_quote_outlined,'finance.read',const []),
 _BusinessModule('Factures','Facturation et règlements','invoices',Icons.receipt_outlined,'finance.read',const []),
 _BusinessModule('Achats','Commandes fournisseurs','purchase_orders',Icons.shopping_cart_outlined,'inventory.manage',const []),
 _BusinessModule('Stocks','Mouvements et quantités disponibles','inventory_balances',Icons.warehouse_outlined,'inventory.manage',const []),
 _BusinessModule('Documents','Plans, contrats et pièces','documents',Icons.folder_copy_outlined,'documents.manage',const []),
 _BusinessModule('Marché BTP','Offres, matériaux et services','marketplace_listings',Icons.storefront_outlined,'',const []),
 _BusinessModule('Bibliothèque technique','Guides, méthodes et références','technical_articles',Icons.menu_book_outlined,'',const []),
 _BusinessModule('Notifications','Centre de notifications','user_notifications',Icons.notifications_none,'',const []),
];

class BusinessWorkspacePage extends StatefulWidget {
 const BusinessWorkspacePage({super.key,required this.client}); final SupabaseClient client;
 @override State<BusinessWorkspacePage> createState()=>_BusinessWorkspacePageState();
}
class _BusinessWorkspacePageState extends State<BusinessWorkspacePage> {
 late final WorkspaceRepository _repository=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[]; OrganizationSummary? _organization;
 bool _loading=true; bool _loadingPermissions=false; Set<String> _allowedPermissions={}; String? _error;
 @override void initState(){super.initState();_load();}
 Future<void> _load() async {
  setState(()=>_loading=true);
  try { final orgs=await _repository.organizations(); if(!mounted)return;
   setState(()=>_organizations=orgs..sort((a,b)=>a.name.compareTo(b.name)));
   if(_organization==null&&orgs.isNotEmpty)_organization=orgs.first; _error=null;
   if(_organization!=null)await _loadPermissions(_organization!);
  } catch(error){_error=_organizationLoadError(error);}
  if(mounted)setState(()=>_loading=false);
 }
 Future<void> _loadPermissions(OrganizationSummary organization) async {
  setState(()=>_loadingPermissions=true);
  try{
   final permissions=_modules.map((module)=>module.permission).where((value)=>value.isNotEmpty).toSet().toList();
   final results=await Future.wait(permissions.map((permission)=>widget.client.rpc(
    'has_organization_permission',
    params:{'p_organization_id':organization.id,'p_permission':permission},
   )));
   if(!mounted)return;
   setState(()=>_allowedPermissions={
    for(var i=0;i<permissions.length;i++) if(results[i]==true) permissions[i],
   });
  }catch(_){
   if(mounted)setState(()=>_allowedPermissions={});
  }finally{
   if(mounted)setState(()=>_loadingPermissions=false);
  }
 }
 bool _moduleAllowed(_BusinessModule module)=>module.permission.isEmpty||_allowedPermissions.contains(module.permission);
 @override Widget build(BuildContext context){
  final colors=Theme.of(context).colorScheme;
  return RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.fromLTRB(20,24,20,36),children:[
   Text('GESTION DE L’ENTREPRISE',style:Theme.of(context).textTheme.labelMedium?.copyWith(color:colors.primary,letterSpacing:1.5,fontWeight:FontWeight.w800)),
   const SizedBox(height:8),Text('Votre activité, au même endroit',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
   const SizedBox(height:8),Text('Gérez les ressources, les achats, les documents et le suivi financier de votre organisation.',style:Theme.of(context).textTheme.bodyMedium?.copyWith(color:colors.onSurfaceVariant)),
   const SizedBox(height:20),
   if(_loading) const LinearProgressIndicator()
   else if(_error!=null) _ErrorPanel(message:_error!,onRetry:_load)
   else if(_organizations.isEmpty) const _EmptyPanel(title:'Aucune organisation',body:'Créez d’abord une organisation dans l’espace Projets pour accéder à la gestion de votre activité.')
   else ...[
    DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation active',prefixIcon:Icon(Icons.business_outlined),border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name,overflow:TextOverflow.ellipsis))).toList(),onChanged:(id)async{if(id==null)return;final selected=_organizations.firstWhere((o)=>o.id==id);setState(()=>_organization=selected);await _loadPermissions(selected);}),
    const SizedBox(height:20),
    if(_loadingPermissions)const Padding(padding:EdgeInsets.all(28),child:Center(child:CircularProgressIndicator()))
    else if(_modules.where(_moduleAllowed).isEmpty)const _EmptyPanel(title:'Aucun module disponible',body:'Votre rôle ne dispose pas encore d’un accès aux modules de cette organisation.')
    else LayoutBuilder(builder:(context,c){final modules=_modules.where(_moduleAllowed).toList();final count=c.maxWidth>900?3:c.maxWidth>560?2:1;return GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:count,crossAxisSpacing:14,mainAxisSpacing:14,childAspectRatio:1.48),itemCount:modules.length,itemBuilder:(context,i)=>_ModuleCard(module:modules[i],onTap:()=>_openModule(modules[i])));})
   ]
  ]));
 }
 Future<void> _openModule(_BusinessModule module) async {
  final org=_organization;if(org==null)return;
  if(module.permission.isNotEmpty){
   try{
    final allowed=await widget.client.rpc('has_organization_permission',params:{'p_organization_id':org.id,'p_permission':module.permission});
    if(allowed!=true){if(mounted)RenovaFeedback.show(context,message:'Votre rôle dans cette organisation ne permet pas d’ouvrir ce module.',kind:FeedbackKind.warning);return;}
   }catch(_){if(mounted)RenovaFeedback.show(context,message:'La vérification de vos autorisations a échoué. Réessayez.',kind:FeedbackKind.error);return;}
  }
  if(!mounted)return;
  if(module.table=='user_notifications'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>NotificationsPage(client:widget.client,organization:org)));
   return;
  }
  if(module.table=='marketplace_listings'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>MarketplacePage(client:widget.client,organizationId:org.id)));
   return;
  }
  if(module.table=='technical_articles'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>TechnicalLibraryPage(client:widget.client,organizationId:org.id)));
   return;
  }
  if(module.table=='employees'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>WorkforceWorkspacePage(client:widget.client)));
   return;
  }
  if(module.table=='documents'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>DocumentsWorkspacePage(client:widget.client)));
   return;
  }
  if(module.table=='tenders'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>TenderWorkspacePage(client:widget.client)));
   return;
  }
  if(module.table=='quotations'||module.table=='invoices'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>SalesWorkspacePage(client:widget.client)));
   return;
  }
  if(module.table=='purchase_orders'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>PurchaseOrdersPage(client:widget.client)));
   return;
  }
  if(module.table=='inventory_balances'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>InventoryWorkspacePage(client:widget.client)));
   return;
  }
  if(module.table=='journal_entries'){
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>AccountingWorkspacePage(client:widget.client)));
   return;
  }
  await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>_ModuleRecordsPage(client:widget.client,organization:org,module:module)));
 }
}
class _ModuleCard extends StatelessWidget {
 const _ModuleCard({required this.module,required this.onTap}); final _BusinessModule module;final VoidCallback onTap;
 @override Widget build(BuildContext context){final colors=Theme.of(context).colorScheme;return Card(clipBehavior:Clip.antiAlias,child:InkWell(onTap:onTap,child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Container(width:42,height:42,decoration:BoxDecoration(color:colors.primaryContainer,borderRadius:BorderRadius.circular(13)),child:Icon(module.icon,color:colors.primary)),const Spacer(),
  Text(module.title,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),const SizedBox(height:4),
  Text(module.subtitle,maxLines:2,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.bodySmall?.copyWith(color:colors.onSurfaceVariant)),const SizedBox(height:10),
  Row(children:[Text('Ouvrir le module',style:TextStyle(color:colors.primary,fontWeight:FontWeight.w700,fontSize:12)),const Spacer(),Icon(Icons.arrow_forward_rounded,color:colors.primary,size:17)])
 ]))));}
}
class _ModuleRecordsPage extends StatefulWidget {
 const _ModuleRecordsPage({required this.client,required this.organization,required this.module});
 final SupabaseClient client;final OrganizationSummary organization;final _BusinessModule module;
 @override State<_ModuleRecordsPage> createState()=>_ModuleRecordsPageState();
}
class _ModuleRecordsPageState extends State<_ModuleRecordsPage>{
 List<Map<String,dynamic>> _rows=[];bool _loading=true;String? _error;
 @override void initState(){super.initState();_load();}
 Future<void> _load() async {
  setState(()=>_loading=true);
  try{final rows=await widget.client.from(widget.module.table).select().eq('organization_id',widget.organization.id).order('created_at',ascending:false).limit(100);if(!mounted)return;setState(()=>_rows=rows.map((r)=>Map<String,dynamic>.from(r)).toList());_error=null;}
  catch(_){if(!mounted)return;setState(()=>_error='Impossible de charger ces données. Vérifiez vos droits d’accès ou réessayez.');}
  if(mounted)setState(()=>_loading=false);
 }
 @override Widget build(BuildContext context){final m=widget.module;return Scaffold(appBar:AppBar(title:Text(m.title),actions:[IconButton(onPressed:_load,tooltip:'Actualiser',icon:const Icon(Icons.refresh))]),floatingActionButton:m.fields.isEmpty?null:FloatingActionButton.extended(onPressed:_create,icon:const Icon(Icons.add),label:const Text('Ajouter')),body:RefreshIndicator(onRefresh:_load,child:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_ErrorPanel(message:_error!,onRetry:_load):_rows.isEmpty?_EmptyPanel(title:'Aucun élément pour le moment',body:'Les éléments créés dans ce module apparaîtront ici.'):ListView.separated(padding:const EdgeInsets.all(16),itemCount:_rows.length,separatorBuilder:(_,__)=>const SizedBox(height:8),itemBuilder:(context,i)=>_RecordTile(row:_rows[i],module:m,onTap:m.table=='user_notifications'?()=>_markNotificationRead(_rows[i]):null,onEdit:m.fields.isEmpty?null:()=>_edit(_rows[i]),onDelete:m.fields.isEmpty?null:()=>_delete(_rows[i])))));}
 Future<void> _edit(Map<String,dynamic> row) async {
  final values=await showDialog<Map<String,String>>(context:context,builder:(context)=>_CreateRecordDialog(module:widget.module,initial:row,editing:true));
  if(values==null)return;
  try{
   await widget.client.from(widget.module.table).update(values).eq('id',row['id'].toString()).eq('organization_id',widget.organization.id);
   if(!mounted)return;
   RenovaFeedback.show(context,message:widget.module.title+' : les modifications ont été enregistrées.',kind:FeedbackKind.success);
   await _load();
  }catch(error){
   if(!mounted)return;
   RenovaFeedback.show(context,message:_mutationError(error,'La modification a échoué. Vérifiez vos autorisations et les données liées.'),kind:FeedbackKind.error);
  }
 }
 Future<void> _delete(Map<String,dynamic> row) async {
  final label=(row['name']??row['display_name']??row['full_name']??row['description']??'cet élément').toString();
  final confirmed=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
   icon:const Icon(Icons.delete_outline,color:Colors.red),
   title:const Text('Supprimer cet élément ?'),
   content:Text('Voulez-vous vraiment supprimer « $label » ? Cette action est définitive et peut être refusée si cet élément est déjà utilisé dans des opérations.'),
   actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),style:FilledButton.styleFrom(backgroundColor:Colors.red),child:const Text('Supprimer'))],
  ));
  if(confirmed!=true)return;
  try{
   await widget.client.from(widget.module.table).delete().eq('id',row['id'].toString()).eq('organization_id',widget.organization.id);
   if(!mounted)return;
   RenovaFeedback.show(context,message:widget.module.title+' : l’élément a été supprimé.',kind:FeedbackKind.success);
   await _load();
  }catch(error){
   if(!mounted)return;
   RenovaFeedback.show(context,message:_mutationError(error,'Suppression impossible : cet élément est peut-être déjà utilisé dans des documents, commandes ou mouvements.'),kind:FeedbackKind.error);
  }
 }
 Future<void> _markNotificationRead(Map<String,dynamic> row) async {
  if(row['read_at']!=null)return;
  final userId=widget.client.auth.currentUser?.id;if(userId==null)return;
  try{
   await widget.client.from('user_notifications').update({'read_at':DateTime.now().toUtc().toIso8601String()}).eq('id',row['id'] as String).eq('user_id',userId);
   await _load();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Cette notification n’a pas pu être marquée comme lue. Réessayez.',kind:FeedbackKind.error);}
 }
 Future<void> _create() async {
  final values=await showDialog<Map<String,String>>(context:context,builder:(context)=>_CreateRecordDialog(module:widget.module));if(values==null)return;
  try{final data=<String,dynamic>{'organization_id':widget.organization.id,...values};
   if(widget.module.table=='expenses'){data['recorded_by']=widget.client.auth.currentUser!.id;data['expense_date']=DateTime.now().toIso8601String().substring(0,10);}
   if(widget.module.table=='suppliers')data['created_by']=widget.client.auth.currentUser!.id;
   if(widget.module.table=='employees')data['employment_status']='active';if(widget.module.table=='materials')data['currency_code']='XAF';
   await widget.client.from(widget.module.table).insert(data);if(!mounted)return;
   RenovaFeedback.show(context,message:widget.module.title+' : l’enregistrement a été créé et sauvegardé.',kind:FeedbackKind.success);await _load();
  }catch(_){if(!mounted)return;RenovaFeedback.show(context,message:widget.module.title+' : la sauvegarde a échoué. Vérifiez les champs obligatoires et vos autorisations.',kind:FeedbackKind.error);}
 }
}
class _CreateRecordDialog extends StatefulWidget{
 const _CreateRecordDialog({required this.module,this.initial=const {},this.editing=false});final _BusinessModule module;final Map<String,dynamic> initial;final bool editing;
 @override State<_CreateRecordDialog> createState()=>_CreateRecordDialogState();
}
class _CreateRecordDialogState extends State<_CreateRecordDialog>{
 final _form=GlobalKey<FormState>();final Map<String,TextEditingController> _controllers={};
 @override void initState(){super.initState();for(final f in widget.module.fields){_controllers[f.key]=TextEditingController(text:(widget.initial[f.key]?.toString()??f.defaultValue));}}
 @override void dispose(){for(final c in _controllers.values){c.dispose();}super.dispose();}
 @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text((widget.editing?'Modifier : ':'Ajouter : ') + widget.module.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 520),
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: widget.module.fields.map((field) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _controllers[field.key],
                    keyboardType: field.numeric
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: field.label,
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (field.required &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Ce champ est obligatoire.';
                      }
                      if (field.numeric &&
                          value != null &&
                          value.trim().isNotEmpty &&
                          num.tryParse(value.replaceAll(',', '.')) == null) {
                        return 'Saisissez un montant valide.';
                      }
                      return null;
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final result = <String, String>{};
            for (final field in widget.module.fields) {
              final value = _controllers[field.key]!.text.trim();
              if (value.isNotEmpty) {
                result[field.key] = field.numeric
                    ? value.replaceAll(',', '.')
                    : value;
              }
            }
            Navigator.pop(context, result);
          },
          child: Text(widget.editing?'Enregistrer les modifications':'Enregistrer'),
        ),
      ],
    );
  }
}
class _RecordTile extends StatelessWidget{
 const _RecordTile({required this.row,required this.module,this.onTap,this.onEdit,this.onDelete});final Map<String,dynamic> row;final _BusinessModule module;final VoidCallback? onTap,onEdit,onDelete;
  @override
  Widget build(BuildContext context) {
    final title = (row['name'] ?? row['display_name'] ?? row['full_name'] ??
        row['title'] ?? row['description'] ?? row['number'] ??
        row['category'] ?? 'Enregistrement').toString();
    final subtitle = [
      row['status'], row['city'], row['job_title'], row['category'],
      row['body'],
      row['amount'] != null ? '${row['amount']} FCFA' : null,
      row['default_unit_price'] != null
          ? '${row['default_unit_price']} FCFA / unité' : null,
    ].where((value) => value != null && value.toString().isNotEmpty)
        .join(' • ');
    return Card(
      child: ListTile(
        leading: Icon(module.icon,
            color: Theme.of(context).colorScheme.primary),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: subtitle.isEmpty
            ? null
            : Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: row['read_at'] == null &&
                module.table == 'user_notifications'
            ? const Icon(Icons.mark_email_unread_outlined)
            : PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') onEdit?.call();
                  if (value == 'delete') onDelete?.call();
                },
                itemBuilder: (_) => [
                  if (onEdit != null)
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(children: [
                        Icon(Icons.edit_outlined),
                        SizedBox(width: 8),
                        Text('Modifier'),
                      ]),
                    ),
                  if (onDelete != null)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(children: [
                        Icon(Icons.delete_outline, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Supprimer'),
                      ]),
                    ),
                ],
              ),
      ),
    );
  }
}
class _EmptyPanel extends StatelessWidget{const _EmptyPanel({required this.title,required this.body});final String title,body;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.inbox_outlined,size:40,color:Theme.of(context).colorScheme.onSurfaceVariant),const SizedBox(height:12),Text(title,style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:6),Text(body,textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodySmall)]));}
class _ErrorPanel extends StatelessWidget{const _ErrorPanel({required this.message,required this.onRetry});final String message;final VoidCallback onRetry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off_outlined,size:38),const SizedBox(height:12),Text(message,textAlign:TextAlign.center),const SizedBox(height:12),OutlinedButton.icon(onPressed:onRetry,icon:const Icon(Icons.refresh),label:const Text('Réessayer'))]));}

String _organizationLoadError(Object error) {
 if(error is AuthException) return 'Votre session a expiré. Reconnectez-vous puis réessayez.';
 if(error is PostgrestException) {
  if(error.code=='42501') return 'Votre compte n’a pas encore les autorisations nécessaires pour consulter ces organisations.';
  if(error.code=='PGRST301') return 'Votre session n’est plus valide. Reconnectez-vous puis réessayez.';
  return 'Le serveur a refusé la lecture des organisations (${error.code}). Réessayez ou contactez le support.';
 }
 return 'Impossible de contacter le service des organisations. Vérifiez votre connexion Internet puis réessayez.';
}

String _mutationError(Object error,String fallback){
 if(error is PostgrestException){
  if(error.code=='42501')return 'Action refusée : votre rôle ne dispose pas de la permission nécessaire.';
  if(error.code=='23503')return 'Suppression impossible : cet élément est déjà utilisé ailleurs (commande, stock, devis ou historique). Archivez-le si cette option existe.';
  if(error.code=='23505')return 'Un élément portant déjà ces informations existe dans cette organisation.';
 }
 return fallback;
}
