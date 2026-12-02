import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';

class DocumentsWorkspacePage extends StatefulWidget{
 const DocumentsWorkspacePage({super.key,required this.client});final SupabaseClient client;
 @override State<DocumentsWorkspacePage> createState()=>_DocumentsWorkspacePageState();
}
class _DocumentsWorkspacePageState extends State<DocumentsWorkspacePage>{
 late final WorkspaceRepository _workspace=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[];OrganizationSummary? _organization;
 List<Map<String,dynamic>> _sites=[],_documents=[];
 bool _loading=true,_uploading=false;String? _error;
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize() async{
  setState(()=>_loading=true);
  try{_organizations=await _workspace.organizations();_organization??=_organizations.isEmpty?null:_organizations.first;await _loadData();}
  catch(_){_error='Les documents de cette organisation ne sont pas accessibles.';}
  if(mounted)setState(()=>_loading=false);
 }
 Future<void> _loadData() async{
  final org=_organization;if(org==null)return;
  final r=await Future.wait([
   widget.client.from('construction_sites').select('id,name').eq('organization_id',org.id).order('name'),
   widget.client.from('documents').select('id,title,category,storage_path,mime_type,file_size,version_number,is_confidential,created_at,site_id,construction_sites(name)').eq('organization_id',org.id).order('created_at',ascending:false).limit(100),
  ]);
  if(!mounted)return;
  setState((){
   _sites=(r[0] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _documents=(r[1] as List).map((x)=>Map<String,dynamic>.from(x)).toList();_error=null;
  });
 }
 @override Widget build(BuildContext context){
  return Scaffold(appBar:AppBar(title:const Text('Documents et plans'),actions:[IconButton(onPressed:_refresh,tooltip:'Actualiser',icon:const Icon(Icons.refresh))]),
   floatingActionButton:_organization!=null?FloatingActionButton.extended(onPressed:_uploading?null:_upload,icon:const Icon(Icons.upload_file),label:const Text('Importer un fichier')):null,
   body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_Message(message:_error!,onRetry:_refresh):_organizations.isEmpty?const _Message(message:'Créez une organisation pour gérer ses documents.'):RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(18),children:[
    DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation',prefixIcon:Icon(Icons.business_outlined),border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState(()=>_organization=_organizations.firstWhere((o)=>o.id==id));await _loadData();}),
    const SizedBox(height:18),Text('Bibliothèque de documents',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
    const SizedBox(height:10),
    if(_documents.isEmpty)const _Message(message:'Aucun document importé. Vous pouvez ajouter des plans, contrats, rapports, photos et pièces PDF.')
    else ..._documents.map(_documentCard),
   ])));
 }
 Widget _documentCard(Map<String,dynamic> row){
  final site=row['construction_sites'] as Map?;
  final bytes=row['file_size'] as num?;
  return Card(margin:const EdgeInsets.only(bottom:8),child:ListTile(
   leading:Icon(_iconFor(row['mime_type']?.toString()??'')),
   title:Text(row['title'].toString(),maxLines:2,overflow:TextOverflow.ellipsis),
   subtitle:Text((row['category']??'Document').toString()+' • '+(site?['name']?.toString()??'Organisation')+' • '+(bytes==null?'Taille inconnue':_formatSize(bytes.toInt()))),
   trailing:const Icon(Icons.open_in_new),
   onTap:()=>_openDocument(row),
  ));
 }
 Future<void> _upload() async{
  final org=_organization;if(org==null)return;
  final selection=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:const ['pdf','png','jpg','jpeg','webp','doc','docx','xls','xlsx'],withData:true);
  if(selection==null||selection.files.isEmpty)return;
  final file=selection.files.single;final bytes=file.bytes;
  if(bytes==null){RenovaFeedback.show(context,message:'Le fichier n’a pas pu être lu. Réessayez avec un autre fichier.',kind:FeedbackKind.error);return;}
  if(bytes.length>50*1024*1024){RenovaFeedback.show(context,message:'Le fichier dépasse la limite de 50 Mo.',kind:FeedbackKind.warning);return;}
  final draft=await showDialog<_DocumentDraft>(context:context,builder:(_)=>_DocumentDialog(sites:_sites,defaultName:file.name));
  if(draft==null)return;
  setState(()=>_uploading=true);
  final extension=file.extension?.toLowerCase()??'bin';final mime=_mimeFor(extension);
  final safeName=file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'),'_');
  final site=_sites.where((s)=>s['id']==draft.siteId).firstOrNull;
  final bucket=draft.siteId==null?'renova-org-documents':'renova-site-documents';
  final path=draft.siteId==null?org.id+'/'+_uuidV4()+'_'+safeName:org.id+'/'+draft.siteId!+'/'+_uuidV4()+'_'+safeName;
  try{
   await widget.client.storage.from(bucket).uploadBinary(path,bytes,fileOptions:FileOptions(contentType:mime,upsert:false));
   try{
    await widget.client.from('documents').insert({
     'organization_id':org.id,'site_id':draft.siteId,'title':draft.title,'category':draft.category,
     'storage_path':path,'mime_type':mime,'file_size':bytes.length,'version_number':1,
     'is_confidential':draft.confidential,'uploaded_by':widget.client.auth.currentUser!.id,
    });
   }catch(_){
    try{await widget.client.storage.from(bucket).remove([path]);}catch(_){}
    rethrow;
   }
   if(mounted)RenovaFeedback.show(context,message:'Le document a été importé dans le stockage privé de RENOVA.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){
   if(mounted)RenovaFeedback.show(context,message:'Le document n’a pas été importé. Vérifiez votre autorisation, le type de fichier et votre connexion.',kind:FeedbackKind.error);
  }finally{if(mounted)setState(()=>_uploading=false);}
 }
 Future<void> _openDocument(Map<String,dynamic> row) async{
  final org=_organization;if(org==null)return;
  final siteId=row['site_id'] as String?;
  final bucket=siteId==null?'renova-org-documents':'renova-site-documents';
  try{
   final url=await widget.client.storage.from(bucket).createSignedUrl(row['storage_path'] as String,90);
   final launched=await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication);
   if(!launched&&mounted)RenovaFeedback.show(context,message:'Le document a été retrouvé, mais aucun lecteur externe n’a pu l’ouvrir.',kind:FeedbackKind.warning);
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le lien sécurisé du document n’a pas pu être créé. Vérifiez vos droits d’accès.',kind:FeedbackKind.error);}
 }
 Future<void> _refresh() async{try{await _loadData();}catch(_){if(mounted)RenovaFeedback.show(context,message:'Les documents n’ont pas pu être actualisés.',kind:FeedbackKind.error);}}
 IconData _iconFor(String mime)=>mime=='application/pdf'?Icons.picture_as_pdf_outlined:mime.startsWith('image/')?Icons.image_outlined:mime.contains('word')?Icons.description_outlined:mime.contains('sheet')||mime.contains('excel')?Icons.table_chart_outlined:Icons.insert_drive_file_outlined;
 String _mimeFor(String ext)=>switch(ext){'pdf'=>'application/pdf','png'=>'image/png','jpg'||'jpeg'=>'image/jpeg','webp'=>'image/webp','doc'=>'application/msword','docx'=>'application/vnd.openxmlformats-officedocument.wordprocessingml.document','xls'=>'application/vnd.ms-excel','xlsx'=>'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',_=>'application/octet-stream'};
 String _formatSize(int bytes)=>bytes>=1024*1024?(bytes/(1024*1024)).toStringAsFixed(1)+' Mo':(bytes/1024).toStringAsFixed(0)+' Ko';
 String _uuidV4(){final r=Random.secure();final b=List<int>.generate(16,(_)=>r.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return h.substring(0,8)+'-'+h.substring(8,12)+'-'+h.substring(12,16)+'-'+h.substring(16,20)+'-'+h.substring(20);}
}
class _DocumentDraft{const _DocumentDraft({required this.title,required this.category,required this.siteId,required this.confidential});final String title,category;final String? siteId;final bool confidential;}
class _DocumentDialog extends StatefulWidget{const _DocumentDialog({required this.sites,required this.defaultName});final List<Map<String,dynamic>> sites;final String defaultName;@override State<_DocumentDialog> createState()=>_DocumentDialogState();}
class _DocumentDialogState extends State<_DocumentDialog>{
 final _form=GlobalKey<FormState>();late final TextEditingController _title=TextEditingController(text:widget.defaultName);String _category='plan';String? _site;bool _confidential=false;
 @override void dispose(){_title.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Informations du document'),content:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
  TextFormField(controller:_title,decoration:const InputDecoration(labelText:'Titre du document'),validator:(v)=>v==null||v.trim().length<2?'Saisissez un titre.':null),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_category,decoration:const InputDecoration(labelText:'Catégorie'),items:const [DropdownMenuItem(value:'plan',child:Text('Plan / dessin')),DropdownMenuItem(value:'contract',child:Text('Contrat')),DropdownMenuItem(value:'report',child:Text('Rapport')),DropdownMenuItem(value:'photo',child:Text('Photo')),DropdownMenuItem(value:'invoice',child:Text('Facture')),DropdownMenuItem(value:'other',child:Text('Autre'))],onChanged:(v)=>setState(()=>_category=v!)),
  const SizedBox(height:10),DropdownButtonFormField<String?>(value:_site,decoration:const InputDecoration(labelText:'Chantier (facultatif)'),items:[const DropdownMenuItem<String?>(value:null,child:Text('Document de l’organisation')),...widget.sites.map((s)=>DropdownMenuItem<String?>(value:s['id'] as String,child:Text(s['name'].toString())))],onChanged:(v)=>setState(()=>_site=v)),
  CheckboxListTile(value:_confidential,onChanged:(v)=>setState(()=>_confidential=v??false),contentPadding:EdgeInsets.zero,title:const Text('Document confidentiel'),subtitle:const Text('Visible uniquement aux personnes autorisées à gérer les documents.')),
 ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){if(!_form.currentState!.validate())return;Navigator.pop(context,_DocumentDraft(title:_title.text.trim(),category:_category,siteId:_site,confidential:_confidential));},child:const Text('Importer'))]);
}
class _Message extends StatelessWidget{const _Message({required this.message,this.onRetry});final String message;final VoidCallback? onRetry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),if(onRetry!=null)TextButton.icon(onPressed:onRetry,icon:const Icon(Icons.refresh),label:const Text('Réessayer'))]));}
