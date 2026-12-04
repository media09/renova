import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/feedback/renova_feedback.dart';
import '../data/workspace_repository.dart';

class SiteCollaborationPage extends StatefulWidget {
  const SiteCollaborationPage({super.key,required this.client,required this.repository,required this.site});
  final SupabaseClient client;
  final WorkspaceRepository repository;
  final ConstructionSiteSummary site;
  @override
  State<SiteCollaborationPage> createState()=>_SiteCollaborationPageState();
}

class _SiteCollaborationPageState extends State<SiteCollaborationPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs=TabController(length:4,vsync:this);
  bool _isPrimary=false;
  bool _loading=false;
  String? _currentStatus;
  late Future<List<Map<String,dynamic>>> _teams=widget.repository.siteTeams(widget.site.id);
  late Future<List<Map<String,dynamic>>> _members=_loadMembers();
  late Future<String> _general=widget.repository.generalConversation(widget.site.id);
  String? _conversationId;
  late Future<List<Map<String,dynamic>>>? _messages;
  final _message=TextEditingController();
  @override void initState(){super.initState();_checkPrimary();_loadStatus();}
  @override void dispose(){_tabs.dispose();_message.dispose();super.dispose();}

  Future<void> _loadStatus() async { try { final row=await widget.client.from('construction_sites').select('status').eq('id',widget.site.id).single(); if(mounted)setState(()=>_currentStatus=row['status'] as String); } catch (_) {} }
  Future<void> _checkPrimary() async {
    try { final v=await widget.client.rpc('is_site_primary_admin',params:{'p_site_id':widget.site.id}); if(mounted)setState(()=>_isPrimary=v==true); } catch (_) {}
  }
  Future<List<Map<String,dynamic>>> _loadMembers() async {
    final rows=await widget.client.from('site_members')
      .select('user_id,role_key,')
      .eq('site_id',widget.site.id).eq('status','active').order('joined_at');
    return rows.map((r)=>Map<String,dynamic>.from(r)).toList();
  }
  void _reloadTeams()=>setState(()=>_teams=widget.repository.siteTeams(widget.site.id));
  void _reloadMembers()=>setState(()=>_members=_loadMembers());

  Future<void> _changeLifecycle(String status) async {
    final reason=TextEditingController();
    final result=await showDialog<String?>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(status=='completed'?'Déclarer le chantier terminé':status=='active'?'Réouvrir le chantier':status=='paused'?'Mettre le chantier en pause':'Changer le statut'),
      content:TextField(controller:reason,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'Motif obligatoire',hintText:'Expliquez cette décision…')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,reason.text.trim()),child:const Text('Confirmer'))],
    ));
    if(result==null)return;
    if(result.length<5){RenovaFeedback.show(context,message:'Le motif doit contenir au moins 5 caractères.',kind:FeedbackKind.warning);return;}
    try{
      await widget.repository.setSiteLifecycle(siteId:widget.site.id,status:status,reason:result);
      if(mounted)RenovaFeedback.show(context,message:'Le statut du chantier a été mis à jour.',kind:FeedbackKind.success);
      await _loadStatus();
    }catch(error){if(mounted)RenovaFeedback.show(context,message:_error(error),kind:FeedbackKind.error);}
  }

  Future<void> _createTeam() async {
    final name=TextEditingController(),description=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Créer une équipe'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Nom de l’équipe')),
        TextField(controller:description,decoration:const InputDecoration(labelText:'Description (facultatif)')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Créer'))],
    ));
    if(ok!=true)return;
    try{await widget.repository.createSiteTeam(siteId:widget.site.id,name:name.text,description:description.text);_reloadTeams();if(mounted)RenovaFeedback.show(context,message:'Équipe créée. Son canal de discussion est prêt.',kind:FeedbackKind.success);}
    catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
    finally{name.dispose();description.dispose();}
  }

  Future<void> _manageTeam(Map<String,dynamic> team) async {
    final members=await _members;
    if(!mounted)return;
    final existing=(team['site_team_members'] as List? ?? const [])
      .map((m)=>(m as Map)['user_id'] as String).toSet();
    final selected=<String>{...existing};
    final result=await showDialog<List<String>?>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text('Membres · ${team['name']}'),
      content:SizedBox(width:420,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(final member in members)
          CheckboxListTile(
            value:selected.contains(member['user_id']),
            onChanged:(v)=>setDialog(()=>v==true?selected.add(member['user_id'] as String):selected.remove(member['user_id'] as String)),
            title:Text(_memberName(member)),
            subtitle:Text(_role(member['role_key']?.toString()??'')),
          ),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,selected.toList()),child:const Text('Enregistrer'))],
    )));
    if(result==null)return;
    try{
      final next=result.toSet();
      for(final userId in existing.difference(next)){
        await widget.repository.setSiteTeamMember(teamId:team['id'] as String,userId:userId,added:false);
      }
      for(final userId in next.difference(existing)){
        await widget.repository.setSiteTeamMember(teamId:team['id'] as String,userId:userId,added:true);
      }
      _reloadTeams();if(mounted)RenovaFeedback.show(context,message:'Composition de l’équipe mise à jour.',kind:FeedbackKind.success);
    }catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
  }

  Future<void> _selectConversation(String id) async {
    setState(()=>_conversationId=id);
    _messages=widget.repository.siteMessages(id);
  }
  Future<void> _startPrivateConversation() async {
    final members=await _members;
    if(!mounted)return;
    final selected=<String>{};
    final result=await showDialog<List<String>?>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Nouvelle conversation privée'),
      content:SizedBox(width:420,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(final member in members)
          if(member['user_id']!=widget.client.auth.currentUser?.id)
            CheckboxListTile(value:selected.contains(member['user_id']),onChanged:(v)=>setDialog(()=>v==true?selected.add(member['user_id'] as String):selected.remove(member['user_id'] as String)),title:Text(_memberName(member)),subtitle:Text(_role(member['role_key']?.toString()??''))),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:selected.isEmpty?null:()=>Navigator.pop(ctx,selected.toList()),child:const Text('Créer'))],
    )));
    if(result==null||result.isEmpty)return;
    try{final id=await widget.repository.createPrivateConversation(siteId:widget.site.id,userIds:result);await _selectConversation(id);if(mounted)setState((){});}
    catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
  }
  Future<void> _send() async {
    final text=_message.text.trim();final id=_conversationId;
    if(text.isEmpty||id==null)return;
    _message.clear();
    try{await widget.repository.sendSiteMessage(conversationId:id,body:text);setState(()=>_messages=widget.repository.siteMessages(id));}
    catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
  }

  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.site.name),bottom:TabBar(controller:_tabs,tabs:const[
      Tab(icon:Icon(Icons.flag_outlined),text:'Statut'),
      Tab(icon:Icon(Icons.people_alt_outlined),text:'Membres'),
      Tab(icon:Icon(Icons.groups_outlined),text:'Équipes'),
      Tab(icon:Icon(Icons.forum_outlined),text:'Discussions'),
    ])),
    body:TabBarView(controller:_tabs,children:[_lifecycleTab(),_membersTab(),_teamsTab(),_chatTab()]),
  );

  Widget _lifecycleTab()=>ListView(padding:const EdgeInsets.all(20),children:[
    Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('État actuel',style:Theme.of(context).textTheme.labelLarge),
      const SizedBox(height:8),
      Text(_status((_currentStatus??widget.site.status)),style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      const Text('La clôture conserve les rapports, photos, tâches, documents et historiques. Seul le responsable principal peut modifier le cycle de vie.'),
      if(_isPrimary)...[
        const Divider(height:28),
        if(widget.site.status=='active'||widget.site.status=='planned')
          FilledButton.icon(onPressed:()=>_changeLifecycle('completed'),icon:const Icon(Icons.check_circle_outline),label:const Text('Déclarer le chantier terminé')),
        if(widget.site.status=='active')
          OutlinedButton.icon(onPressed:()=>_changeLifecycle('paused'),icon:const Icon(Icons.pause_circle_outline),label:const Text('Mettre en pause')),
        if(widget.site.status=='paused')
          FilledButton.icon(onPressed:()=>_changeLifecycle('active'),icon:const Icon(Icons.play_circle_outline),label:const Text('Reprendre le chantier')),
        if(widget.site.status=='completed')
          FilledButton.icon(onPressed:()=>_changeLifecycle('active'),icon:const Icon(Icons.restart_alt),label:const Text('Réouvrir le chantier')),
        if(widget.site.status=='planned')
          OutlinedButton.icon(onPressed:()=>_changeLifecycle('active'),icon:const Icon(Icons.play_arrow),label:const Text('Démarrer les travaux')),
        if(widget.site.status!='archived'&&widget.site.status!='completed')
          TextButton.icon(onPressed:()=>_changeLifecycle('archived'),icon:const Icon(Icons.archive_outlined),label:const Text('Archiver')),
      ]else const Padding(padding:EdgeInsets.only(top:12),child:Text('Les commandes de clôture et de réouverture sont réservées au responsable principal.')),
    ]))),
  ]);


  Widget _membersTab()=>ListView(padding:const EdgeInsets.all(16),children:[
    Row(children:[
      Expanded(child:Text('Membres du chantier',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),
      IconButton(onPressed:_reloadMembers,icon:const Icon(Icons.refresh)),
    ]),
    const SizedBox(height:8),
    if(_isPrimary)const Text('Vous pouvez modifier les rôles, accorder des permissions ciblées et désigner des administrateurs secondaires.'),
    FutureBuilder<List<Map<String,dynamic>>>(future:_members,builder:(context,snapshot){
      if(snapshot.hasError)return const Text('Impossible de charger les membres.');
      if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
      final rows=snapshot.data!;
      if(rows.isEmpty)return const Text('Aucun membre actif.');
      return Column(children:[
        for(final member in rows)
          Card(child:ListTile(
            leading:const CircleAvatar(child:Icon(Icons.person_outline)),
            title:Text(_memberName(member)),
            subtitle:Text(_role(member['role_key']?.toString()??'')),
            trailing:PopupMenuButton<String>(
              enabled:_isPrimary||widget.client.auth.currentUser?.id==member['user_id'],
              onSelected:(action){
                if(action=='permissions')_editMember(member);
                if(action=='remove')_removeMember(member);
              },
              itemBuilder:(context)=>[
                if(_isPrimary)const PopupMenuItem(value:'permissions',child:Text('Rôle et permissions')),
                if(_isPrimary&&member['user_id']!=widget.client.auth.currentUser?.id)
                  const PopupMenuItem(value:'remove',child:Text('Retirer du chantier')),
              ],
            ),
          )),
      ]);
    }),
  ]);

  Future<void> _editMember(Map<String,dynamic> member) async {
    final userId=member['user_id'] as String;
    final current=await widget.repository.siteMemberPermissions(widget.site.id,userId);
    if(!mounted)return;
    final selected=<String>{...current};
    var role=member['role_key']?.toString()??'member';
    const permissionLabels=<String,String>{
      'members.manage':'Administrer les membres (administrateur secondaire)',
      'members.read':'Consulter les membres',
      'sites.manage':'Gérer le chantier',
      'tasks.manage':'Créer et gérer les tâches',
      'teams.manage':'Gérer les équipes',
      'reports.publish':'Publier les rapports',
      'observations.create':'Publier des observations',
      'documents.read':'Consulter les documents',
      'documents.manage':'Gérer les documents',
      'finance.read':'Consulter les finances',
      'finance.create':'Créer des opérations financières',
      'finance.update':'Modifier des opérations financières',
      'finance.approve':'Approuver des opérations financières',
      'chat.read':'Consulter les discussions',
      'chat.post':'Écrire dans les discussions',
    };
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:Text('Droits de ${_memberName(member)}'),
      content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<String>(
          initialValue:role,
          decoration:const InputDecoration(labelText:'Rôle sur ce chantier'),
          items:const [
            DropdownMenuItem(value:'engineer',child:Text('Ingénieur')),
            DropdownMenuItem(value:'architect',child:Text('Architecte')),
            DropdownMenuItem(value:'project_manager',child:Text('Chef de projet')),
            DropdownMenuItem(value:'site_supervisor',child:Text('Chef de chantier')),
            DropdownMenuItem(value:'mason',child:Text('Maçon')),
            DropdownMenuItem(value:'artisan',child:Text('Artisan')),
            DropdownMenuItem(value:'technician',child:Text('Technicien')),
            DropdownMenuItem(value:'contractor',child:Text('Entrepreneur')),
            DropdownMenuItem(value:'supplier',child:Text('Fournisseur')),
            DropdownMenuItem(value:'owner',child:Text('Propriétaire')),
            DropdownMenuItem(value:'client',child:Text('Client')),
            DropdownMenuItem(value:'laborer',child:Text('Manœuvre')),
            DropdownMenuItem(value:'member',child:Text('Membre')),
          ],
          onChanged:(v)=>refresh(()=>role=v??'member'),
        ),
        const Divider(height:24),
        for(final entry in permissionLabels.entries)
          CheckboxListTile(
            dense:true,contentPadding:EdgeInsets.zero,
            value:selected.contains(entry.key),
            onChanged:(v)=>refresh(()=>v==true?selected.add(entry.key):selected.remove(entry.key)),
            title:Text(entry.value),
            controlAffinity:ListTileControlAffinity.leading,
          ),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Enregistrer'))],
    )));
    if(ok!=true)return;
    try{
      if(role!=member['role_key'])await widget.repository.setSiteMemberRole(siteId:widget.site.id,userId:userId,role:role);
      for(final permission in permissionLabels.keys){
        final was=current.contains(permission),now=selected.contains(permission);
        if(was!=now)await widget.repository.setSiteMemberPermission(siteId:widget.site.id,userId:userId,permission:permission,granted:now);
      }
      _reloadMembers();
      if(mounted)RenovaFeedback.show(context,message:'Rôle et permissions mis à jour.',kind:FeedbackKind.success);
    }catch(error){if(mounted)RenovaFeedback.show(context,message:_error(error),kind:FeedbackKind.error);}
  }

  Future<void> _removeMember(Map<String,dynamic> member) async {
    final reason=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Retirer ce membre'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('L’accès de ${_memberName(member)} sera retiré uniquement de ce chantier. Son compte RENOVA et ses autres chantiers ne seront pas supprimés.'),
        const SizedBox(height:12),
        TextField(controller:reason,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'Motif du retrait')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Retirer'))],
    ));
    if(ok!=true){reason.dispose();return;}
    try{
      await widget.repository.removeSiteMember(siteId:widget.site.id,userId:member['user_id'] as String,reason:reason.text);
      _reloadMembers();
      if(mounted)RenovaFeedback.show(context,message:'Accès retiré de ce chantier. Le compte RENOVA est conservé.',kind:FeedbackKind.success);
    }catch(error){if(mounted)RenovaFeedback.show(context,message:_error(error),kind:FeedbackKind.error);}
    finally{reason.dispose();}
  }

  Widget _teamsTab()=>ListView(padding:const EdgeInsets.all(16),children:[
    Row(children:[Expanded(child:Text('Équipes du chantier',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),IconButton(onPressed:_reloadTeams,icon:const Icon(Icons.refresh)),FilledButton.icon(onPressed:_createTeam,icon:const Icon(Icons.add),label:const Text('Créer'))]),
    const SizedBox(height:10),
    FutureBuilder<List<Map<String,dynamic>>>(future:_teams,builder:(context,snapshot){
      if(snapshot.hasError)return const Text('Impossible de charger les équipes.');
      if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
      if(snapshot.data!.isEmpty)return const Card(child:Padding(padding:EdgeInsets.all(18),child:Text('Aucune équipe. Créez une équipe pour organiser les manœuvres et les autres intervenants.')));
      return Column(children:[for(final team in snapshot.data!)Card(child:ListTile(
        leading:const CircleAvatar(child:Icon(Icons.groups_rounded)),
        title:Text(team['name']?.toString()??'Équipe'),
        subtitle:Text(team['description']?.toString()??'Canal de discussion dédié'),
        trailing:IconButton(tooltip:'Gérer les membres',onPressed:()=>_manageTeam(team),icon:const Icon(Icons.person_add_alt_1)),
      ))]);
    }),
    const SizedBox(height:12),
    const Text('Les manœuvres sont des membres de chantier ordinaires au niveau du compte, mais peuvent être affectés à des équipes de soutien et recevoir des tâches individuelles.'),
  ]);

  Widget _chatTab()=>Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(12,12,12,4),child:Row(children:[
      Expanded(child:FutureBuilder<String>(future:_general,builder:(context,snapshot){
        if(snapshot.hasData&&_conversationId==null){_conversationId=snapshot.data;_messages=widget.repository.siteMessages(snapshot.data!);}
        return Text(_conversationId==null?'Discussion générale':'Conversation sélectionnée',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w700));
      })),
      IconButton(onPressed:()=>setState(()=>_messages=_conversationId==null?null:widget.repository.siteMessages(_conversationId!)),icon:const Icon(Icons.refresh)),
      IconButton(onPressed:_startPrivateConversation,tooltip:'Nouvelle conversation privée',icon:const Icon(Icons.person_add_alt_1)),
    ])),
    FutureBuilder<List<Map<String,dynamic>>>(future:widget.repository.siteConversations(widget.site.id),builder:(context,snapshot){
      if(!snapshot.hasData)return const SizedBox.shrink();
      return SizedBox(height:54,child:ListView(scrollDirection:Axis.horizontal,children:[
        for(final item in snapshot.data!)Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:ChoiceChip(
          label:Text(item['title']?.toString()??(item['conversation_type']=='general'?'Générale':item['conversation_type']=='team'?'Équipe':'Privée')),
          selected:_conversationId==item['id'],onSelected:(_)=>_selectConversation(item['id'] as String),
        )),
      ]));
    }),
    const Divider(height:1),
    Expanded(child:_messages==null?const Center(child:Text('Sélectionnez une discussion.')):FutureBuilder<List<Map<String,dynamic>>>(future:_messages,builder:(context,snapshot){
      if(snapshot.hasError)return const Center(child:Text('Impossible de charger les messages.'));
      if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
      final rows=snapshot.data!;
      if(rows.isEmpty)return const Center(child:Text('Aucun message. Démarrez la discussion.'));
      return ListView.builder(padding:const EdgeInsets.all(14),itemCount:rows.length,itemBuilder:(context,i){
        final item=rows[i],mine=item['sender_id']==widget.client.auth.currentUser?.id;
        return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(
          constraints:const BoxConstraints(maxWidth:340),margin:const EdgeInsets.only(bottom:8),
          padding:const EdgeInsets.all(12),decoration:BoxDecoration(
            color:mine?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius:BorderRadius.circular(14)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(item['body']?.toString()??''),
            const SizedBox(height:4),
            Text(_time(item['created_at']?.toString()),style:Theme.of(context).textTheme.labelSmall),
          ]),
        ));
      });
    })),
    SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(children:[
      Expanded(child:TextField(controller:_message,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'Écrire un message…',border:OutlineInputBorder()))),
      const SizedBox(width:8),IconButton.filled(onPressed:_send,icon:const Icon(Icons.send_rounded)),
    ]))),
  ]);

  String _memberName(Map<String,dynamic> row){final profile=row['profiles'];if(profile is Map&&(profile['full_name'] as String?)?.isNotEmpty==true)return profile['full_name'] as String;return 'Membre ${(row['user_id'] as String).substring(0,8)}';}
}

String _status(String s)=>switch(s){'planned'=>'Planifié','active'=>'En cours','paused'=>'En pause','completed'=>'Terminé','archived'=>'Archivé',_=>s};
String _role(String s)=>switch(s){'engineer'=>'Ingénieur','architect'=>'Architecte','project_manager'=>'Chef de projet','site_supervisor'=>'Chef de chantier','mason'=>'Maçon','artisan'=>'Artisan','technician'=>'Technicien','contractor'=>'Entrepreneur','supplier'=>'Fournisseur','owner'=>'Propriétaire','client'=>'Client','laborer'=>'Manœuvre',_=>'Membre'};
String _time(String? value){final d=DateTime.tryParse(value??'')?.toLocal();if(d==null)return '';return '${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';}
String _error(Object e){if(e is PostgrestException)return e.message;if(e is FunctionException&&e.details is Map)return (e.details as Map)['error']?.toString()??'Une erreur est survenue.';return 'Une erreur est survenue. Vérifiez vos permissions et votre connexion.';}
