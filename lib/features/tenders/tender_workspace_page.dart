import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';
import 'tender_pdf_service.dart';

class TenderWorkspacePage extends StatefulWidget {
  const TenderWorkspacePage({super.key, required this.client});
  final SupabaseClient client;
  @override State<TenderWorkspacePage> createState() => _TenderWorkspacePageState();
}
class _TenderWorkspacePageState extends State<TenderWorkspacePage> {
  late final WorkspaceRepository _repo = WorkspaceRepository(widget.client);
  List<OrganizationSummary> _orgs = [];
  OrganizationSummary? _org;
  List<Map<String,dynamic>> _rows = [];
  bool _loading = true, _busy = false;
  String? _error;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { _loading=true; _error=null; });
    try {
      _orgs=await _repo.organizations();
      _org ??= _orgs.isEmpty ? null : _orgs.first;
      if (_org != null) {
        final rows=await widget.client.from('tenders').select()
          .eq('organization_id',_org!.id).order('created_at',ascending:false);
        _rows=rows.map((r)=>Map<String,dynamic>.from(r)).toList();
      } else { _rows=[]; }
    } catch(e) { _error=e.toString(); }
    if(mounted)setState(()=>_loading=false);
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Appels d’offres et soumissions'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
    floatingActionButton:_org==null?null:FloatingActionButton.extended(onPressed:_busy?null:_create,icon:const Icon(Icons.add),label:const Text('Nouveau dossier')),
    body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Text('Chargement impossible : '+_error!)):
    _orgs.isEmpty?const Center(child:Text('Créez ou rejoignez une organisation pour commencer.')):
    RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(16),children:[
      DropdownButtonFormField<String>(value:_org!.id,decoration:const InputDecoration(labelText:'Organisation active',border:OutlineInputBorder()),items:_orgs.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{if(id==null)return;setState(()=>_org=_orgs.firstWhere((o)=>o.id==id));await _load();}),
      const SizedBox(height:14),
      const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Préparez votre offre technique et financière : lots de travaux, quantités, prix unitaires, frais, imprévus, marge et durée. Suivez ensuite la décision du client.'))),
      if(_rows.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Text('Aucun dossier de soumission pour le moment.',textAlign:TextAlign.center)),
      ..._rows.map(_card),
    ])),
  );
  Widget _card(Map<String,dynamic> row) {
    final status=row['status'].toString();
    final label={'draft':'Brouillon','submitted':'Soumis','won':'Marché gagné','lost':'Non retenu','cancelled':'Annulé'}[status]??status;
    return Card(margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(row['title'].toString(),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16)),
      Text(row['reference'].toString()+' · '+row['client_name'].toString()),
      Text('Offre : '+(row['proposed_total'] as num).toStringAsFixed(0)+' FCFA',style:const TextStyle(fontWeight:FontWeight.bold)),
      Text('Statut : '+label),
      Wrap(children:[
        TextButton.icon(onPressed:()=>_items(row),icon:const Icon(Icons.list_alt),label:const Text('Voir DQE')),
        TextButton.icon(onPressed:()=>_pdf(row),icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Dossier PDF')),
        TextButton.icon(onPressed:()=>_documents(row),icon:const Icon(Icons.attach_file),label:const Text('Pièces jointes')),
        if(status=='draft')TextButton.icon(onPressed:()=>_status(row,'submitted'),icon:const Icon(Icons.send),label:const Text('Soumis')),
        if(status=='submitted')TextButton.icon(onPressed:()=>_status(row,'won'),icon:const Icon(Icons.emoji_events),label:const Text('Gagné')),
        if(status=='submitted')TextButton.icon(onPressed:()=>_status(row,'lost'),icon:const Icon(Icons.cancel),label:const Text('Non retenu')),
      ]),
    ])));
  }
  Future<void> _create() async {
    final draft=await showDialog<_Draft>(context:context,builder:(_)=>const _TenderDialog());
    if(draft==null||!mounted)return;
    setState(()=>_busy=true);
    String? tenderId;
    try {
      tenderId=_uuid();
      final direct=draft.items.fold<num>(0,(s,i)=>s+i.qty*i.price);
      final total=direct+draft.overhead+draft.contingency+draft.margin;
      await widget.client.from('tenders').insert({
        'id':tenderId,'organization_id':_org!.id,'created_by':widget.client.auth.currentUser!.id,
        'reference':'AO-'+DateTime.now().microsecondsSinceEpoch.toString(),'title':draft.title,
        'client_name':draft.client,'project_location':draft.location,'description':draft.description,
        'technical_methodology':draft.method,'payment_terms':draft.terms,'estimated_duration_days':draft.days,
        'submission_deadline':draft.deadline,'currency_code':'XAF','direct_cost':direct,
        'overhead_amount':draft.overhead,'contingency_amount':draft.contingency,'profit_amount':draft.margin,'proposed_total':total,
      });
      for(var i=0;i<draft.items.length;i++){
        final x=draft.items[i];
        await widget.client.from('tender_items').insert({'tender_id':tenderId,'lot_name':x.lot,'position':i,'description':x.desc,'unit':x.unit,'quantity':x.qty,'unit_price':x.price,'cost_type':x.type});
      }
      if(!mounted)return;
      RenovaFeedback.show(context,message:'Dossier de soumission enregistré en brouillon.',kind:FeedbackKind.success);
      await _load();
    } catch(e) {
      if(tenderId!=null){try{await widget.client.from('tenders').delete().eq('id',tenderId);}catch(_){}}
      if(mounted)RenovaFeedback.show(context,message:'Enregistrement impossible : '+e.toString(),kind:FeedbackKind.error);
    } finally {if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _pdf(Map<String,dynamic> tender) async {
    try {
      final organization = await widget.client.from('organizations').select('name,city,address').eq('id',_org!.id).single();
      final rows = await widget.client.from('tender_items').select().eq('tender_id',tender['id']).order('position');
      if (!mounted) return;
      await TenderPdfService.printTender(
        organization: Map<String,dynamic>.from(organization),
        tender: tender,
        items: rows.map((r)=>Map<String,dynamic>.from(r)).toList(),
      );
    } catch(e) {
      if(mounted)RenovaFeedback.show(context,message:'Le dossier PDF n’a pas pu être généré : $e',kind:FeedbackKind.error);
    }
  }

  Future<void> _documents(Map<String,dynamic> tender) async {
    try {
      final rows=await widget.client.from('tender_documents').select().eq('tender_id',tender['id']).order('created_at',ascending:false);
      if(!mounted)return;
      await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Pièces du dossier'),
        content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          TextButton.icon(onPressed:()async{Navigator.pop(ctx);await _uploadDocument(tender);},icon:const Icon(Icons.upload_file),label:const Text('Ajouter un plan ou document')),
          if(rows.isEmpty)const Text('Aucune pièce jointe.'),
          ...rows.map((row)=>ListTile(
            leading:const Icon(Icons.description_outlined),title:Text(row['title'].toString()),
            subtitle:Text(row['category'].toString()),trailing:const Icon(Icons.open_in_new),
            onTap:()async{
              final url=await widget.client.storage.from('renova-tender-documents').createSignedUrl(row['storage_path'] as String,900);
              await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication);
            },
          )),
        ]))),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Fermer'))],
      ));
    } catch(e) {
      if(mounted)RenovaFeedback.show(context,message:'Les pièces jointes ne sont pas accessibles : $e',kind:FeedbackKind.error);
    }
  }

  Future<void> _uploadDocument(Map<String,dynamic> tender) async {
    final picked=await FilePicker.platform.pickFiles(
      type:FileType.custom,allowedExtensions:const ['pdf','png','jpg','jpeg','webp','doc','docx','xls','xlsx'],withData:true,
    );
    if(picked==null||picked.files.isEmpty)return;
    final file=picked.files.single;
    if(file.bytes==null||file.bytes!.isEmpty||file.bytes!.length>50*1024*1024){
      if(mounted)RenovaFeedback.show(context,message:'Fichier illisible ou supérieur à 50 Mo.',kind:FeedbackKind.warning);
      return;
    }
    final ext=file.extension?.toLowerCase()??'bin';
    final mime=switch(ext){
      'pdf'=>'application/pdf','png'=>'image/png','jpg'||'jpeg'=>'image/jpeg','webp'=>'image/webp',
      'doc'=>'application/msword','docx'=>'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls'=>'application/vnd.ms-excel','xlsx'=>'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',_=>'application/octet-stream',
    };
    final safe=file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'),'_');
    final storagePath=_org!.id+'/'+tender['id'].toString()+'/'+DateTime.now().microsecondsSinceEpoch.toString()+'_'+safe;
    try{
      await widget.client.storage.from('renova-tender-documents').uploadBinary(storagePath,file.bytes!,fileOptions:FileOptions(contentType:mime,upsert:false));
      try{
        await widget.client.from('tender_documents').insert({
          'tender_id':tender['id'],'storage_path':storagePath,'title':file.name,
          'category':['jpg','jpeg','png','webp'].contains(ext)?'photo':ext=='pdf'?'plan':'technical',
          'mime_type':mime,'file_size':file.bytes!.length,'uploaded_by':widget.client.auth.currentUser!.id,
        });
      }catch(_){
        await widget.client.storage.from('renova-tender-documents').remove([storagePath]);
        rethrow;
      }
      if(mounted)RenovaFeedback.show(context,message:'La pièce a été ajoutée au dossier.',kind:FeedbackKind.success);
    }catch(e){
      if(mounted)RenovaFeedback.show(context,message:'La pièce n’a pas pu être ajoutée : $e',kind:FeedbackKind.error);
    }
  }

  Future<void> _items(Map<String,dynamic> row) async {
    try {
      final data = await widget.client.from('tender_items').select()
          .eq('tender_id', row['id']).order('position');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('DQE · ' + row['reference'].toString()),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: data.map<Widget>((item) {
                  return ListTile(
                    title: Text(item['lot_name'].toString() + ' · ' + item['description'].toString()),
                    subtitle: Text(item['quantity'].toString() + ' ' + item['unit'].toString() + ' × ' + item['unit_price'].toString() + ' FCFA'),
                  );
                }).toList(),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
          ],
        ),
      );
    } catch (e) {
      if (mounted) RenovaFeedback.show(context, message: 'DQE indisponible : ' + e.toString(), kind: FeedbackKind.error);
    }
  }

  Future<void> _status(Map<String,dynamic> row,String status) async {
    setState(()=>_busy=true);
    try {
      await widget.client.rpc('update_tender_status',params:{'p_tender_id':row['id'],'p_status':status,'p_decision_notes':null});
      if(mounted)RenovaFeedback.show(context,message:'Décision du marché enregistrée.',kind:FeedbackKind.success);
      await _load();
    }catch(e){if(mounted)RenovaFeedback.show(context,message:'Mise à jour impossible : '+e.toString(),kind:FeedbackKind.error);}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  String _uuid(){final n=DateTime.now().microsecondsSinceEpoch.toRadixString(16).padLeft(16,'0');return n.substring(0,8)+'-'+n.substring(8,12)+'-4'+n.substring(12,15)+'-a000-000000000000';}
}
class _Item {const _Item(this.lot,this.desc,this.unit,this.qty,this.price,this.type);final String lot,desc,unit,type;final num qty,price;}
class _Draft {const _Draft(this.title,this.client,this.location,this.description,this.method,this.terms,this.days,this.deadline,this.overhead,this.contingency,this.margin,this.items);final String title,client,location,description,method,terms;final int? days;final String? deadline;final num overhead,contingency,margin;final List<_Item> items;}
class _TenderDialog extends StatefulWidget {const _TenderDialog();@override State<_TenderDialog> createState()=>_TenderDialogState();}
class _TenderDialogState extends State<_TenderDialog>{
 final _form=GlobalKey<FormState>();
 final _c=[for(var i=0;i<11;i++)TextEditingController()];
 final _items=<_Item>[];String? _deadline;
 @override void dispose(){for(final x in _c){x.dispose();}super.dispose();}
 num _num(int i)=>num.tryParse(_c[i].text.replaceAll(' ','').replaceAll(',','.'))??0;
 Widget _field(int i,String label,{bool required=true,bool numeric=false,int lines=1})=>Padding(padding:const EdgeInsets.only(bottom:9),child:TextFormField(controller:_c[i],maxLines:lines,keyboardType:numeric?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,decoration:InputDecoration(labelText:label),validator:(v){if(required&&(v==null||v.trim().isEmpty))return 'Champ obligatoire';if(numeric&&v!=null&&v.trim().isNotEmpty&&num.tryParse(v.replaceAll(',','.'))==null)return 'Nombre invalide';return null;}));
 Future<void> _add() async {
  final a=TextEditingController(text:'Travaux');
  final b=TextEditingController();
  final u=TextEditingController(text:'m²');
  final q=TextEditingController(text:'1');
  final p=TextEditingController();
  String type='materials';
  final result=await showDialog<_Item>(context:context,builder:(ctx)=>StatefulBuilder(
    builder:(ctx,setD)=>AlertDialog(
      title:const Text('Poste du DQE'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:a,decoration:const InputDecoration(labelText:'Lot / phase')),
        TextField(controller:b,decoration:const InputDecoration(labelText:'Désignation')),
        TextField(controller:u,decoration:const InputDecoration(labelText:'Unité')),
        TextField(controller:q,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Quantité')),
        TextField(controller:p,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Prix unitaire FCFA')),
        DropdownButtonFormField<String>(
          value:type,
          items:const [
            DropdownMenuItem(value:'materials',child:Text('Matériaux')),
            DropdownMenuItem(value:'labor',child:Text('Main-d’œuvre')),
            DropdownMenuItem(value:'equipment',child:Text('Équipement')),
            DropdownMenuItem(value:'transport',child:Text('Transport')),
            DropdownMenuItem(value:'other',child:Text('Autre')),
          ],
          onChanged:(v)=>setD(()=>type=v??'materials'),
        ),
      ])),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),
        FilledButton(
          onPressed:(){
            final qty=num.tryParse(q.text.replaceAll(',','.'));
            final price=num.tryParse(p.text.replaceAll(',','.'));
            if(b.text.trim().isEmpty||qty==null||qty<=0||price==null||price<0||a.text.trim().isEmpty||u.text.trim().isEmpty)return;
            Navigator.pop(ctx,_Item(a.text.trim(),b.text.trim(),u.text.trim(),qty,price,type));
          },
          child:const Text('Ajouter'),
        ),
      ],
    ),
  ));
  a.dispose(); b.dispose(); u.dispose(); q.dispose(); p.dispose();
  if(result!=null)setState(()=>_items.add(result));
 }

 @override
 Widget build(BuildContext context) {
  final direct = _items.fold<num>(0, (sum, item) => sum + item.qty * item.price);
  final total = direct + _num(7) + _num(8) + _num(9);
  return AlertDialog(
   title: const Text('Nouveau dossier de soumission'),
   content: SizedBox(
    width: 500,
    child: SingleChildScrollView(
     child: Form(
      key: _form,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
       _field(0, 'Intitulé du marché'),
       _field(1, 'Client / maître d’ouvrage'),
       _field(2, 'Lieu', required: false),
       _field(3, 'Description des travaux', required: false, lines: 3),
       _field(4, 'Méthodologie technique', required: false, lines: 3),
       _field(5, 'Conditions de paiement', required: false, lines: 2),
       _field(6, 'Durée estimée en jours', required: false, numeric: true),
       ListTile(
        title: const Text('Date limite'),
        subtitle: Text(_deadline ?? 'Non définie'),
        trailing: IconButton(
         icon: const Icon(Icons.calendar_month),
         onPressed: () async {
          final date = await showDatePicker(
           context: context,
           initialDate: DateTime.now(),
           firstDate: DateTime.now(),
           lastDate: DateTime.now().add(const Duration(days: 3650)),
          );
          if (date != null) setState(() => _deadline = date.toIso8601String().substring(0, 10));
         },
        ),
       ),
       Row(children: [
        const Expanded(child: Text('Décomposition du prix (DQE)', style: TextStyle(fontWeight: FontWeight.bold))),
        IconButton(onPressed: _add, icon: const Icon(Icons.add_circle_outline)),
       ]),
       if (_items.isEmpty) const Text('Ajoutez les postes de travaux.'),
       ..._items.map((item) => ListTile(
        title: Text(item.lot + ' · ' + item.desc),
        subtitle: Text(item.qty.toString() + ' ' + item.unit + ' × ' + item.price.toString() + ' FCFA'),
        trailing: IconButton(
         icon: const Icon(Icons.delete_outline),
         onPressed: () => setState(() => _items.remove(item)),
        ),
       )),
       _field(7, 'Frais généraux FCFA', numeric: true, required: false),
       _field(8, 'Imprévus FCFA', numeric: true, required: false),
       _field(9, 'Marge bénéficiaire FCFA', numeric: true, required: false),
       Text('Total : ' + total.toStringAsFixed(0) + ' FCFA',
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
      ]),
     ),
    ),
   ),
   actions: [
    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
    FilledButton(
     onPressed: () {
      if (!_form.currentState!.validate()) return;
      if (_items.isEmpty) {
       RenovaFeedback.show(context, message: 'Ajoutez au moins un poste au DQE.', kind: FeedbackKind.warning);
       return;
      }
      Navigator.pop(context, _Draft(
       _c[0].text.trim(), _c[1].text.trim(), _c[2].text.trim(),
       _c[3].text.trim(), _c[4].text.trim(), _c[5].text.trim(),
       int.tryParse(_c[6].text), _deadline, _num(7), _num(8), _num(9), List.of(_items),
      ));
     },
     child: const Text('Enregistrer'),
    ),
   ],
  );
 }

}
