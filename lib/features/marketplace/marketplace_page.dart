import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/feedback/renova_feedback.dart';

class MarketplacePage extends StatefulWidget{
 const MarketplacePage({super.key,required this.client,required this.organizationId});final SupabaseClient client;final String organizationId;
 @override State<MarketplacePage> createState()=>_MarketplacePageState();
}
class _MarketplacePageState extends State<MarketplacePage>{
 final _search=TextEditingController();List<Map<String,dynamic>> _listings=[],_inquiries=[];bool _loading=true,_canManage=false,_busy=false;int _tab=0;String _category='all';String? _error;
 @override void initState(){super.initState();_load();}
 @override void dispose(){_search.dispose();super.dispose();}
 Future<void> _load() async{
  setState(()=>_loading=true);
  try{
   final r=await Future.wait<dynamic>([
    widget.client.from('marketplace_listings').select('id,organization_id,title,description,category,price,currency_code,unit,city,country_code,contact_phone,status,created_at').order('created_at',ascending:false).limit(150),
    widget.client.rpc('has_organization_permission',params:{'p_organization_id':widget.organizationId,'p_permission':'marketplace.manage'}),
    widget.client.from('marketplace_inquiries').select('id,message,status,response_body,created_at,buyer_user_id,listing_id,marketplace_listings(title)').eq('seller_organization_id',widget.organizationId).order('created_at',ascending:false).limit(50),
    widget.client.from('marketplace_inquiries').select('id,message,status,response_body,created_at,buyer_user_id,listing_id,marketplace_listings(title)').eq('buyer_user_id',widget.client.auth.currentUser!.id).order('created_at',ascending:false).limit(50),
   ]);
   if(!mounted)return;
   setState((){
    _listings=(r[0] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
    _canManage=r[1]==true;
    final combined=[...(r[2] as List),...(r[3] as List)];
    final seen=<String>{};
    _inquiries=combined.map((x)=>Map<String,dynamic>.from(x)).where((x)=>seen.add(x['id'] as String)).toList();
    _error=null;
   });
  }catch(_){if(mounted)setState(()=>_error='Les annonces du marché BTP ne peuvent pas être chargées.');}
  finally{if(mounted)setState(()=>_loading=false);}
 }
 List<Map<String,dynamic>> get _filtered=>_listings.where((l){
  final q=_search.text.trim().toLowerCase();
  final searchable=l['title'].toString()+' '+l['description'].toString()+' '+(l['city']??'').toString();
  final matches=q.isEmpty||searchable.toLowerCase().contains(q);
  return matches&&(_category=='all'||l['category']==_category);
 }).toList();
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Marché BTP'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
 floatingActionButton:_canManage&&_tab==0?FloatingActionButton.extended(onPressed:_busy?null:_newListing,icon:const Icon(Icons.add),label:const Text('Publier une annonce')):null,
 body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_Message(_error!,_load):RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(18),children:[
  Text('Fournisseurs, matériaux, équipements et services BTP.',style:Theme.of(context).textTheme.bodyLarge),
  const SizedBox(height:14),SegmentedButton<int>(segments:const [ButtonSegment(value:0,label:Text('Annonces')),ButtonSegment(value:1,label:Text('Mes demandes'))],selected:{_tab},onSelectionChanged:(s)=>setState(()=>_tab=s.first)),
  if(_tab==1)...[
   const SizedBox(height:14),
   if(_inquiries.isEmpty)const _Message('Aucune demande reçue ou envoyée.')
   else ..._inquiries.map(_inquiryCard),
  ] else ...[
  const SizedBox(height:14),TextField(controller:_search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Rechercher une offre, un fournisseur…',border:OutlineInputBorder())),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:_category,decoration:const InputDecoration(labelText:'Catégorie'),items:const [
   DropdownMenuItem(value:'all',child:Text('Toutes les catégories')),
   DropdownMenuItem(value:'materials',child:Text('Matériaux')),
   DropdownMenuItem(value:'equipment',child:Text('Équipements')),
   DropdownMenuItem(value:'services',child:Text('Services')),
   DropdownMenuItem(value:'professionals',child:Text('Professionnels')),
  ],onChanged:(v)=>setState(()=>_category=v??'all')),
  const SizedBox(height:16),
  if(_filtered.isEmpty)const _Message('Aucune annonce ne correspond à votre recherche.')
  else ..._filtered.map(_listingCard),
  ],
 ])));
 Widget _listingCard(Map<String,dynamic> l){
  final own=l['organization_id']==widget.organizationId;final category=switch(l['category']){'materials'=>'Matériaux','equipment'=>'Équipements','services'=>'Services','professionals'=>'Professionnels',_=>'BTP'};
  final price=l['price'] as num?;
  return Card(margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:Text(l['title'].toString(),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),if(own)const Chip(label:Text('Votre annonce'))]),
   Text(category,style:Theme.of(context).textTheme.labelMedium),
   const SizedBox(height:8),Text(l['description'].toString()),
   const SizedBox(height:8),Row(children:[
    Expanded(child:Text(price==null?'Prix sur demande':price.toStringAsFixed(0)+' '+l['currency_code'].toString()+(l['unit']==null?'':' / '+l['unit'].toString()),style:const TextStyle(fontWeight:FontWeight.w800))),
    if((l['city']??'').toString().isNotEmpty)Text(l['city'].toString()+' · '+(l['country_code']??'CM').toString()),
   ]),
   if(!own&&l['contact_phone']!=null)Text('Contact : '+l['contact_phone'].toString()),
   if(!own)Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:_busy?null:()=>_inquire(l),icon:const Icon(Icons.mail_outline),label:const Text('Contacter le vendeur'))),
   if(own&&_canManage&&l['status']=='draft')Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:_busy?null:()=>_publish(l),icon:const Icon(Icons.publish_outlined),label:const Text('Publier'))),
  ])));
 }
 Widget _inquiryCard(Map<String,dynamic> inquiry){
  final listing=inquiry['marketplace_listings'] as Map?;
  final isSeller=inquiry['buyer_user_id']!=widget.client.auth.currentUser!.id;
  return Card(margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(listing?['title']?.toString()??'Annonce',style:const TextStyle(fontWeight:FontWeight.w800)),
   const SizedBox(height:6),Text(inquiry['message'].toString()),
   if(inquiry['response_body']!=null)...[const Divider(height:20),const Text('Réponse du vendeur',style:TextStyle(fontWeight:FontWeight.w700)),Text(inquiry['response_body'].toString())],
   if(isSeller&&_canManage&&inquiry['status']=='open')Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:_busy?null:()=>_respond(inquiry),icon:const Icon(Icons.reply_outlined),label:const Text('Répondre'))),
  ])));
 }
 Future<void> _respond(Map<String,dynamic> inquiry) async{
  final controller=TextEditingController();
  final response=await showDialog<String>(context:context,builder:(context)=>AlertDialog(title:const Text('Répondre à la demande'),content:TextField(controller:controller,minLines:3,maxLines:5,decoration:const InputDecoration(labelText:'Réponse au client')),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(context,controller.text.trim()),child:const Text('Envoyer'))]));
  controller.dispose();if(response==null||response.trim().length<3)return;setState(()=>_busy=true);
  try{await widget.client.rpc('respond_marketplace_inquiry',params:{'p_inquiry_id':inquiry['id'],'p_response':response});if(mounted)RenovaFeedback.show(context,message:'Votre réponse a été envoyée au demandeur.',kind:FeedbackKind.success);await _load();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'La réponse n’a pas été enregistrée.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _newListing() async{
  final draft=await showDialog<_ListingDraft>(context:context,builder:(_)=>const _ListingDialog());
  if(draft==null)return;setState(()=>_busy=true);
  try{
   final id=_uuidV4();
   await widget.client.rpc('create_marketplace_listing',params:{
    'p_organization_id':widget.organizationId,'p_title':draft.title,'p_description':draft.description,
    'p_category':draft.category,'p_price':draft.price,'p_currency_code':'XAF','p_unit':draft.unit,
    'p_city':draft.city,'p_country_code':'CM','p_contact_phone':draft.phone,'p_listing_id':id,
   });
   await widget.client.rpc('set_marketplace_listing_status',params:{'p_listing_id':id,'p_status':'published'});
   if(mounted)RenovaFeedback.show(context,message:'Votre annonce est publiée sur le marché BTP.',kind:FeedbackKind.success);
   await _load();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'L’annonce n’a pas été publiée. Vérifiez vos droits et les informations saisies.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _publish(Map<String,dynamic> listing) async{
  setState(()=>_busy=true);
  try{await widget.client.rpc('set_marketplace_listing_status',params:{'p_listing_id':listing['id'],'p_status':'published'});if(mounted)RenovaFeedback.show(context,message:'L’annonce est maintenant visible par les membres RENOVA.',kind:FeedbackKind.success);await _load();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'L’annonce n’a pas pu être publiée.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _inquire(Map<String,dynamic> listing) async{
  final controller=TextEditingController();
  final message=await showDialog<String>(context:context,builder:(context)=>AlertDialog(title:const Text('Contacter le vendeur'),content:TextField(controller:controller,minLines:3,maxLines:5,decoration:const InputDecoration(labelText:'Votre demande',hintText:'Précisez le produit, la quantité ou le service recherché.')),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(context,controller.text.trim()),child:const Text('Envoyer'))]));
  controller.dispose();if(message==null||message.length<5)return;setState(()=>_busy=true);
  try{await widget.client.rpc('create_marketplace_inquiry',params:{'p_listing_id':listing['id'],'p_message':message,'p_buyer_organization_id':widget.organizationId,'p_inquiry_id':_uuidV4()});if(mounted)RenovaFeedback.show(context,message:'Votre demande a été transmise au vendeur.',kind:FeedbackKind.success);}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Votre demande n’a pas été transmise. Vérifiez que cette annonce appartient à une autre organisation.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 String _uuidV4(){final r=Random.secure();final b=List<int>.generate(16,(_)=>r.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return h.substring(0,8)+'-'+h.substring(8,12)+'-'+h.substring(12,16)+'-'+h.substring(16,20)+'-'+h.substring(20);}
}
class _ListingDraft{const _ListingDraft(this.title,this.description,this.category,this.price,this.unit,this.city,this.phone);final String title,description,category,unit,city,phone;final num? price;}
class _ListingDialog extends StatefulWidget{const _ListingDialog();@override State<_ListingDialog> createState()=>_ListingDialogState();}
class _ListingDialogState extends State<_ListingDialog>{
 final _form=GlobalKey<FormState>();final _title=TextEditingController(),_description=TextEditingController(),_price=TextEditingController(),_unit=TextEditingController(),_city=TextEditingController(),_phone=TextEditingController();String _category='materials';
 @override void dispose(){for(final c in [_title,_description,_price,_unit,_city,_phone]){c.dispose();}super.dispose();}
 @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvelle annonce'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Titre'), validator: (v) => v == null || v.trim().length < 3 ? 'Titre obligatoire.' : null),
              TextFormField(controller: _description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description'), validator: (v) => v == null || v.trim().length < 10 ? 'Description trop courte.' : null),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Catégorie'),
                items: const [
                  DropdownMenuItem(value: 'materials', child: Text('Matériaux')),
                  DropdownMenuItem(value: 'equipment', child: Text('Équipements')),
                  DropdownMenuItem(value: 'services', child: Text('Services')),
                  DropdownMenuItem(value: 'professionals', child: Text('Professionnels')),
                ],
                onChanged: (v) => setState(() => _category = v!),
              ),
              TextFormField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Prix en FCFA (facultatif)'), validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final n = num.tryParse(v.replaceAll(',', '.'));
                return n == null || !n.isFinite || n < 0 ? 'Prix invalide.' : null;
              }),
              TextFormField(controller: _unit, decoration: const InputDecoration(labelText: 'Unité (facultatif)')),
              TextFormField(controller: _city, decoration: const InputDecoration(labelText: 'Ville')),
              TextFormField(controller: _phone, decoration: const InputDecoration(labelText: 'Téléphone de contact')),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, _ListingDraft(
              _title.text.trim(), _description.text.trim(), _category,
              _price.text.trim().isEmpty ? null : num.parse(_price.text.replaceAll(',', '.')),
              _unit.text.trim(), _city.text.trim(), _phone.text.trim(),
            ));
          },
          child: const Text('Publier'),
        ),
      ],
    );
  }
}
class _Message extends StatelessWidget{const _Message(this.message,[this.retry]);final String message;final VoidCallback? retry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),if(retry!=null)TextButton(onPressed:retry,child:const Text('Réessayer'))]));}
