import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/feedback/renova_feedback.dart';

class SiteDocumentsPage extends StatefulWidget{
 const SiteDocumentsPage({super.key,required this.client,required this.siteId,required this.siteName});final SupabaseClient client;final String siteId,siteName;
 @override State<SiteDocumentsPage> createState()=>_SiteDocumentsPageState();
}
class _SiteDocumentsPageState extends State<SiteDocumentsPage>{
 late Future<List<Map<String,dynamic>>> _documents=_load();
 Future<List<Map<String,dynamic>>> _load() async{
  final rows=await widget.client.from('documents').select('id,title,category,storage_path,mime_type,file_size,created_at,is_confidential').eq('site_id',widget.siteId).eq('is_confidential',false).order('created_at',ascending:false);
  return rows.map((r)=>Map<String,dynamic>.from(r)).toList();
 }
 void _reload()=>setState(()=>_documents=_load());
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('Documents · '+widget.siteName),actions:[IconButton(onPressed:_reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:_documents,builder:(context,snapshot){
  if(snapshot.hasError)return _state('Les documents partagés ne peuvent pas être chargés.',retry:_reload);
  if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
  final rows=snapshot.data!;
  if(rows.isEmpty)return _state('Aucun document n’a encore été partagé sur ce chantier.');
  return ListView.separated(padding:const EdgeInsets.all(16),itemCount:rows.length,separatorBuilder:(_,__)=>const SizedBox(height:8),itemBuilder:(context,index){
   final row=rows[index];return Card(child:ListTile(leading:Icon(_icon(row['mime_type']?.toString()??'')),title:Text(row['title'].toString()),subtitle:Text((row['category']??'Document').toString()+' • '+_size(row['file_size'] as num?)),trailing:const Icon(Icons.open_in_new),onTap:()=>_open(row)));
  });
 }));
 }
 Widget _state(String text,{VoidCallback? retry})=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(text,textAlign:TextAlign.center),if(retry!=null)TextButton(onPressed:retry,child:const Text('Réessayer'))])));
 Future<void> _open(Map<String,dynamic> row) async{
  try{final url=await widget.client.storage.from('renova-site-documents').createSignedUrl(row['storage_path'] as String,90);final opened=await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication);if(!opened&&mounted)RenovaFeedback.show(context,message:'Le document est disponible, mais aucun lecteur externe n’a pu l’ouvrir.',kind:FeedbackKind.warning);}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Vous ne pouvez pas ouvrir ce document pour le moment.',kind:FeedbackKind.error);}
 }
 IconData _icon(String mime)=>mime=='application/pdf'?Icons.picture_as_pdf_outlined:mime.startsWith('image/')?Icons.image_outlined:Icons.insert_drive_file_outlined;
 String _size(num? bytes)=>bytes==null?'Taille inconnue':bytes>=1024*1024?(bytes/(1024*1024)).toStringAsFixed(1)+' Mo':(bytes/1024).toStringAsFixed(0)+' Ko';
}
