import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';

class WorkforceWorkspacePage extends StatefulWidget{
 const WorkforceWorkspacePage({super.key,required this.client});final SupabaseClient client;
 @override State<WorkforceWorkspacePage> createState()=>_WorkforceWorkspacePageState();
}
class _WorkforceWorkspacePageState extends State<WorkforceWorkspacePage>{
 late final WorkspaceRepository _workspace=WorkspaceRepository(widget.client);
 List<OrganizationSummary> _organizations=[];OrganizationSummary? _organization;
 List<Map<String,dynamic>> _employees=[],_sites=[],_logs=[],_assignments=[];
 bool _loading=true,_canManage=false,_busy=false;String? _error;
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize() async{
  setState(()=>_loading=true);
  try{_organizations=await _workspace.organizations();_organization??=_organizations.isEmpty?null:_organizations.first;await _loadData();}
  catch(_){_error='Les données du personnel ne sont pas disponibles.';}
  if(mounted)setState(()=>_loading=false);
 }
 Future<void> _loadData() async{
  final org=_organization;if(org==null)return;
  final r=await Future.wait<dynamic>([
   widget.client.from('employees').select('id,full_name,job_title,phone,email,employment_status,employee_number').eq('organization_id',org.id).order('full_name'),
   widget.client.from('construction_sites').select('id,name').eq('organization_id',org.id).order('name'),
   widget.client.from('work_logs').select('id,employee_id,site_id,work_date,hours,task_description,approved_by,employees(full_name),construction_sites(name)').eq('organization_id',org.id).order('work_date',ascending:false).limit(50),
   widget.client.from('employee_site_assignments').select('id,employee_id,site_id,assignment_role,starts_on,ends_on,is_active,employees(full_name),construction_sites(name)').eq('organization_id',org.id).eq('is_active',true).order('starts_on',ascending:false),
   widget.client.rpc('has_organization_permission',params:{'p_organization_id':org.id,'p_permission':'members.manage'}),
  ]);
  if(!mounted)return;
  setState((){
   _employees=(r[0] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _sites=(r[1] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _logs=(r[2] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _assignments=(r[3] as List).map((x)=>Map<String,dynamic>.from(x)).toList();
   _canManage=r[4]==true;_error=null;
  });
 }
 @override Widget build(BuildContext context){
  return Scaffold(appBar:AppBar(title:const Text('Personnel et équipes'),actions:[IconButton(onPressed:_refresh,icon:const Icon(Icons.refresh))]),
   floatingActionButton:_canManage?FloatingActionButton.extended(onPressed:_busy?null:_newEmployee,icon:const Icon(Icons.person_add_alt_1),label:const Text('Ajouter un employé')):null,
   body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?_Message(_error!,_refresh):_organizations.isEmpty?const _Message('Créez une organisation pour gérer les équipes.'):RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(18),children:[
    DropdownButtonFormField<String>(value:_organization?.id,decoration:const InputDecoration(labelText:'Organisation',border:OutlineInputBorder()),items:_organizations.map((o)=>DropdownMenuItem(value:o.id,child:Text(o.name))).toList(),onChanged:(id)async{setState(()=>_organization=_organizations.firstWhere((o)=>o.id==id));await _loadData();}),
    const SizedBox(height:20),
    _sectionHeader('Équipe',_employees.length,Icons.groups_outlined),
    if(_employees.isEmpty)const _Message('Aucun employé enregistré.')
    else ..._employees.map((e)=>Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.person_outline)),title:Text(e['full_name'].toString()),subtitle:Text((e['job_title']??'Poste non précisé').toString()+' • '+(e['phone']??'Téléphone non renseigné').toString()),trailing:_canManage?PopupMenuButton<String>(onSelected:(action){if(action=='edit')_editEmployee(e);if(action=='delete')_deleteEmployee(e);},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Modifier')),PopupMenuItem(value:'delete',child:Text('Supprimer'))]):Text(e['employment_status']=='active'?'Actif':'Inactif')))),
    if(_canManage&&_employees.isNotEmpty&&_sites.isNotEmpty)Wrap(spacing:8,children:[
     OutlinedButton.icon(onPressed:_busy?null:_assignEmployee,icon:const Icon(Icons.assignment_ind_outlined),label:const Text('Affecter à un chantier')),
     OutlinedButton.icon(onPressed:_busy?null:_recordWorkLog,icon:const Icon(Icons.schedule_outlined),label:const Text('Enregistrer des heures')),
    ]),
    const SizedBox(height:24),
    _sectionHeader('Affectations actives',_assignments.length,Icons.assignment_outlined),
    if(_assignments.isEmpty)const _Message('Aucune affectation active.')
    else ..._assignments.map((a){final employee=a['employees'] as Map?;final site=a['construction_sites'] as Map?;return Card(child:ListTile(leading:const Icon(Icons.engineering_outlined),title:Text(employee?['full_name']?.toString()??'Employé'),subtitle:Text((site?['name']?.toString()??'Chantier')+' • '+a['assignment_role'].toString()),trailing:Text(a['starts_on'].toString())));}),
    const SizedBox(height:24),
    _sectionHeader('Feuilles de temps',_logs.length,Icons.access_time_outlined),
    if(_logs.isEmpty)const _Message('Aucune heure de travail enregistrée.')
    else ..._logs.map((l){final employee=l['employees'] as Map?;final site=l['construction_sites'] as Map?;final approved=l['approved_by']!=null;return Card(child:ListTile(leading:Icon(approved?Icons.verified_outlined:Icons.pending_actions_outlined),title:Text(employee?['full_name']?.toString()??'Employé'),subtitle:Text(l['work_date'].toString()+' • '+(site?['name']?.toString()??'Hors chantier')+' • '+(l['task_description']??'').toString()),trailing:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text((l['hours'] as num).toStringAsFixed(1)+' h',style:const TextStyle(fontWeight:FontWeight.w800)),if(!approved&&_canManage)TextButton(onPressed:_busy?null:()=>_approveLog(l),child:const Text('Valider'))])));}),
   ])));
 }
 Widget _sectionHeader(String title,int count,IconData icon)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Row(children:[Icon(icon),const SizedBox(width:8),Expanded(child:Text(title,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),Text(count.toString())]));
 Future<void> _newEmployee() async{
  final org=_organization;if(org==null)return;
  final draft=await showDialog<_EmployeeDraft>(context:context,builder:(_)=>const _EmployeeDialog());
  if(draft==null)return;setState(()=>_busy=true);
  try{await widget.client.rpc('create_employee',params:{
   'p_organization_id':org.id,'p_full_name':draft.name,'p_job_title':draft.job,'p_phone':draft.phone,
   'p_email':draft.email,'p_employee_number':draft.number,'p_hire_date':null,'p_base_salary':null,'p_employee_id':_uuidV4(),
  });if(mounted)RenovaFeedback.show(context,message:'Le dossier employé a été créé.',kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Le dossier employé n’a pas été créé. Vérifiez les informations et le numéro matricule.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _editEmployee(Map<String,dynamic> employee) async{
  final draft=await showDialog<_EmployeeDraft>(context:context,builder:(_)=>_EmployeeDialog(initial:employee,editing:true));
  if(draft==null)return;setState(()=>_busy=true);
  try{
   await widget.client.from('employees').update({'full_name':draft.name,'job_title':draft.job.isEmpty?null:draft.job,'phone':draft.phone.isEmpty?null:draft.phone,'email':draft.email.isEmpty?null:draft.email,'employee_number':draft.number.isEmpty?null:draft.number}).eq('id',employee['id'].toString()).eq('organization_id',_organization!.id);
   if(mounted)RenovaFeedback.show(context,message:'Le dossier employé a été modifié.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Modification impossible. Vérifiez les autorisations et le matricule.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _deleteEmployee(Map<String,dynamic> employee) async{
  final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Supprimer cet employé ?'),content:Text('Voulez-vous supprimer le dossier de ${employee['full_name']} ? Les feuilles de temps ou affectations liées peuvent empêcher la suppression.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Supprimer'))]));
  if(confirm!=true)return;setState(()=>_busy=true);
  try{
   await widget.client.from('employees').delete().eq('id',employee['id'].toString()).eq('organization_id',_organization!.id);
   if(mounted)RenovaFeedback.show(context,message:'Le dossier employé a été supprimé.',kind:FeedbackKind.success);
   await _loadData();
  }catch(_){if(mounted)RenovaFeedback.show(context,message:'Suppression impossible : cet employé possède peut-être un historique de travail ou des affectations. Désactivez-le plutôt que de supprimer son historique.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _assignEmployee() async{
  final draft=await showDialog<_AssignmentDraft>(context:context,builder:(_)=>_AssignmentDialog(employees:_employees,sites:_sites));
  if(draft==null)return;setState(()=>_busy=true);
  try{await widget.client.rpc('assign_employee_to_site',params:{
   'p_employee_id':draft.employeeId,'p_site_id':draft.siteId,'p_assignment_role':draft.role,
   'p_starts_on':draft.startsOn,'p_ends_on':null,
  });if(mounted)RenovaFeedback.show(context,message:'L’affectation au chantier a été enregistrée.',kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'L’affectation n’a pas été enregistrée. Vérifiez que l’employé et le chantier appartiennent à la même organisation.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _recordWorkLog() async{
  final org=_organization;if(org==null)return;
  final draft=await showDialog<_WorkLogDraft>(context:context,builder:(_)=>_WorkLogDialog(employees:_employees,sites:_sites));
  if(draft==null)return;setState(()=>_busy=true);
  try{await widget.client.rpc('record_work_log',params:{
   'p_organization_id':org.id,'p_employee_id':draft.employeeId,'p_site_id':draft.siteId,
   'p_work_date':draft.date,'p_hours':draft.hours,'p_task_description':draft.description,'p_work_log_id':_uuidV4(),
  });if(mounted)RenovaFeedback.show(context,message:'Les heures de travail ont été enregistrées en attente de validation.',kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'Les heures n’ont pas été enregistrées. Vérifiez la durée, l’employé et le chantier.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _approveLog(Map<String,dynamic> log) async{
  setState(()=>_busy=true);
  try{await widget.client.rpc('approve_work_log',params:{'p_work_log_id':log['id']});if(mounted)RenovaFeedback.show(context,message:'La feuille de temps a été validée.',kind:FeedbackKind.success);await _loadData();}
  catch(_){if(mounted)RenovaFeedback.show(context,message:'La feuille de temps n’a pas pu être validée.',kind:FeedbackKind.error);}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _refresh() async{try{await _loadData();}catch(_){if(mounted)RenovaFeedback.show(context,message:'Les données du personnel n’ont pas pu être actualisées.',kind:FeedbackKind.error);}}
 String _uuidV4(){final r=Random.secure();final b=List<int>.generate(16,(_)=>r.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return h.substring(0,8)+'-'+h.substring(8,12)+'-'+h.substring(12,16)+'-'+h.substring(16,20)+'-'+h.substring(20);}
}

class _EmployeeDraft{const _EmployeeDraft(this.name,this.job,this.phone,this.email,this.number);final String name,job,phone,email,number;}
class _EmployeeDialog extends StatefulWidget{const _EmployeeDialog({this.initial=const {},this.editing=false});final Map<String,dynamic> initial;final bool editing;@override State<_EmployeeDialog> createState()=>_EmployeeDialogState();}
class _EmployeeDialogState extends State<_EmployeeDialog>{
 final _form=GlobalKey<FormState>();final _name=TextEditingController(),_job=TextEditingController(),_phone=TextEditingController(),_email=TextEditingController(),_number=TextEditingController();
 @override void initState(){super.initState();_name.text=widget.initial['full_name']?.toString()??'';_job.text=widget.initial['job_title']?.toString()??'';_phone.text=widget.initial['phone']?.toString()??'';_email.text=widget.initial['email']?.toString()??'';_number.text=widget.initial['employee_number']?.toString()??'';}
 @override void dispose(){_name.dispose();_job.dispose();_phone.dispose();_email.dispose();_number.dispose();super.dispose();}
 @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.editing?'Modifier le dossier employé':'Ajouter un employé'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nom complet'), validator: (v) => v == null || v.trim().length < 2 ? 'Nom obligatoire.' : null),
              TextFormField(controller: _job, decoration: const InputDecoration(labelText: 'Fonction / poste')),
              TextFormField(controller: _phone, decoration: const InputDecoration(labelText: 'Téléphone')),
              TextFormField(controller: _email, decoration: const InputDecoration(labelText: 'E-mail')),
              TextFormField(controller: _number, decoration: const InputDecoration(labelText: 'Matricule (facultatif)')),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, _EmployeeDraft(
              _name.text.trim(), _job.text.trim(), _phone.text.trim(),
              _email.text.trim(), _number.text.trim(),
            ));
          },
          child: Text(widget.editing?'Enregistrer les modifications':'Créer'),
        ),
      ],
    );
  }
}
class _AssignmentDraft{const _AssignmentDraft(this.employeeId,this.siteId,this.role,this.startsOn);final String employeeId,siteId,role,startsOn;}
class _AssignmentDialog extends StatefulWidget{const _AssignmentDialog({required this.employees,required this.sites});final List<Map<String,dynamic>> employees,sites;@override State<_AssignmentDialog> createState()=>_AssignmentDialogState();}
class _AssignmentDialogState extends State<_AssignmentDialog>{
 final _form=GlobalKey<FormState>();late String _employee=widget.employees.first['id'] as String,_site=widget.sites.first['id'] as String;final _role=TextEditingController(text:'Équipe chantier');DateTime _start=DateTime.now();
 @override void dispose(){_role.dispose();super.dispose();}
 @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Affecter à un chantier'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _employee,
              decoration: const InputDecoration(labelText: 'Employé'),
              items: widget.employees.map((e) => DropdownMenuItem(value: e['id'] as String, child: Text(e['full_name'].toString()))).toList(),
              onChanged: (v) => setState(() => _employee = v!),
            ),
            DropdownButtonFormField<String>(
              initialValue: _site,
              decoration: const InputDecoration(labelText: 'Chantier'),
              items: widget.sites.map((s) => DropdownMenuItem(value: s['id'] as String, child: Text(s['name'].toString()))).toList(),
              onChanged: (v) => setState(() => _site = v!),
            ),
            TextFormField(controller: _role, decoration: const InputDecoration(labelText: 'Rôle sur le chantier'), validator: (v) => v == null || v.trim().length < 2 ? 'Rôle obligatoire.' : null),
            TextButton.icon(
              onPressed: () async {
                final date = await showDatePicker(context: context, initialDate: _start, firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (date != null) setState(() => _start = date);
              },
              icon: const Icon(Icons.calendar_month),
              label: Text('Début : ' + _start.toIso8601String().substring(0, 10)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, _AssignmentDraft(
              _employee, _site, _role.text.trim(), _start.toIso8601String().substring(0, 10),
            ));
          },
          child: const Text('Affecter'),
        ),
      ],
    );
  }
}
class _WorkLogDraft{const _WorkLogDraft(this.employeeId,this.siteId,this.date,this.hours,this.description);final String employeeId,siteId,date,description;final num hours;}
class _WorkLogDialog extends StatefulWidget{const _WorkLogDialog({required this.employees,required this.sites});final List<Map<String,dynamic>> employees,sites;@override State<_WorkLogDialog> createState()=>_WorkLogDialogState();}
class _WorkLogDialogState extends State<_WorkLogDialog>{
 final _form=GlobalKey<FormState>();late String _employee=widget.employees.first['id'] as String,_site=widget.sites.first['id'] as String;final _hours=TextEditingController(text:'8'),_description=TextEditingController();DateTime _date=DateTime.now();
 @override void dispose(){_hours.dispose();_description.dispose();super.dispose();}
 @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enregistrer les heures'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _employee,
                decoration: const InputDecoration(labelText: 'Employé'),
                items: widget.employees.map((e) => DropdownMenuItem(value: e['id'] as String, child: Text(e['full_name'].toString()))).toList(),
                onChanged: (v) => setState(() => _employee = v!),
              ),
              DropdownButtonFormField<String>(
                initialValue: _site,
                decoration: const InputDecoration(labelText: 'Chantier'),
                items: widget.sites.map((s) => DropdownMenuItem(value: s['id'] as String, child: Text(s['name'].toString()))).toList(),
                onChanged: (v) => setState(() => _site = v!),
              ),
              TextFormField(
                controller: _hours,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Nombre d’heures (max. 24)'),
                validator: (v) {
                  final n = num.tryParse((v ?? '').replaceAll(',', '.'));
                  return n == null || !n.isFinite || n <= 0 || n > 24 ? 'Saisissez entre 0 et 24 heures.' : null;
                },
              ),
              TextFormField(controller: _description, decoration: const InputDecoration(labelText: 'Travail effectué')),
              TextButton.icon(
                onPressed: () async {
                  final date = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
                  if (date != null) setState(() => _date = date);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(_date.toIso8601String().substring(0, 10)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, _WorkLogDraft(
              _employee, _site, _date.toIso8601String().substring(0, 10),
              num.parse(_hours.text.replaceAll(',', '.')), _description.text.trim(),
            ));
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
class _Message extends StatelessWidget{const _Message(this.message,[this.onRetry]);final String message;final VoidCallback? onRetry;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(message,textAlign:TextAlign.center),if(onRetry!=null)TextButton(onPressed:onRetry,child:const Text('Réessayer'))]));}
