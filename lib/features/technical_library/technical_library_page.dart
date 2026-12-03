import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/feedback/renova_feedback.dart';

class TechnicalLibraryPage extends StatefulWidget{
 const TechnicalLibraryPage({super.key,required this.client,required this.organizationId});final SupabaseClient client;final String organizationId;
 @override State<TechnicalLibraryPage> createState()=>_TechnicalLibraryPageState();
}
class _TechnicalLibraryPageState extends State<TechnicalLibraryPage>{
 final _search=TextEditingController();List<Map<String,dynamic>> _articles=[];Set<String> _favorites={};bool _loading=true,_canManage=false,_busy=false;String _category='all';String? _error;
 @override void initState(){super.initState();_load();}
 @override void dispose(){_search.dispose();super.dispose();}
 Future<void> _load() async{
  setState(()=>_loading=true);
  try{
   final r=await Future.wait<dynamic>([
    widget.client.from('technical_articles').select('id,organization_id,title,summary,content,category,tags,source_name,source_url,status,created_at').order('created_at',ascending:false).limit(200),
    widget.client.from('technical_article_favorites').select('article_id').eq('user_id',widget.client.auth.currentUser!.id),
    widget.client.rpc('has_organization_permission',params:{'p_organization_id':widget.organizationId,'p_permission':'knowledge.manage'}),
   ]);
   if(!mounted)return;
   setState((){
    _articles=(r[0] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
    _favorites=(r[1] as List).map((x)=>x['article_id'] as String).toSet();
    _canManage=r[2]==true;_error=null;
   });
  }catch(_){if(mounted)setState(()=>_error='La bibliothèque technique ne peut pas être chargée.');}
  finally{if(mounted)setState(()=>_loading=false);}
 }
 List<Map<String,dynamic>> get _filtered=>_articles.where((a){
  final q=_search.text.trim().toLowerCase();final text=a['title'].toString()+' '+(a['summary']??'').toString()+' '+a['content'].toString();
  return (q.isEmpty||text.toLowerCase().contains(q))&&(_category=='all'||a['category']==_category);
 }).toList();
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Bibliothèque technique'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
 floatingActionButton:_canManage?FloatingActionButton.extended(onPressed:_busy?null:_newArticle,icon:const Icon(Icons.add),label:const Text('Ajouter un guide')):null,
 body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_Message(_error!,_load):RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(18),children:[
  Text('Guides, méthodes, fiches techniques et références BTP.',style:Theme.of(context).textTheme.bodyLarge),
  const SizedBox(height:14),TextField(controller:_search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Rechercher une formule, une méthode…',border:OutlineInputBorder())),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_category,decoration:const InputDecoration(labelText:'Domaine technique'),items:const [
   DropdownMenuItem(value:'all',child:Text('Tous les domaines')),
   DropdownMenuItem(value:'structures',child:Text('Structures et béton')),
   DropdownMenuItem(value:'masonry',child:Text('Maçonnerie')),
   DropdownMenuItem(value:'finishes',child:Text('Finitions')),
   DropdownMenuItem(value:'safety',child:Text('Sécurité')),
   DropdownMenuItem(value:'methods',child:Text('Méthodes et normes')),
   DropdownMenuItem(value:'other',child:Text('Autre')),
  ],onChanged:(v)=>setState(()=>_category=v??'all')),
  const SizedBox(height:16),
  if(_filtered.isEmpty)const _Message('Aucun article publié ne correspond à cette recherche.')
  else ..._filtered.map(_articleCard),
 ])));
 Widget _articleCard(Map<String,dynamic> a){
  final favorite=_favorites.contains(a['id']);
  return Card(margin:const EdgeInsets.only(bottom:9),child:ListTile(
   leading:const CircleAvatar(child:Icon(Icons.menu_book_outlined)),
   title:Text(a['title'].toString(),style:const TextStyle(fontWeight:FontWeight.w700)),
   subtitle:Text((a['summary']??a['category']??'').toString(),maxLines:2,overflow:TextOverflow.ellipsis),
   trailing:IconButton(onPressed:()=>_toggleFavorite(a['id'] as String),icon:Icon(favorite?Icons.bookmark:Icons.bookmark_border)),
   onTap:()=>_showArticle(a),
  ));
 }
 Future<void> _showArticle(Map<String,dynamic> a) async{
  await showDialog<void>(context:context,builder:(context)=>AlertDialog(
   title:Text(a['title'].toString()),
   content:SizedBox(width:560,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
    Text(a['category'].toString(),style:Theme.of(context).textTheme.labelMedium),
    if((a['summary']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:8,bottom:12),child:Text(a['summary'].toString(),style:const TextStyle(fontWeight:FontWeight.w700))),
    Text(a['content'].toString()),
    if((a['source_name']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:14),child:Text('Source : '+a['source_name'].toString())),
    if((a['source_url']??'').toString().isNotEmpty)TextButton.icon(onPressed:()=>_openSource(a['source_url'].toString()),icon:const Icon(Icons.open_in_new),label:const Text('Consulter la référence')),
   ]))),
   actions:[
    if(_canManage&&a['status']=='draft')TextButton(onPressed:(){Navigator.pop(context);_publish(a);},child:const Text('Publier')),
    TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Fermer')),
   ],
  ));
 }
 Future<void> _openSource(String url) async{
  final uri=Uri.tryParse(url);
  if(uri==null||!(uri.scheme=='https'||uri.scheme=='http')){
   RenovaFeedback.show(context,message:'Le lien de référence n’est pas valide.',kind:FeedbackKind.warning);return;
  }
  try{final opened=await launchUrl(uri,mode:LaunchMode.externalApplication);if(!opened&&mounted)RenovaFeedback.show(context,message:'Le lien de référence n’a pas pu être ouvert.',kind:FeedbackKind.error);}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Le lien de référence n’a pas pu être ouvert.',kind:FeedbackKind.error);}
 }
 Future<void> _toggleFavorite(String id) async{
  final wasFavorite=_favorites.contains(id);setState(()=>wasFavorite?_favorites.remove(id):_favorites.add(id));
  try{
   if(wasFavorite){await widget.client.from('technical_article_favorites').delete().eq('user_id',widget.client.auth.currentUser!.id).eq('article_id',id);}
   else{await widget.client.from('technical_article_favorites').insert({'user_id':widget.client.auth.currentUser!.id,'article_id':id});}
  }catch(_){if(mounted){setState(()=>wasFavorite?_favorites.add(id):_favorites.remove(id));RenovaFeedback.show(context,message:'Votre favori n’a pas pu être enregistré.',kind:FeedbackKind.error);}}
 }
 Future<void> _newArticle() async{
  final draft=await showDialog<_ArticleDraft>(context:context,builder:(_)=>const _ArticleDialog());
  if(draft==null)return;setState(()=>_busy=true);
  try{
   final id=_uuidV4();
   await widget.client.rpc('create_technical_article',params:{
    'p_organization_id':widget.organizationId,'p_title':draft.title,'p_summary':draft.summary,
    'p_content':draft.content,'p_category':draft.category,'p_tags':draft.tags,
    'p_source_name':draft.sourceName,'p_source_url':draft.sourceUrl.isEmpty?null:draft.sourceUrl,'p_article_id':id,
   });
   await widget.client.rpc('publish_technical_article',params:{'p_article_id':id});
   if(mounted)RenovaFeedback.show(context,message:'Le guide technique a été publié dans la bibliothèque.',kind:FeedbackKind.success);
   await _load();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Le guide n’a pas été publié. Vérifiez le contenu et la référence.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _publish(Map<String,dynamic> a) async{
  setState(()=>_busy=true);
  try{await widget.client.rpc('publish_technical_article',params:{'p_article_id':a['id']});if(mounted)RenovaFeedback.show(context,message:'Le guide est maintenant publié.',kind:FeedbackKind.success);await _load();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Le guide n’a pas pu être publié.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 String _uuidV4(){final r=Random.secure();final b=List<int>.generate(16,(_)=>r.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return h.substring(0,8)+'-'+h.substring(8,12)+'-'+h.substring(12,16)+'-'+h.substring(16,20)+'-'+h.substring(20);}
}
class _ArticleDraft{const _ArticleDraft(this.title,this.summary,this.content,this.category,this.tags,this.sourceName,this.sourceUrl);final String title,summary,content,category,sourceName,sourceUrl;final List<String> tags;}
class _ArticleDialog extends StatefulWidget{const _ArticleDialog();@override State<_ArticleDialog> createState()=>_ArticleDialogState();}
class _ArticleDialogState extends State<_ArticleDialog>{
 final _form=GlobalKey<FormState>();final _title=TextEditingController(),_summary=TextEditingController(),_content=TextEditingController(),_tags=TextEditingController(),_source=TextEditingController(),_url=TextEditingController();String _category='structures';
 @override void dispose(){for(final c in [_title,_summary,_content,_tags,_source,_url]){c.dispose();}super.dispose();}
 @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ajouter un guide technique'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Titre'), validator: (v) => v == null || v.trim().length < 3 ? 'Titre obligatoire.' : null),
              TextFormField(controller: _summary, decoration: const InputDecoration(labelText: 'Résumé')),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Catégorie'),
                items: const [
                  DropdownMenuItem(value: 'structures', child: Text('Structures et béton')),
                  DropdownMenuItem(value: 'masonry', child: Text('Maçonnerie')),
                  DropdownMenuItem(value: 'finishes', child: Text('Finitions')),
                  DropdownMenuItem(value: 'safety', child: Text('Sécurité')),
                  DropdownMenuItem(value: 'methods', child: Text('Méthodes et normes')),
                  DropdownMenuItem(value: 'other', child: Text('Autre')),
                ],
                onChanged: (v) => setState(() => _category = v!),
              ),
              TextFormField(controller: _content, minLines: 5, maxLines: 10, decoration: const InputDecoration(labelText: 'Contenu technique'), validator: (v) => v == null || v.trim().length < 30 ? 'Ajoutez un contenu suffisamment détaillé.' : null),
              TextFormField(controller: _tags, decoration: const InputDecoration(labelText: 'Mots-clés séparés par des virgules')),
              TextFormField(controller: _source, decoration: const InputDecoration(labelText: 'Source / organisme (facultatif)')),
              TextFormField(controller: _url, decoration: const InputDecoration(labelText: 'Lien de référence HTTPS (facultatif)')),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, _ArticleDraft(
              _title.text.trim(), _summary.text.trim(), _content.text.trim(),
              _category, _tags.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
              _source.text.trim(), _url.text.trim(),
            ));
          },
          child: const Text('Publier le guide'),
        ),
      ],
    );
  }
}
class _Message extends StatelessWidget{const _Message(this.message,[this.retry]);final String message;final VoidCallback? retry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),if(retry!=null)TextButton(onPressed:retry,child:const Text('Réessayer'))]));}
