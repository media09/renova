import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';
import '../sales/sales_workspace_page.dart';
import 'takeoff_engine.dart';
import 'plan_measurement_page.dart';

class QuantityWorkspacePage extends StatefulWidget {
  const QuantityWorkspacePage({super.key, required this.client});
  final SupabaseClient client;
  @override State<QuantityWorkspacePage> createState() => _QuantityWorkspacePageState();
}
class _QuantityWorkspacePageState extends State<QuantityWorkspacePage> {
  late final WorkspaceRepository _workspace = WorkspaceRepository(widget.client);
  List<OrganizationSummary> _organizations = [];
  OrganizationSummary? _organization;
  List<Map<String,dynamic>> _projects = [], _documents = [], _sessions = [], _items = [], _measurements = [], _requirements = [], _catalogue = [];
  Map<String,dynamic>? _session;
  bool _loading = true, _saving = false;
  String? _error;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      _organizations = await _workspace.organizations();
      _organization ??= _organizations.isEmpty ? null : _organizations.first;
      final org = _organization;
      if (org == null) {
        _sessions = []; _projects = []; _documents = []; _catalogue = [];
      } else {
        final results = await Future.wait<dynamic>([
          widget.client.from('takeoff_sessions').select('id,title,description,status,project_id,plan_document_id,created_at,updated_at').eq('organization_id',org.id).order('updated_at',ascending:false).limit(100),
          widget.client.from('projects').select('id,name,status').eq('organization_id',org.id).order('created_at',ascending:false).limit(200),
          widget.client.from('documents').select('id,title,storage_path,mime_type,site_id').eq('organization_id',org.id).eq('mime_type','application/pdf').order('created_at',ascending:false).limit(200),
        ]);
        _sessions = (results[0] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
        _projects = (results[1] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
        _documents = (results[2] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
        try {
          final rows = await widget.client.from('materials').select('id,name,unit,default_unit_price,currency_code').eq('organization_id',org.id).eq('is_active',true).eq('currency_code','XAF').limit(500);
          _catalogue = rows.map((e)=>Map<String,dynamic>.from(e)).toList();
        } catch (_) { _catalogue = []; }
      }
      if (_session != null && !_sessions.any((s)=>s['id']==_session!['id'])) _session = null;
      if (_session != null) await _loadSession();
    } catch (_) {
      _error = 'Les dossiers de métré ne sont pas accessibles. Vérifiez votre connexion et vos permissions de gestion de projets.';
    } finally { if (mounted) setState(()=>_loading=false); }
  }

  Future<void> _loadSession() async {
    final org=_organization, session=_session;
    if(org==null||session==null)return;
    final results=await Future.wait<dynamic>([
      widget.client.from('takeoff_items').select('*').eq('session_id',session['id']).eq('organization_id',org.id).order('position'),
      widget.client.from('takeoff_measurements').select('*').eq('session_id',session['id']).eq('organization_id',org.id).order('created_at',ascending:false),
      widget.client.from('takeoff_material_requirements').select('*').eq('session_id',session['id']).eq('organization_id',org.id).order('material_name'),
    ]);
    if(!mounted)return;
    setState((){
      _items=(results[0] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
      _measurements=(results[1] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
      _requirements=(results[2] as List).map((e)=>Map<String,dynamic>.from(e)).toList();
    });
  }

  Future<void> _createSession() async {
    final org=_organization;if(org==null)return;
    final title=TextEditingController(), description=TextEditingController();
    String? projectId, documentId;
    final ok=await showDialog<bool>(context:context,builder:(dialogContext)=>StatefulBuilder(builder:(context,setDialogState)=>AlertDialog(
      title:const Text('Nouveau dossier de métré'),
      content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:title,autofocus:true,decoration:const InputDecoration(labelText:'Nom du dossier',hintText:'Maison R+1 — Gros œuvre')),
        const SizedBox(height:12),
        TextField(controller:description,maxLines:2,decoration:const InputDecoration(labelText:'Description (facultatif)')),
        const SizedBox(height:12),
        DropdownButtonFormField<String>(value:projectId,isExpanded:true,decoration:const InputDecoration(labelText:'Projet associé (facultatif)'),items:_projects.map((p)=>DropdownMenuItem(value:p['id'].toString(),child:Text(p['name'].toString(),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setDialogState(()=>projectId=v)),
        const SizedBox(height:12),
        DropdownButtonFormField<String>(value:documentId,isExpanded:true,decoration:const InputDecoration(labelText:'Plan PDF de référence (facultatif)'),items:_documents.map((d)=>DropdownMenuItem(value:d['id'].toString(),child:Text(d['title'].toString(),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setDialogState(()=>documentId=v)),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(dialogContext,title.text.trim().length>=2),child:const Text('Créer'))],
    )));
    if(ok!=true)return;
    setState(()=>_saving=true);
    try{
      final row=await widget.client.from('takeoff_sessions').insert({
        'organization_id':org.id,'project_id':projectId,'plan_document_id':documentId,
        'title':title.text.trim(),'description':description.text.trim().isEmpty?null:description.text.trim(),
        'created_by':widget.client.auth.currentUser!.id,'currency_code':'XAF',
      }).select().single();
      _session=Map<String,dynamic>.from(row);
      await _load();
      if(mounted)setState(()=>_session=Map<String,dynamic>.from(row));
      await _loadSession();
    }catch(_){
      if(mounted)RenovaFeedback.show(context,message:'Le dossier n’a pas pu être créé. Vérifiez votre permission projects.manage.',kind:FeedbackKind.error);
    }finally{if(mounted)setState(()=>_saving=false);}
    title.dispose();description.dispose();
  }

  Map<String,dynamic>? _findMaterial(String name){
    final needle=name.toLowerCase();
    for(final row in _catalogue){
      final candidate=row['name'].toString().toLowerCase();
      if((needle.contains('ciment')&&candidate.contains('ciment'))||(needle.contains('sable')&&candidate.contains('sable'))||(needle.contains('gravier')&&candidate.contains('gravier'))||(needle.contains('bloc')&&candidate.contains('bloc'))||(needle.contains('carrelage')&&candidate.contains('carrelage'))||(needle.contains('peinture')&&candidate.contains('peinture')))return row;
    }
    return null;
  }

  Future<void> _addItem() async {
    final org=_organization, session=_session;if(org==null||session==null)return;
    final draft=await showDialog<_TakeoffItemDraft>(context:context,builder:(_)=>const _TakeoffItemDialog());
    if(draft==null)return;
    setState(()=>_saving=true);
    String? itemId;
    try{
      final calc=TakeoffEngine.calculate(category:draft.category,length:draft.length,width:draft.width,height:draft.height,count:draft.count,wastePercent:draft.waste,cementKgPerM3:draft.cement,sandM3PerM3:draft.sand,gravelM3PerM3:draft.gravel,blockPerM2:draft.blocks,openingAreaM2:draft.openings,barDiameterMm:draft.diameter);
      final item=await widget.client.from('takeoff_items').insert({
        'session_id':session['id'],'organization_id':org.id,'category':draft.category,'description':draft.description,
        'unit':calc.unit,'quantity':calc.quantity,'formula':calc.formula,'assumptions':calc.assumptions,
        'parameters':{'length_m':draft.length,'width_m':draft.width,'height_m':draft.height,'count':draft.count,'waste_percent':draft.waste,'cement_kg_per_m3':draft.cement,'sand_m3_per_m3':draft.sand,'gravel_m3_per_m3':draft.gravel,'blocks_per_m2':draft.blocks,'opening_area_m2':draft.openings,'bar_diameter_mm':draft.diameter},
        'position':_items.length,
      }).select().single();
      itemId=item['id'].toString();
      final materialRows=calc.materials.map((m){
        final match=_findMaterial(m.name);
        return <String,dynamic>{
          'session_id':session['id'],'item_id':itemId,'organization_id':org.id,
          'material_id':match?['id'],'material_name':match?['name']??m.name,
          'quantity':m.quantity,'unit':m.unit,'unit_price_snapshot':match?['default_unit_price']??0,
          'currency_code':'XAF','waste_percent':m.wastePercent,'calculation_basis':m.basis,
        };
      }).toList();
      if(materialRows.isNotEmpty)await widget.client.from('takeoff_material_requirements').insert(materialRows);
      await widget.client.from('takeoff_sessions').update({'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',session['id']);
      await _loadSession();
      if(mounted)RenovaFeedback.show(context,message:'Ouvrage ajouté au métré et besoins matériaux recalculés.',kind:FeedbackKind.success);
    }catch(error){
      if(itemId!=null){try{await widget.client.from('takeoff_items').delete().eq('id',itemId);}catch(_){}}
      if(mounted)RenovaFeedback.show(context,message:'Impossible d’ajouter cet ouvrage. Vérifiez les dimensions et vos droits. $error',kind:FeedbackKind.error);
    }finally{if(mounted)setState(()=>_saving=false);}
  }

  Future<void> _addMeasurement() async {
    final org=_organization,session=_session;if(org==null||session==null)return;
    final draft=await showDialog<_MeasurementDraft>(context:context,builder:(_)=>const _MeasurementDialog());
    if(draft==null)return;
    setState(()=>_saving=true);
    try{
      final ratio=draft.referencePixels>0?draft.referenceLength/draft.referencePixels:1.0;
      final exponent=draft.type=='area'?2:draft.type=='volume'?3:1;
      final actual=draft.rawValue*(draft.referencePixels>0?_pow(ratio,exponent):1);
      final unit=draft.referencePixels>0?(draft.type=='area'?'m²':draft.type=='volume'?'m³':'m'):draft.rawUnit;
      await widget.client.from('takeoff_measurements').insert({
        'session_id':session['id'],'organization_id':org.id,'sheet_label':draft.sheetLabel,'page_number':draft.pageNumber,
        'measurement_type':draft.type,'label':draft.label,'raw_value':actual,'unit':unit,
        'scale_reference_length_m':draft.referencePixels>0?draft.referenceLength:null,
        'scale_reference_pixels':draft.referencePixels>0?draft.referencePixels:null,
        'source':draft.referencePixels>0?'plan_assisted':'manual',
        'geometry':{'entered_value':draft.rawValue,'entered_unit':draft.rawUnit},
        'notes':draft.notes,'created_by':widget.client.auth.currentUser!.id,
      });
      await widget.client.from('takeoff_sessions').update({'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',session['id']);
      await _loadSession();
      if(mounted)RenovaFeedback.show(context,message:'Mesure enregistrée dans le dossier.',kind:FeedbackKind.success);
    }catch(_){if(mounted)RenovaFeedback.show(context,message:'La mesure n’a pas pu être enregistrée.',kind:FeedbackKind.error);}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  double _pow(double value,int n)=>n==2?value*value:n==3?value*value*value:value;

  Future<void> _openPlan() async {
    final session=_session;
    final organization=_organization;
    if(session==null||organization==null||session['plan_document_id']==null)return;
    final matches=_documents.where((d)=>d['id']==session['plan_document_id']);
    if(matches.isEmpty){RenovaFeedback.show(context,message:'Le plan associé n’est plus accessible dans vos documents.',kind:FeedbackKind.warning);return;}
    final doc=matches.first;
    try{
      await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
        builder: (_) => PlanMeasurementPage(
          client: widget.client,
          organizationId: organization.id,
          sessionId: session['id'].toString(),
          document: doc,
        ),
      ));
      await _loadSession();
    }catch(_){
      if(mounted)RenovaFeedback.show(context,message:'Le plan n’a pas pu être ouvert. Vérifiez vos droits sur le document.',kind:FeedbackKind.error);
    }
  }
  Future<void> _deleteItem(Map<String,dynamic> item) async {
    try{await widget.client.from('takeoff_items').delete().eq('id',item['id']);await _loadSession();}
    catch(_){if(mounted)RenovaFeedback.show(context,message:'Cet ouvrage n’a pas pu être supprimé.',kind:FeedbackKind.error);}
  }
  Future<void> _exportPdf() async {
    final session=_session;if(session==null)return;
    final doc=pw.Document();
    final totals=<String,double>{};
    for(final row in _requirements){
      final key=row['material_name'].toString()+' ('+row['unit'].toString()+')';
      final amount=(row['quantity'] as num).toDouble()*(1+(row['waste_percent'] as num).toDouble()/100);
      totals.update(key,(v)=>v+amount,ifAbsent:()=>amount);
    }
    doc.addPage(pw.MultiPage(build:(_)=>[
      pw.Header(level:0,child:pw.Text('RENOVA QUANTITÉ PRO')),
      pw.Text(session['title'].toString(),style:pw.TextStyle(fontSize:18,fontWeight:pw.FontWeight.bold)),
      pw.SizedBox(height:8),pw.Text('Dossier de métré • Devise : XAF • Généré le '+DateTime.now().toLocal().toString()),
      pw.SizedBox(height:18),pw.Header(level:1,child:pw.Text('Bordereau des ouvrages')),
      pw.TableHelper.fromTextArray(headers:['Ouvrage','Quantité','Unité','Formule'],data:_items.map((i)=>[i['description'],(i['quantity'] as num).toStringAsFixed(3),i['unit'],i['formula']??'—']).toList()),
      pw.SizedBox(height:18),pw.Header(level:1,child:pw.Text('Bilan consolidé des matériaux')),
      pw.TableHelper.fromTextArray(headers:['Matériau','Quantité avec pertes'],data:totals.entries.map((e)=>[e.key,e.value.toStringAsFixed(2)]).toList()),
      pw.SizedBox(height:18),pw.Text('Important : les dosages et rendements sont des hypothèses indicatives configurables, à vérifier selon les plans, les matériaux disponibles et les prescriptions du projet.',style:const pw.TextStyle(fontSize:9)),
    ]));
    await Printing.layoutPdf(onLayout:(_)async=>doc.save());
  }
  Future<void> _createQuotation() async {
    if(_items.isEmpty)return;
    final lines=_items.map((item)=><String,dynamic>{
      'description':item['description'].toString()+'\\nMétré RENOVA : '+(item['formula']??'Calcul géométrique').toString()+'\\nHypothèse : '+(item['assumptions']??'À valider').toString(),
      'unit':item['unit'],'quantity':item['quantity'],'unit_price':0,'discount_percent':0,
    }).toList();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>SalesWorkspacePage(client:widget.client,initialLines:lines)));
  }

  @override Widget build(BuildContext context){
    final session=_session;
    return Scaffold(
      appBar:AppBar(title:const Text('RENOVA QUANTITÉ PRO'),actions:[
        IconButton(tooltip:'Actualiser',onPressed:_loading?null:_load,icon:const Icon(Icons.refresh)),
        if(session!=null)IconButton(tooltip:'Exporter le rapport PDF',onPressed:_exportPdf,icon:const Icon(Icons.picture_as_pdf_outlined)),
      ]),
      floatingActionButton:_organization!=null&&session!=null?FloatingActionButton.extended(onPressed:_saving?null:_addItem,icon:const Icon(Icons.add),label:const Text('Ajouter un ouvrage')):null,
      body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_StateMessage(message:_error!,action:_load):_organizations.isEmpty?const _StateMessage(message:'Créez ou rejoignez une organisation professionnelle pour utiliser le métré.'):session==null?_sessionList():_sessionDetail(session),
    );
  }
  Widget _sessionList()=>RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(18),children:[
    Text('MÉTRÉ ET ESTIMATION',style:Theme.of(context).textTheme.labelLarge?.copyWith(color:Theme.of(context).colorScheme.primary,letterSpacing:1.3,fontWeight:FontWeight.w800)),
    const SizedBox(height:8),Text('Des dimensions au bilan matériaux',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
    const SizedBox(height:8),const Text('Centralisez les ouvrages, les mesures de plans, les hypothèses de dosage et les quantités nécessaires avant de préparer votre devis.'),
    const SizedBox(height:18),
    DropdownButtonFormField<String>(value:_organization?.id,isExpanded:true,decoration:const InputDecoration(labelText:'Organisation',prefixIcon:Icon(Icons.business_outlined),border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState((){_organization=_organizations.firstWhere((o)=>o.id==id);_session=null;});await _load();}),
    const SizedBox(height:18),
    Row(children:[Expanded(child:Text('Mes dossiers de métré',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),FilledButton.icon(onPressed:_saving?null:_createSession,icon:const Icon(Icons.add),label:const Text('Nouveau'))]),
    const SizedBox(height:12),
    if(_sessions.isEmpty)const _StateMessage(message:'Aucun dossier pour le moment. Créez un dossier, associez un plan PDF puis ajoutez vos ouvrages.'),
    ..._sessions.map((s)=>Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.straighten_rounded)),title:Text(s['title'].toString(),maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(s['status'].toString()+' • Modifié '+s['updated_at'].toString().substring(0,10)),trailing:const Icon(Icons.chevron_right),onTap:()async{setState((){_session=s;_loading=true;});await _loadSession();if(mounted)setState(()=>_loading=false);}))),
    const SizedBox(height:24),const _InfoCard(),
  ]));

  Widget _sessionDetail(Map<String,dynamic> session){
    final totals=<String,double>{};
    for(final row in _requirements){
      final key=row['material_name'].toString()+'|||'+row['unit'].toString();
      final qty=(row['quantity'] as num).toDouble()*(1+(row['waste_percent'] as num).toDouble()/100);
      totals.update(key,(v)=>v+qty,ifAbsent:()=>qty);
    }
    final planLinked=session['plan_document_id']!=null;
    final projectName=_projects.where((p)=>p['id']==session['project_id']).map((p)=>p['name']).firstOrNull?.toString();
    final planName=_documents.where((d)=>d['id']==session['plan_document_id']).map((d)=>d['title']).firstOrNull?.toString();
    return RefreshIndicator(onRefresh:_loadSession,child:ListView(padding:const EdgeInsets.all(18),children:[
      Row(children:[IconButton(onPressed:()=>setState(()=>_session=null),icon:const Icon(Icons.arrow_back)),Expanded(child:Text(session['title'].toString(),style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),PopupMenuButton<String>(onSelected:(v)async{await widget.client.from('takeoff_sessions').update({'status':v,'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',session['id']);await _load();},itemBuilder:(_)=>const[PopupMenuItem(value:'draft',child:Text('Repasser en brouillon')),PopupMenuItem(value:'validated',child:Text('Marquer comme validé'))])]),
      Wrap(spacing:8,children:[Chip(label:Text('État : '+session['status'].toString())),if(projectName!=null)Chip(avatar:const Icon(Icons.folder_outlined,size:16),label:Text(projectName))]),
      if(planLinked)Card(child:ListTile(leading:const Icon(Icons.picture_as_pdf_outlined),title:const Text('Plan PDF associé'),subtitle:Text(planName??'Document associé'),trailing:const Icon(Icons.open_in_new),onTap:_openPlan)),
      const SizedBox(height:14),
      Row(children:[Expanded(child:Text('Ouvrages quantifiés ('+_items.length.toString()+')',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),TextButton.icon(onPressed:_addMeasurement,icon:const Icon(Icons.straighten),label:const Text('Mesure'))]),
      if(_items.isEmpty)const _StateMessage(message:'Ajoutez un ouvrage : béton, mur, dalle, fouille, carrelage ou peinture.'),
      ..._items.map((item)=>Card(child:ListTile(title:Text(item['description'].toString()),subtitle:Text((item['quantity'] as num).toStringAsFixed(3)+' '+item['unit'].toString()+' • '+(item['formula']??'').toString()),isThreeLine:true,trailing:IconButton(tooltip:'Supprimer',onPressed:_saving?null:()=>_deleteItem(item),icon:const Icon(Icons.delete_outline))))),
      const SizedBox(height:16),Text('Mesures et relevés ('+_measurements.length.toString()+')',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
      if(_measurements.isEmpty)const Text('Aucune mesure enregistrée. Vous pouvez saisir une cote manuellement ou utiliser une référence d’échelle connue.'),
      ..._measurements.map((m)=>Card(child:ListTile(leading:Icon(m['source']=='plan_assisted'?Icons.picture_as_pdf_outlined:Icons.straighten),title:Text(m['label'].toString()),subtitle:Text((m['raw_value'] as num).toStringAsFixed(3)+' '+m['unit'].toString()+' • '+(m['sheet_label']??'Feuille').toString()+' • page '+(m['page_number']??'—').toString()+' • '+m['source'].toString())))),
      const SizedBox(height:16),Text('Bilan consolidé des matériaux',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
      if(totals.isEmpty)const _StateMessage(message:'Les matériaux estimés apparaîtront ici après l’ajout d’ouvrages compatibles.'),
      ...totals.entries.map((e){final parts=e.key.split('|||');return Card(child:ListTile(leading:const Icon(Icons.inventory_2_outlined),title:Text(parts.first),trailing:Text(e.value.toStringAsFixed(2)+' '+parts.last,style:const TextStyle(fontWeight:FontWeight.w800))));}),
      const SizedBox(height:8),if(_requirements.isNotEmpty)Text('Les prix repris du catalogue sont des instantanés. Les lignes sans correspondance restent à chiffrer dans le devis.',style:Theme.of(context).textTheme.bodySmall),
      const SizedBox(height:20),FilledButton.icon(onPressed:_items.isEmpty?null:_createQuotation,icon:const Icon(Icons.request_quote_outlined),label:const Text('Créer un devis à partir du métré')),
      const SizedBox(height:8),OutlinedButton.icon(onPressed:_exportPdf,icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Exporter le rapport de métré')),
      const SizedBox(height:24),const _InfoCard(),
    ]));
  }
}

class _TakeoffItemDraft {
  const _TakeoffItemDraft({required this.category,required this.description,required this.length,required this.width,required this.height,required this.count,required this.waste,required this.cement,required this.sand,required this.gravel,required this.blocks,required this.openings,required this.diameter});
  final String category,description;
  final double length,width,height,count,waste,cement,sand,gravel,blocks,openings,diameter;
}
class _TakeoffItemDialog extends StatefulWidget {
  const _TakeoffItemDialog();
  @override State<_TakeoffItemDialog> createState()=>_TakeoffItemDialogState();
}
class _TakeoffItemDialogState extends State<_TakeoffItemDialog>{
  final _form=GlobalKey<FormState>();final _description=TextEditingController();
  final Map<String,TextEditingController> _v={'length':TextEditingController(text:'1'),'width':TextEditingController(text:'1'),'height':TextEditingController(text:'1'),'count':TextEditingController(text:'1'),'waste':TextEditingController(text:'5'),'cement':TextEditingController(text:'350'),'sand':TextEditingController(text:'0.45'),'gravel':TextEditingController(text:'0.80'),'blocks':TextEditingController(text:'12.5'),'openings':TextEditingController(text:'0'),'diameter':TextEditingController(text:'12')};
  String _category='concrete';
  bool get _needsWidth => !{'electrical','plumbing','gutters','reinforcement'}.contains(_category);
  double _n(String k)=>double.tryParse(_v[k]!.text.trim().replaceAll(',','.'))??-1;
  @override void dispose(){_description.dispose();for(final c in _v.values){c.dispose();}super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Ajouter un ouvrage'),content:SizedBox(width:500,child:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
    DropdownButtonFormField<String>(value:_category,isExpanded:true,decoration:const InputDecoration(labelText:'Type d’ouvrage'),items:TakeoffEngine.categories.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),onChanged:(v)=>setState(()=>_category=v??'concrete')),
    const SizedBox(height:10),TextFormField(controller:_description,decoration:const InputDecoration(labelText:'Désignation',hintText:'Dalle du rez-de-chaussée'),validator:(v)=>(v?.trim().length??0)<2?'Saisissez une désignation.':null),
    _field('length','Longueur','m'),if(_needsWidth)_field('width','Largeur','m'),
    if(!{'tiling','custom','roofing','waterproofing','doors_windows','electrical','plumbing','gutters','reinforcement'}.contains(_category))_field('height',_category=='excavation'?'Profondeur':'Hauteur / épaisseur','m'),
    _field('count','Nombre d’éléments / surfaces','unités'),_field('waste','Marge de pertes','%'),
    if(_category=='concrete'||_category=='slab'||_category=='screed')...[
      const Divider(height:24),Align(alignment:Alignment.centerLeft,child:Text('Hypothèses de dosage modifiables',style:Theme.of(context).textTheme.titleSmall)),
      _field('cement','Ciment par m³','kg'),
      if(_category!='screed')_field('sand','Sable par m³','m³'),
      if(_category!='screed')_field('gravel','Gravier par m³','m³'),
    ],
    if(_category=='masonry'||_category=='fence')_field('blocks','Blocs par m²','unités'),
    if(_category=='reinforcement')_field('diameter','Diamètre des barres','mm'),
    if({'masonry','fence','painting','plaster','tiling'}.contains(_category))_field('openings','Surface des ouvertures / réservations','m²'),
  ])))),
  actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){
    if(!_form.currentState!.validate())return;
    final keys=['length',if(_needsWidth)'width','count','waste',if(!{'tiling','custom','roofing','waterproofing','doors_windows','electrical','plumbing','gutters','reinforcement'}.contains(_category))'height'];
    if(keys.any((k)=>_n(k)<0)||_n('waste')>100)return;
    Navigator.pop(context,_TakeoffItemDraft(category:_category,description:_description.text.trim(),length:_n('length'),width:_needsWidth?_n('width'):1,height:!{'tiling','custom','roofing','waterproofing','doors_windows','electrical','plumbing','gutters','reinforcement'}.contains(_category)?_n('height'):1,count:_n('count'),waste:_n('waste'),cement:_n('cement'),sand:_n('sand'),gravel:_n('gravel'),blocks:_n('blocks'),openings:_n('openings'),diameter:_n('diameter')));
  },child:const Text('Calculer et ajouter'))]);
  Widget _field(String key,String label,String unit)=>Padding(padding:const EdgeInsets.only(top:9),child:TextFormField(controller:_v[key],keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label,suffixText:unit),validator:(v){final n=double.tryParse((v??'').trim().replaceAll(',','.'));if(n==null||!n.isFinite||n<0)return'Valeur invalide.';if(n==0&&key!='waste'&&key!='openings')return'La valeur doit être supérieure à zéro.';return null;}));
}

class _MeasurementDraft {
  const _MeasurementDraft({required this.label,required this.sheetLabel,required this.pageNumber,required this.type,required this.rawValue,required this.rawUnit,required this.referenceLength,required this.referencePixels,required this.notes});
  final String label,sheetLabel,type,rawUnit,notes;final int pageNumber;final double rawValue,referenceLength,referencePixels;
}
class _MeasurementDialog extends StatefulWidget {
  const _MeasurementDialog();
  @override State<_MeasurementDialog> createState()=>_MeasurementDialogState();
}
class _MeasurementDialogState extends State<_MeasurementDialog>{
  final _label=TextEditingController(),_sheet=TextEditingController(text:'Plan architectural'),_page=TextEditingController(text:'1'),_value=TextEditingController(),_refLength=TextEditingController(),_refPixels=TextEditingController(),_notes=TextEditingController();
  String _type='length',_unit='m';
  @override void dispose(){for(final c in [_label,_sheet,_page,_value,_refLength,_refPixels,_notes]){c.dispose();}super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Enregistrer une mesure'),content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:_label,decoration:const InputDecoration(labelText:'Désignation',hintText:'Longueur du mur nord')),
    const SizedBox(height:8),TextField(controller:_sheet,decoration:const InputDecoration(labelText:'Feuille / plan')),
    const SizedBox(height:8),TextField(controller:_page,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Numéro de page')),
    const SizedBox(height:8),DropdownButtonFormField<String>(value:_type,decoration:const InputDecoration(labelText:'Type de mesure'),items:const[DropdownMenuItem(value:'length',child:Text('Longueur')),DropdownMenuItem(value:'area',child:Text('Surface')),DropdownMenuItem(value:'volume',child:Text('Volume')),DropdownMenuItem(value:'count',child:Text('Comptage')),DropdownMenuItem(value:'perimeter',child:Text('Périmètre'))],onChanged:(v)=>setState(()=>_type=v??'length')),
    const SizedBox(height:8),TextField(controller:_value,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:'Valeur mesurée ('+(_refPixels.text.isEmpty?_unit:'pixels')+')')),
    const Divider(height:24),Align(alignment:Alignment.centerLeft,child:Text('Calibration d’échelle facultative',style:Theme.of(context).textTheme.titleSmall)),
    const SizedBox(height:4),const Text('Saisissez une cote réelle connue et sa longueur en pixels relevée sur le plan. La valeur mesurée en pixels sera convertie à partir de cette référence.',style:TextStyle(fontSize:12)),
    const SizedBox(height:8),TextField(controller:_refLength,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Longueur réelle de référence',suffixText:'m')),
    const SizedBox(height:8),TextField(controller:_refPixels,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Pixels de la référence'),onChanged:(_)=>setState((){})),
    const SizedBox(height:8),TextField(controller:_notes,maxLines:2,decoration:const InputDecoration(labelText:'Notes / source')),
  ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton(onPressed:(){
    final value=double.tryParse(_value.text.trim().replaceAll(',','.')),refM=double.tryParse(_refLength.text.trim().replaceAll(',','.'))??0,refPx=double.tryParse(_refPixels.text.trim().replaceAll(',','.'))??0,page=int.tryParse(_page.text.trim())??1;
    if(_label.text.trim().isEmpty||value==null||value<=0||page<1||(refPx>0&&refM<=0))return;
    Navigator.pop(context,_MeasurementDraft(label:_label.text.trim(),sheetLabel:_sheet.text.trim(),pageNumber:page,type:_type,rawValue:value,rawUnit:refPx>0?'px':_unit,referenceLength:refM,referencePixels:refPx,notes:_notes.text.trim()));
  },child:const Text('Enregistrer'))]);
}
class _StateMessage extends StatelessWidget{
  const _StateMessage({required this.message,this.action});final String message;final Future<void> Function()? action;
  @override Widget build(BuildContext context)=>Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.info_outline_rounded,size:30),const SizedBox(height:8),Text(message,textAlign:TextAlign.center),if(action!=null)TextButton.icon(onPressed:()=>action!(),icon:const Icon(Icons.refresh),label:const Text('Réessayer'))])));
}
class _InfoCard extends StatelessWidget{
  const _InfoCard();
  @override Widget build(BuildContext context)=>Card(color:Theme.of(context).colorScheme.surfaceContainerHighest,child:const Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('À propos des estimations',style:TextStyle(fontWeight:FontWeight.w800)),SizedBox(height:6),
    Text('Les rendements, dosages et pertes proposés sont des hypothèses indicatives modifiables, et non des prescriptions normatives. Les ouvertures, recouvrements, détails d’exécution, conditions locales et fiches fabricants doivent être pris en compte. Les calculs de structure et de ferraillage exigent une validation par un ingénieur compétent.'),
  ])));
}
