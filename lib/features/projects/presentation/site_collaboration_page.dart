import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:record/record.dart';

import '../../../core/feedback/renova_feedback.dart';
import '../data/workspace_repository.dart';

class SiteCollaborationPage extends StatefulWidget {
  const SiteCollaborationPage({super.key,required this.client,required this.repository,required this.site,this.initialConversationId,this.chatOnly=false});
  final SupabaseClient client;
  final WorkspaceRepository repository;
  final ConstructionSiteSummary site;
  final String? initialConversationId;
  final bool chatOnly;
  @override
  State<SiteCollaborationPage> createState()=>_SiteCollaborationPageState();
}

class _SiteCollaborationPageState extends State<SiteCollaborationPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs=TabController(length:4,vsync:this);
  bool _isPrimary=false;
  bool _canManageMembers=false;
  bool _canManageTeams=false;
  bool _canManageTasks=false;
  bool _canReadChat=false;
  bool _canPostChat=false;
  String? _currentStatus;
  late Future<List<Map<String,dynamic>>> _teams=widget.repository.siteTeams(widget.site.id);
  late Future<List<Map<String,dynamic>>> _members=_loadMembers();
  Future<List<Map<String,dynamic>>>? _pendingInvitations;
  late Future<String> _general=widget.repository.generalConversation(widget.site.id);
  late Future<List<Map<String,dynamic>>> _conversations=widget.repository.siteConversations(widget.site.id);
  String? _conversationId;
  RealtimeChannel? _conversationRealtime;
  Future<List<Map<String,dynamic>>>? _messages;
  Future<List<Map<String,dynamic>>>? _attachments;
  String? _replyTo;
  String? _replyPreview;
  final _mentions=<String>[];
  final _message=TextEditingController();
  final _recorder=AudioRecorder();
  Timer? _recordingTimer;
  bool _isRecording=false;
  bool _uploadingVoice=false;
  String? _recordingPath;
  int _recordingSeconds=0;
  @override void initState(){super.initState();_checkPrimary();_loadStatus();_initializeGeneral();}
  @override void dispose(){
    _recordingTimer?.cancel();
    if(_isRecording){
      unawaited(_recorder.cancel().whenComplete(()=>_recorder.dispose()));
    }else{
      unawaited(_recorder.dispose());
    }
    final channel=_conversationRealtime;
    if(channel!=null)unawaited(widget.client.removeChannel(channel).then<void>((_) {}));
    _tabs.dispose();_message.dispose();super.dispose();
  }

  Future<void> _initializeGeneral() async {
    try {
      final id=widget.initialConversationId??await _general;
      if(!mounted)return;
      setState((){_conversationId=id;_messages=widget.repository.siteMessages(id);_attachments=widget.repository.siteMessageAttachments(id);});
      _watchConversation(id);
    } catch (_) {}
  }

  void _watchConversation(String conversationId) {
    final previous=_conversationRealtime;
    if(previous!=null)unawaited(widget.client.removeChannel(previous).then<void>((_) {}));
    final channel=widget.client.channel('renova-site-chat-$conversationId')
      ..onPostgresChanges(
        event:PostgresChangeEvent.all,
        schema:'public',
        table:'site_messages',
        filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:conversationId),
        callback:(_){
          if(!mounted||_conversationId!=conversationId)return;
          setState(()=>_messages=widget.repository.siteMessages(conversationId));
        },
      )
      ..onPostgresChanges(
        event:PostgresChangeEvent.all,
        schema:'public',
        table:'site_message_attachments',
        filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:conversationId),
        callback:(_){
          if(!mounted||_conversationId!=conversationId)return;
          setState(()=>_attachments=widget.repository.siteMessageAttachments(conversationId));
        },
      );
    _conversationRealtime=channel;
    channel.subscribe();
  }
  Future<void> _loadStatus() async { try { final row=await widget.client.from('construction_sites').select('status').eq('id',widget.site.id).single(); if(mounted)setState(()=>_currentStatus=row['status'] as String); } catch (_) {} }
  Future<void> _checkPrimary() async {
    try {
      final values=await Future.wait<dynamic>([
        widget.client.rpc('is_site_primary_admin',params:{'p_site_id':widget.site.id}),
        widget.client.rpc('can_manage_site_members',params:{'p_site_id':widget.site.id}),
        widget.client.rpc('has_site_permission',params:{'p_site_id':widget.site.id,'p_permission':'teams.manage'}),
        widget.client.rpc('has_site_permission',params:{'p_site_id':widget.site.id,'p_permission':'tasks.manage'}),
        widget.client.rpc('has_site_permission',params:{'p_site_id':widget.site.id,'p_permission':'chat.read'}),
        widget.client.rpc('has_site_permission',params:{'p_site_id':widget.site.id,'p_permission':'chat.post'}),
      ]);
      if(mounted){
        setState((){_isPrimary=values[0]==true;_canManageMembers=values[1]==true;_canManageTeams=values[2]==true||values[0]==true;_canManageTasks=values[3]==true||values[0]==true;_canReadChat=values[4]==true;_canPostChat=values[5]==true;});
        if(values[1]==true||values[0]==true)_reloadInvitations();
      }
    } catch (_) {}
  }
  Future<List<Map<String,dynamic>>> _loadMembers() => widget.repository.siteMemberDirectory(widget.site.id);
  void _reloadTeams()=>setState(()=>_teams=widget.repository.siteTeams(widget.site.id));
  void _reloadMembers(){
    setState(()=>_members=_loadMembers());
    _reloadInvitations();
  }
  void _reloadInvitations(){
    if(!_canManageMembers&&!_isPrimary)return;
    setState(()=>_pendingInvitations=widget.repository.sitePendingInvitations(widget.site.id));
  }

  Future<void> _revokeInvitation(Map<String,dynamic> invitation) async {
    final email=invitation['invited_email']?.toString()??'cette adresse';
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Révoquer l’invitation ?'),
      content:Text('Le code ou l’invitation envoyé à $email ne permettra plus de rejoindre ce chantier.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Révoquer')),
      ],
    ));
    if(confirmed!=true)return;
    try{
      await widget.repository.revokeSiteInvitation(invitation['invitation_id'] as String);
      _reloadInvitations();
      if(mounted)RenovaFeedback.show(context,message:'Invitation révoquée.',kind:FeedbackKind.success);
    }catch(error){
      if(mounted)RenovaFeedback.show(context,message:_error(error),kind:FeedbackKind.error);
    }
  }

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


  Widget _lifecycleTab() {
    final status = _currentStatus ?? widget.site.status;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('État actuel', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Text(_status(status), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('La clôture conserve les rapports, photos, tâches, documents, messages et historiques. Seul le responsable principal peut clôturer ou rouvrir le chantier.'),
          if (_isPrimary) ...[
            const Divider(height: 28),
            if (status == 'planned' || status == 'active' || status == 'paused')
              FilledButton.icon(onPressed: () => _changeLifecycle('completed'), icon: const Icon(Icons.check_circle_outline), label: const Text('Déclarer le chantier terminé')),
            if (status == 'active')
              OutlinedButton.icon(onPressed: () => _changeLifecycle('paused'), icon: const Icon(Icons.pause_circle_outline), label: const Text('Mettre en pause')),
            if (status == 'paused')
              FilledButton.icon(onPressed: () => _changeLifecycle('active'), icon: const Icon(Icons.play_circle_outline), label: const Text('Reprendre le chantier')),
            if (status == 'completed')
              FilledButton.icon(onPressed: () => _changeLifecycle('active'), icon: const Icon(Icons.restart_alt), label: const Text('Réouvrir le chantier')),
            if (status == 'planned')
              OutlinedButton.icon(onPressed: () => _changeLifecycle('active'), icon: const Icon(Icons.play_arrow), label: const Text('Démarrer les travaux')),
            if (status != 'archived' && status != 'completed')
              TextButton.icon(onPressed: () => _changeLifecycle('archived'), icon: const Icon(Icons.archive_outlined), label: const Text('Archiver')),
          ] else
            const Padding(padding: EdgeInsets.only(top: 12), child: Text('Les commandes de clôture et de réouverture sont réservées au responsable principal.')),
        ],
      ))),
    ]);
  }

  Widget _membersTab() => ListView(padding: const EdgeInsets.all(16), children: [
    Row(children: [
      Expanded(child: Text('Membres du chantier', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
      IconButton(onPressed: _reloadMembers, icon: const Icon(Icons.refresh)),
    ]),
    if (_isPrimary) const Text('Vous pouvez modifier les rôles, accorder des permissions ciblées et désigner des administrateurs secondaires.'),
    if (_canManageMembers && !_isPrimary) const Text('Vous pouvez gérer les adhésions dans le périmètre de vos droits délégués.'),
    const SizedBox(height: 8),
    if(_canManageMembers||_isPrimary) ...[
      Row(children:[
        Expanded(child:Text('Invitations en attente',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w700))),
        IconButton(tooltip:'Actualiser les invitations',onPressed:_reloadInvitations,icon:const Icon(Icons.refresh)),
      ]),
      FutureBuilder<List<Map<String,dynamic>>>(
        future:_pendingInvitations,
        builder:(context,invitationSnapshot){
          if(invitationSnapshot.hasError)return const Text('Impossible de charger les invitations en attente.');
          if(!invitationSnapshot.hasData)return const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator()));
          final invitations=invitationSnapshot.data!;
          if(invitations.isEmpty)return const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('Aucune invitation en attente.')));
          return Column(children:[
            for(final invitation in invitations)
              Card(child:ListTile(
                leading:const CircleAvatar(child:Icon(Icons.mail_outline_rounded)),
                title:Text(invitation['invited_email']?.toString()??'Adresse inconnue'),
                subtitle:Text('${_role(invitation['role_key']?.toString()??'')} · Expire le ${_dateLabel(invitation['expires_at']?.toString())}'),
                trailing:IconButton(
                  tooltip:'Révoquer cette invitation',
                  onPressed:()=>_revokeInvitation(invitation),
                  icon:const Icon(Icons.link_off_rounded),
                ),
              )),
          ]);
        },
      ),
      const Divider(height:28),
    ],
    FutureBuilder<List<Map<String,dynamic>>>(future: _members, builder: (context,snapshot) {
      if (snapshot.hasError) return const Text('Impossible de charger les membres.');
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final rows = snapshot.data!;
      if (rows.isEmpty) return const Text('Aucun membre actif.');
      return Column(children: [
        for (final member in rows)
          Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text(_memberName(member)),
            subtitle: Text(_role(member['role_key']?.toString() ?? '')),
            trailing: PopupMenuButton<String>(
              enabled: _isPrimary || _canManageMembers || _canManageTasks || member['user_id'] == widget.client.auth.currentUser?.id,
              onSelected: (action) {
                if (action == 'permissions') _editMember(member);
                if (action == 'remove') _removeMember(member);
                if (action == 'history') _showMemberHistory(member);
              },
              itemBuilder: (context) => [
                if (_isPrimary && member['user_id'] != widget.client.auth.currentUser?.id)
                  const PopupMenuItem(value: 'permissions', child: Text('Rôle et permissions')),
                if (_canManageMembers && member['user_id'] != widget.client.auth.currentUser?.id)
                  const PopupMenuItem(value: 'remove', child: Text('Retirer du chantier')),
                if (_isPrimary || _canManageMembers || _canManageTasks || member['user_id'] == widget.client.auth.currentUser?.id)
                  const PopupMenuItem(value: 'history', child: Text('Historique du travail')),
              ],
            ),
          )),
      ]);
    }),
  ]);

  Widget _teamsTab() => ListView(padding: const EdgeInsets.all(16), children: [
    Row(children: [
      Expanded(child: Text('Équipes du chantier', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
      IconButton(onPressed: _reloadTeams, icon: const Icon(Icons.refresh)),
      if (_canManageTeams) FilledButton.icon(onPressed: _createTeam, icon: const Icon(Icons.add), label: const Text('Créer')),
    ]),
    const SizedBox(height: 10),
    FutureBuilder<List<Map<String,dynamic>>>(future: _teams, builder: (context,snapshot) {
      if (snapshot.hasError) return const Text('Impossible de charger les équipes.');
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      if (snapshot.data!.isEmpty) return const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Aucune équipe. Créez une équipe pour organiser les manœuvres et les autres intervenants.')));
      return Column(children: [
        for (final team in snapshot.data!)
          Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.groups_rounded)),
            title: Text(team['name']?.toString() ?? 'Équipe'),
            subtitle: Text((team['description']?.toString() ?? 'Canal de discussion dédié') + ' · ' + ((team['site_team_members'] as List? ?? const []).length).toString() + ' membre(s)'),
            trailing: _canManageTeams
                ? OutlinedButton.icon(
                    onPressed: () => _manageTeam(team),
                    icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                    label: const Text('Membres'),
                  )
                : Chip(
                    label: Text((team['site_team_members'] as List? ?? const []).length.toString() + ' membre(s)'),
                  ),
          )),
      ]);
    }),
    const SizedBox(height: 12),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Comment ajouter des personnes ?', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Une personne doit d’abord être membre de ce chantier. Ouvrez l’onglet Membres pour l’inviter, puis revenez ici et appuyez sur « Membres » dans la carte de son équipe.'),
            if (_canManageMembers || _isPrimary)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _tabs.animateTo(1),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Inviter / gérer les membres du chantier'),
                ),
              ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 12),
    const Text('Chaque équipe possède un canal de discussion privé réservé à ses membres.'),
  ]);

  Future<void> _showMemberHistory(Map<String,dynamic> member) async {
    final future = widget.repository.siteMemberWorkHistory(widget.site.id, member['user_id'] as String);
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Historique · ' + _memberName(member)),
      content: SizedBox(width: 460, child: FutureBuilder<List<Map<String,dynamic>>>(future: future, builder: (context,snapshot) {
        if (snapshot.hasError) return const Text('L’historique de travail n’a pas pu être chargé.');
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final rows = snapshot.data!;
        final completed = rows.where((r) => r['response_status'] == 'completed').length;
        final blocked = rows.where((r) => r['response_status'] == 'blocked').length;
        final refused = rows.where((r) => r['response_status'] == 'refused').length;
        if (rows.isEmpty) return const Text('Aucune tâche enregistrée pour ce membre.');
        return SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            Chip(label: Text(rows.length.toString() + ' tâche(s)')),
            Chip(label: Text(completed.toString() + ' terminée(s)')),
            if (blocked > 0) Chip(label: Text(blocked.toString() + ' bloquée(s)')),
            if (refused > 0) Chip(label: Text(refused.toString() + ' refusée(s)')),
          ]),
          for (final row in rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(row['task_title']?.toString() ?? 'Tâche'),
              subtitle: Text(_taskResponseLabel(row['response_status']?.toString() ?? 'pending') + ' · Affectée le ' + _dateLabel(row['assigned_at']?.toString())),
              trailing: row['evidence_path'] is String ? IconButton(
                tooltip: 'Consulter la preuve',
                icon: const Icon(Icons.attach_file),
                onPressed: () async {
                  try {
                    final url = await widget.repository.signedTaskEvidence(row['evidence_path'] as String);
                    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                  } catch (_) {
                    if (mounted) RenovaFeedback.show(context, message: 'La preuve ne peut pas être ouverte.', kind: FeedbackKind.error);
                  }
                },
              ) : null,
            ),
        ]));
      })),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer'))],
    ));
  }

  Future<void> _editMember(Map<String,dynamic> member) async {
    final userId = member['user_id'] as String;
    final current = await widget.repository.siteMemberPermissions(widget.site.id,userId);
    if (!mounted) return;
    final selected = <String>{...current};
    var role = member['role_key']?.toString() ?? 'member';
    const permissionLabels = <String,String>{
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
      'finance.create':'Créer des dépenses sur ce chantier',
      'finance.update':'Modifier les dépenses du chantier',
      'finance.approve':'Approuver, rembourser ou annuler les dépenses',
      'chat.read':'Consulter les discussions',
      'chat.post':'Écrire dans les discussions',
    };
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx,refresh) => AlertDialog(
      title: Text('Droits de ' + _memberName(member)),
      content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          initialValue: role,
          decoration: const InputDecoration(labelText: 'Rôle sur ce chantier'),
          items: const [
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
          onChanged: (value) => refresh(() => role = value ?? 'member'),
        ),
        const Divider(height: 24),
        for (final entry in permissionLabels.entries)
          CheckboxListTile(
            dense: true, contentPadding: EdgeInsets.zero,
            value: selected.contains(entry.key),
            onChanged: (value) => refresh(() { if (value == true) { selected.add(entry.key); } else { selected.remove(entry.key); } }),
            title: Text(entry.value),
            controlAffinity: ListTileControlAffinity.leading,
          ),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Enregistrer')),
      ],
    )));
    if (ok != true) return;
    try {
      if (role != member['role_key']) await widget.repository.setSiteMemberRole(siteId:widget.site.id,userId:userId,role:role);
      for (final permission in permissionLabels.keys) {
        final was = current.contains(permission);
        final now = selected.contains(permission);
        if (was != now) await widget.repository.setSiteMemberPermission(siteId:widget.site.id,userId:userId,permission:permission,granted:now);
      }
      _reloadMembers();
      if (mounted) RenovaFeedback.show(context,message:'Rôle et permissions mis à jour.',kind:FeedbackKind.success);
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,message:_error(error),kind:FeedbackKind.error);
    }
  }

  Future<void> _removeMember(Map<String,dynamic> member) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Retirer ce membre'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('L’accès de ' + _memberName(member) + ' sera retiré uniquement de ce chantier. Son compte RENOVA et ses autres chantiers ne seront pas supprimés.'),
        const SizedBox(height:12),
        TextField(controller:reason,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'Motif du retrait')),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Retirer')),
      ],
    ));
    if (ok != true) { reason.dispose(); return; }
    try {
      await widget.repository.removeSiteMember(siteId:widget.site.id,userId:member['user_id'] as String,reason:reason.text);
      _reloadMembers();_reloadTeams();
      if (mounted) RenovaFeedback.show(context,message:'Accès retiré de ce chantier. Le compte RENOVA est conservé.',kind:FeedbackKind.success);
    } catch (error) {
      if (mounted) RenovaFeedback.show(context,message:_error(error),kind:FeedbackKind.error);
    } finally { reason.dispose(); }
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
    try {
      final teamId = await widget.repository.createSiteTeam(
        siteId: widget.site.id,
        name: name.text,
        description: description.text,
      );
      _reloadTeams();
      if (mounted) {
        setState(() => _conversations = widget.repository.siteConversations(widget.site.id));
        RenovaFeedback.show(
          context,
          message: 'Équipe créée. Vous pouvez maintenant choisir ses membres.',
          kind: FeedbackKind.success,
        );
      }
      final teams = await widget.repository.siteTeams(widget.site.id);
      final createdTeam = teams.where((team) => team['id'] == teamId).firstOrNull;
      if (createdTeam != null && mounted) await _manageTeam(createdTeam);
    }
    catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
    finally{name.dispose();description.dispose();}
  }

  Future<void> _manageTeam(Map<String,dynamic> team) async {
    final members=await _members;
    if(!mounted)return;
    final existing=(team['site_team_members'] as List? ?? const [])
      .map((m)=>(m as Map)['user_id'] as String).toSet();
    final selected=<String>{...existing};
    var leaderId=team['leader_user_id']?.toString();
    if(leaderId!=null&&!selected.contains(leaderId))leaderId=null;
    final result=await showDialog<Map<String,Object?>?>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text('Membres · ${team['name']}'),
      content:SizedBox(width:420,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(final member in members)
          CheckboxListTile(
            value:selected.contains(member['user_id']),
            onChanged:(v)=>setDialog((){
              if(v==true)selected.add(member['user_id'] as String);
              else {selected.remove(member['user_id']);if(leaderId==member['user_id'])leaderId=null;}
            }),
            title:Text(_memberName(member)),
            subtitle:Text(_role(member['role_key']?.toString()??'')),
          ),
        const Divider(),
        DropdownButtonFormField<String?>(
          initialValue:leaderId,
          decoration:const InputDecoration(labelText:'Chef d’équipe (facultatif)'),
          items:[
            const DropdownMenuItem<String?>(value:null,child:Text('Aucun chef désigné')),
            for(final member in members.where((m)=>selected.contains(m['user_id'])))
              DropdownMenuItem<String?>(value:member['user_id'] as String,child:Text(_memberName(member))),
          ],
          onChanged:(value)=>setDialog(()=>leaderId=value),
        ),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,{'members':selected.toList(),'leader':leaderId}),child:const Text('Enregistrer'))],
    )));
    if(result==null)return;
    try{
      final next=(result['members'] as List).cast<String>().toSet();
      for(final userId in existing.difference(next)){
        await widget.repository.setSiteTeamMember(teamId:team['id'] as String,userId:userId,added:false);
      }
      for(final userId in next.difference(existing)){
        await widget.repository.setSiteTeamMember(teamId:team['id'] as String,userId:userId,added:true);
      }
      final previousLeader=team['leader_user_id']?.toString();
      final nextLeader=result['leader'] as String?;
      if(nextLeader!=null){
        await widget.repository.setSiteTeamMember(teamId:team['id'] as String,userId:nextLeader,added:true,role:'leader');
      }else if(previousLeader!=null&&next.contains(previousLeader)){
        await widget.repository.setSiteTeamMember(teamId:team['id'] as String,userId:previousLeader,added:true,role:'member');
      }
      _reloadTeams();if(mounted)RenovaFeedback.show(context,message:'Composition et responsable de l’équipe mis à jour.',kind:FeedbackKind.success);
    }catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
  }

  Future<void> _selectConversation(String id) async {
    setState(()=>_conversationId=id);
    _messages=widget.repository.siteMessages(id);
    _attachments=widget.repository.siteMessageAttachments(id);
    _replyTo=null;_replyPreview=null;_mentions.clear();
    _watchConversation(id);
  }
  Future<void> _startPrivateConversation() async {
    if (!_canPostChat) return;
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
  String _recordingTimeLabel() {
    final minutes=(_recordingSeconds~/60).toString().padLeft(2,'0');
    final seconds=(_recordingSeconds%60).toString().padLeft(2,'0');
    return '$minutes:$seconds';
  }

  Future<void> _startVoiceRecording() async {
    if(!_canPostChat||_conversationId==null){
      RenovaFeedback.show(context,message:'Sélectionnez une discussion autorisée avant d’enregistrer.',kind:FeedbackKind.warning);
      return;
    }
    try{
      final allowed=await _recorder.hasPermission();
      if(!allowed){
        if(mounted)RenovaFeedback.show(context,message:'L’accès au microphone est nécessaire pour envoyer une note vocale.',kind:FeedbackKind.warning);
        return;
      }
      final path='${Directory.systemTemp.path}/renova-voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder:AudioEncoder.aacLc,bitRate:64000,sampleRate:22050,numChannels:1,echoCancel:true,noiseSuppress:true),
        path:path,
      );
      if(!mounted){await _recorder.cancel();return;}
      setState((){_isRecording=true;_recordingPath=path;_recordingSeconds=0;});
      _recordingTimer?.cancel();
      _recordingTimer=Timer.periodic(const Duration(seconds:1),(_){
        if(!mounted||!_isRecording)return;
        setState(()=>_recordingSeconds++);
        if(_recordingSeconds>=300)_stopVoiceRecording();
      });
    }catch(error){
      if(mounted)RenovaFeedback.show(context,message:'Impossible de démarrer l’enregistrement : $error',kind:FeedbackKind.error);
    }
  }

  Future<void> _cancelVoiceRecording() async {
    if(!_isRecording)return;
    _recordingTimer?.cancel();
    final path=_recordingPath;
    if(mounted)setState((){_isRecording=false;_recordingPath=null;_recordingSeconds=0;});
    try{await _recorder.cancel();}catch(_){}
    if(path!=null){
      try{await File(path).delete();}catch(_){}
    }
  }

  Future<void> _stopVoiceRecording() async {
    if(!_isRecording||_uploadingVoice)return;
    _recordingTimer?.cancel();
    final fallback=_recordingPath;
    if(mounted)setState((){_isRecording=false;_recordingPath=null;_uploadingVoice=true;});
    String? path;
    try{path=await _recorder.stop();}catch(error){
      if(mounted){
        setState(()=>_uploadingVoice=false);
        RenovaFeedback.show(context,message:'Impossible de terminer l’enregistrement : $error',kind:FeedbackKind.error);
      }
      return;
    }
    final finalPath=path??fallback;
    if(finalPath==null){
      if(mounted)setState(()=>_uploadingVoice=false);
      return;
    }
    await _uploadVoiceNote(finalPath);
  }

  Future<void> _uploadVoiceNote(String path) async {
    final conversationId=_conversationId;
    final file=File(path);
    try{
      if(conversationId==null||!await file.exists()){
        throw StateError('La note vocale est introuvable.');
      }
      final bytes=await file.readAsBytes();
      if(bytes.isEmpty||bytes.length>25*1024*1024){
        throw StateError('La note vocale doit peser au maximum 25 Mo.');
      }
      final fileName='note-vocale-${DateTime.now().millisecondsSinceEpoch}.m4a';
      final messageId=await widget.repository.sendSiteMessage(
        conversationId:conversationId,
        body:'Note vocale',
        replyTo:_replyTo,
        mentions:_mentions.toList(),
      );
      await widget.repository.uploadSiteMessageAttachment(
        messageId:messageId,
        conversationId:conversationId,
        siteId:widget.site.id,
        fileName:fileName,
        mimeType:'audio/mp4',
        bytes:bytes,
      );
      if(mounted){
        setState((){
          _uploadingVoice=false;
          _replyTo=null;
          _replyPreview=null;
          _mentions.clear();
          _messages=widget.repository.siteMessages(conversationId);
          _attachments=widget.repository.siteMessageAttachments(conversationId);
        });
        RenovaFeedback.show(context,message:'Note vocale envoyée.',kind:FeedbackKind.success);
      }
    }catch(error){
      if(mounted){
        setState(()=>_uploadingVoice=false);
        RenovaFeedback.show(context,message:'Échec de l’envoi de la note vocale : $error',kind:FeedbackKind.error);
      }
    }finally{
      try{if(await file.exists())await file.delete();}catch(_){}
    }
  }

  Future<void> _send() async {
    if (!_canPostChat) return;
    final text=_message.text.trim(),id=_conversationId;
    if(text.isEmpty||id==null)return;
    _message.clear();
    final reply=_replyTo;
    final mentions=List<String>.from(_mentions);
    setState((){_replyTo=null;_replyPreview=null;_mentions.clear();});
    try{
      await widget.repository.sendSiteMessage(conversationId:id,body:text,replyTo:reply,mentions:mentions);
      if(mounted)setState(()=>_messages=widget.repository.siteMessages(id));
    }catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
  }

  Future<void> _shareFile() async {
    if (!_canPostChat) return;
    final id=_conversationId;if(id==null)return;
    try{
      final result=await FilePicker.platform.pickFiles(withData:true,type:FileType.any);
      if(result==null||result.files.isEmpty)return;
      final file=result.files.single,bytes=file.bytes;
      if(bytes==null)throw const FormatException('Le fichier n’a pas pu être lu sur cet appareil.');
      if(bytes.length>25*1024*1024)throw const FormatException('La taille maximale autorisée est de 25 Mo.');
      final ext=(file.extension??'').toLowerCase();
      const mimeTypes={
        'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/webp',
        'pdf':'application/pdf','doc':'application/msword',
        'docx':'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xls':'application/vnd.ms-excel',
        'xlsx':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'mp3':'audio/mpeg','m4a':'audio/mp4','mp4':'audio/mp4','ogg':'audio/ogg','webm':'audio/webm',
      };
      final mime=mimeTypes[ext];
      if(mime==null)throw const FormatException('Format non pris en charge. Utilisez une image, un PDF, un document Office ou un fichier audio.');
      final messageId=await widget.repository.sendSiteMessage(
        conversationId:id,body:'Fichier partagé : ${file.name}',replyTo:_replyTo,mentions:_mentions);
      await widget.repository.uploadSiteMessageAttachment(
        messageId:messageId,conversationId:id,siteId:widget.site.id,
        fileName:file.name,mimeType:mime,bytes:bytes);
      if(mounted)setState((){_messages=widget.repository.siteMessages(id);_attachments=widget.repository.siteMessageAttachments(id);_replyTo=null;_replyPreview=null;_mentions.clear();});
    }catch(e){if(mounted)RenovaFeedback.show(context,message:_error(e),kind:FeedbackKind.error);}
  }

  Future<void> _searchMessages() async {
    final controller=TextEditingController();
    await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:const Text('Rechercher dans la discussion'),
      content:TextField(controller:controller,autofocus:true,decoration:const InputDecoration(labelText:'Mot ou expression')),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Fermer')),
        FilledButton(onPressed:controller.text.trim().isEmpty?null:()async{
          final id=_conversationId;if(id==null)return;
          try{
            final results=await widget.repository.searchSiteMessages(id,controller.text.trim());
            if(!ctx.mounted)return;
            Navigator.pop(ctx);
            await showDialog<void>(context:context,builder:(ctx2)=>AlertDialog(
              title:Text('Résultats (${results.length})'),
              content:SizedBox(width:440,child:results.isEmpty?const Text('Aucun résultat.'):ListView(shrinkWrap:true,children:[
                for(final row in results)ListTile(title:Text(row['body']?.toString()??''),subtitle:Text(_time(row['created_at']?.toString()))),
              ])),
              actions:[TextButton(onPressed:()=>Navigator.pop(ctx2),child:const Text('Fermer'))],
            ));
          }catch(e){if(ctx.mounted)RenovaFeedback.show(ctx,message:_error(e),kind:FeedbackKind.error);}
        },child:const Text('Rechercher')),
      ],
    )));
    controller.dispose();
  }

  Future<void> _mentionMember() async {
    if (!_canPostChat) return;
    final members=await _members;if(!mounted)return;
    final selected=<String>{};
    final result=await showDialog<List<String>?>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:const Text('Mentionner des membres'),
      content:SizedBox(width:400,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(final member in members)
          CheckboxListTile(value:selected.contains(member['user_id']),onChanged:(v)=>refresh(()=>v==true?selected.add(member['user_id'] as String):selected.remove(member['user_id'] as String)),title:Text(_memberName(member))),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:selected.isEmpty?null:()=>Navigator.pop(ctx,selected.toList()),child:const Text('Ajouter'))],
    )));
    if(result==null)return;
    final names=members.where((m)=>result.contains(m['user_id'])).map(_memberName).toList();
    setState((){_mentions.addAll(result);_message.text='${_message.text} ${names.map((n)=>'@$n').join(' ')} ';});
  }

  Widget _chatTab(){
    if(!_canReadChat)return const Center(child:Card(child:Padding(padding:EdgeInsets.all(20),child:Text('Vous ne disposez pas de la permission de consulter les discussions de ce chantier.'))));
    return Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(12,12,12,4),child:Row(children:[
      Expanded(child:Text(_conversationId==null?'Discussion générale':'Conversation sélectionnée',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w700))),
      IconButton(onPressed:_searchMessages,tooltip:'Rechercher',icon:const Icon(Icons.search)),
      IconButton(onPressed:()=>setState((){_messages=_conversationId==null?null:widget.repository.siteMessages(_conversationId!);_attachments=_conversationId==null?null:widget.repository.siteMessageAttachments(_conversationId!);_conversations=widget.repository.siteConversations(widget.site.id);}),icon:const Icon(Icons.refresh)),
      IconButton(onPressed:_canPostChat?_startPrivateConversation:null,tooltip:'Nouvelle conversation privée',icon:const Icon(Icons.person_add_alt_1)),
    ])),
    FutureBuilder<List<Map<String,dynamic>>>(future:_conversations,builder:(context,snapshot){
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
      return FutureBuilder<List<Map<String,dynamic>>>(future:_attachments,builder:(context,attachmentSnapshot){
        final attachments=attachmentSnapshot.data??const <Map<String,dynamic>>[];
        if(rows.isEmpty&&attachments.isEmpty)return const Center(child:Text('Aucun message. Démarrez la discussion.'));
        return ListView.builder(padding:const EdgeInsets.all(14),itemCount:rows.length,itemBuilder:(context,i){
          final item=rows[i],mine=item['sender_id']==widget.client.auth.currentUser?.id;
          final files=attachments.where((a)=>a['message_id']==item['id']).toList();
          return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(
            constraints:const BoxConstraints(maxWidth:360),margin:const EdgeInsets.only(bottom:8),
            padding:const EdgeInsets.all(12),decoration:BoxDecoration(
              color:mine?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius:BorderRadius.circular(14)),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(item['body']?.toString()??''),
              for(final file in files)
                TextButton.icon(
                  onPressed:()=>launchUrl(Uri.parse(file['signed_url'] as String),mode:LaunchMode.externalApplication),
                  icon:Icon((file['mime_type']?.toString()??'').startsWith('audio/')?Icons.play_circle_outline:Icons.attach_file,size:16),
                  label:Text((file['mime_type']?.toString()??'').startsWith('audio/')?'Écouter ${file['file_name']?.toString()??'la note vocale'}':file['file_name']?.toString()??'Pièce jointe'),
                ),
              Align(alignment:Alignment.centerRight,child:Row(mainAxisSize:MainAxisSize.min,children:[
                Text(_time(item['created_at']?.toString()),style:Theme.of(context).textTheme.labelSmall),
                IconButton(visualDensity:VisualDensity.compact,tooltip:'Répondre',icon:const Icon(Icons.reply,size:16),onPressed:()=>setState((){_replyTo=item['id'] as String;_replyPreview=(item['body'] as String?)??'';})),
              ])),
            ]),
          ));
        });
      });
    })),
    if(_replyTo!=null)
      Container(color:Theme.of(context).colorScheme.surfaceContainerHighest,padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),child:Row(children:[
        const Icon(Icons.reply,size:16),const SizedBox(width:8),Expanded(child:Text('Réponse à : ${_replyPreview??''}',maxLines:1,overflow:TextOverflow.ellipsis)),
        IconButton(onPressed:()=>setState((){_replyTo=null;_replyPreview=null;}),icon:const Icon(Icons.close,size:18)),
      ])),
    if(_mentions.isNotEmpty)
      Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Text('${_mentions.length} mention(s) ajoutée(s)',style:Theme.of(context).textTheme.labelSmall)),
    if(_isRecording||_uploadingVoice)
      Container(color:Theme.of(context).colorScheme.surfaceContainerHighest,padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),child:Row(children:[
        if(_isRecording)const Icon(Icons.fiber_manual_record,color:Colors.red,size:14) else const SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2)),
        const SizedBox(width:8),
        Expanded(child:Text(_isRecording?'Enregistrement en cours · ${_recordingTimeLabel()}':'Envoi de la note vocale…')),
        if(_isRecording)TextButton(onPressed:_cancelVoiceRecording,child:const Text('Annuler')),
        if(_isRecording)FilledButton(onPressed:_stopVoiceRecording,child:const Text('Envoyer')),
      ])),
    SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(8,8,8,12),child:Row(children:[
      IconButton(onPressed:_canPostChat&&!_isRecording&&!_uploadingVoice?_shareFile:null,tooltip:'Joindre un fichier',icon:const Icon(Icons.attach_file)),
      IconButton(onPressed:_canPostChat&&!_uploadingVoice?(_isRecording?_stopVoiceRecording:_startVoiceRecording):null,tooltip:_isRecording?'Arrêter et envoyer la note vocale':'Enregistrer une note vocale',color:_isRecording?Theme.of(context).colorScheme.error:null,icon:Icon(_isRecording?Icons.stop_circle_outlined:Icons.mic_none_rounded)),
      IconButton(onPressed:_canPostChat&&!_isRecording&&!_uploadingVoice?_mentionMember:null,tooltip:'Mentionner un membre',icon:const Icon(Icons.alternate_email)),
      Expanded(child:TextField(controller:_message,enabled:_canPostChat&&!_isRecording&&!_uploadingVoice,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'Écrire un message…',border:OutlineInputBorder()))),
      const SizedBox(width:6),IconButton.filled(onPressed:_canPostChat&&!_isRecording&&!_uploadingVoice?_send:null,icon:const Icon(Icons.send_rounded)),
    ]))),
  ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.chatOnly ? 'Discussion · ${widget.site.name}' : widget.site.name),
      bottom: widget.chatOnly ? null : TabBar(controller: _tabs, tabs: const [
        Tab(icon: Icon(Icons.flag_outlined), text: 'Statut'),
        Tab(icon: Icon(Icons.people_alt_outlined), text: 'Membres'),
        Tab(icon: Icon(Icons.groups_outlined), text: 'Équipes'),
        Tab(icon: Icon(Icons.forum_outlined), text: 'Discussions'),
      ]),
    ),
    body: widget.chatOnly
        ? _chatTab()
        : TabBarView(controller: _tabs, children: [
            _lifecycleTab(), _membersTab(), _teamsTab(), _chatTab(),
          ]),
  );

  String _taskResponseLabel(String value) => switch (value) {
    'pending' => 'En attente',
    'acknowledged' => 'Réception confirmée',
    'refused' => 'Refusée',
    'clarification_requested' => 'Précisions demandées',
    'in_progress' => 'En cours',
    'blocked' => 'Bloquée',
    'completed' => 'Terminée',
    _ => value,
  };

  String _dateLabel(String? value) {
    final date = DateTime.tryParse(value ?? '')?.toLocal();
    if (date == null) return '—';
    return date.day.toString().padLeft(2,'0') + '/' +
      date.month.toString().padLeft(2,'0') + '/' + date.year.toString();
  }

  String _memberName(Map<String,dynamic> row){final name=row['full_name']?.toString();if(name!=null&&name.isNotEmpty)return name;final id=row['user_id']?.toString()??'';return id.length>8?'Membre ${id.substring(0,8)}':'Membre';}
}

String _status(String s)=>switch(s){'planned'=>'Planifié','active'=>'En cours','paused'=>'En pause','completed'=>'Terminé','archived'=>'Archivé',_=>s};
String _role(String s)=>switch(s){'engineer'=>'Ingénieur','architect'=>'Architecte','project_manager'=>'Chef de projet','site_supervisor'=>'Chef de chantier','mason'=>'Maçon','artisan'=>'Artisan','technician'=>'Technicien','contractor'=>'Entrepreneur','supplier'=>'Fournisseur','owner'=>'Propriétaire','client'=>'Client','laborer'=>'Manœuvre',_=>'Membre'};
String _time(String? value){final d=DateTime.tryParse(value??'')?.toLocal();if(d==null)return '';return '${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';}
String _error(Object e){if(e is PostgrestException)return e.message;if(e is FunctionException&&e.details is Map)return (e.details as Map)['error']?.toString()??'Une erreur est survenue.';return 'Une erreur est survenue. Vérifiez vos permissions et votre connexion.';}
