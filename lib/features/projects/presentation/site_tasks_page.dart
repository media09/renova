import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/feedback/renova_feedback.dart';
import '../data/workspace_repository.dart';

class SiteTasksPage extends StatefulWidget {
  const SiteTasksPage({
    super.key,
    required this.client,
    this.initialSiteId,
    this.initialTaskId,
  });
  final SupabaseClient client;
  final String? initialSiteId;
  final String? initialTaskId;
  @override
  State<SiteTasksPage> createState() => _SiteTasksPageState();
}

class _SiteTasksPageState extends State<SiteTasksPage> {
  late final _repository = WorkspaceRepository(widget.client);
  late Future<List<SiteAccessSummary>> _sites = _repository.mySiteAccess();
  SiteAccessSummary? _selected;
  Future<List<SiteTaskSummary>>? _tasks;
  bool _showTimeline = false;
  String _taskFilter = 'all';
  bool _canManageTasks = false;
  Future<Map<String,dynamic>>? _dashboard;
  final Map<String,String> _siteMemberNames = {};
  Set<String> _myAssignedTaskIds = {};
  RealtimeChannel? _siteRealtime;

  @override
  void initState() {
    super.initState();
    if (widget.initialSiteId != null) _selectInitialSite();
  }

  Future<void> _selectInitialSite() async {
    try {
      final sites = await _sites;
      final matches = sites.where((site) => site.site.id == widget.initialSiteId);
      if (mounted && matches.isNotEmpty) _select(matches.first);
    } catch (_) {
      // The regular site selector remains available if the deep link is stale.
    }
  }

  void _select(SiteAccessSummary site) {
    final previous=_siteRealtime;
    if(previous!=null)unawaited(widget.client.removeChannel(previous).then<void>((_) {}));
    final siteId=site.site.id;
    final channel=widget.client.channel('renova-site-tasks-$siteId')
      ..onPostgresChanges(
        event:PostgresChangeEvent.all,
        schema:'public',
        table:'site_tasks',
        filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'site_id',value:siteId),
        callback:(_)=>_refreshTasksFromRealtime(siteId),
      )
      ..onPostgresChanges(
        event:PostgresChangeEvent.all,
        schema:'public',
        table:'site_task_assignments',
        filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'site_id',value:siteId),
        callback:(_)=>_refreshTasksFromRealtime(siteId),
      );
    _siteRealtime=channel;
    channel.subscribe();
    setState(() {
      _selected = site;
      _myAssignedTaskIds = {};
      _tasks = _loadTasks(site.site.id);
      _canManageTasks = false;
      _dashboard = null;
    });
    _loadTaskPermission(site);
  }

  void _refreshTasksFromRealtime(String siteId) {
    if(!mounted||_selected?.site.id!=siteId)return;
    setState((){
      _tasks=_loadTasks(siteId);
      if(_canManageTasks)_dashboard=_repository.siteTaskDashboard(siteId);
    });
  }

  @override
  void dispose(){
    final channel=_siteRealtime;
    if(channel!=null)unawaited(widget.client.removeChannel(channel).then<void>((_) {}));
    super.dispose();
  }

  Future<List<SiteTaskSummary>> _loadTasks(String siteId) async {
    final tasks = await _repository.tasks(siteId);
    try {
      final assignedIds = await _repository.myAssignedTaskIds(siteId);
      if (_selected?.site.id == siteId) _myAssignedTaskIds = assignedIds;
    } catch (_) {
      if (_selected?.site.id == siteId) _myAssignedTaskIds = {};
    }
    return tasks;
  }

  Future<void> _loadTaskPermission(SiteAccessSummary site) async {
    try {
      final allowed=await widget.client.rpc('has_site_permission',params:{
        'p_site_id':site.site.id,
        'p_permission':'tasks.manage',
      });
      if(mounted&&_selected?.site.id==site.site.id){
        setState(() {
          _canManageTasks = allowed == true;
          _dashboard = allowed == true
              ? _repository.siteTaskDashboard(site.site.id)
              : null;
        });
      }
    } catch (_) {
      if (mounted && _selected?.site.id == site.site.id) {
        setState(() {
          _canManageTasks = false;
          _dashboard = null;
        });
      }
    }
  }

  void _refreshDashboard(){
    final siteId=_selected?.site.id;
    if(!mounted||!_canManageTasks||siteId==null)return;
    setState(()=>_dashboard=_repository.siteTaskDashboard(siteId));
  }

  int _dashboardCount(Map<String,dynamic> source,String key)=>
      int.tryParse(source[key]?.toString()??'')??0;

  Widget _taskDashboard(){
    if(!_canManageTasks||_dashboard==null)return const SizedBox.shrink();
    return Padding(
      padding:const EdgeInsets.fromLTRB(20,4,20,12),
      child:FutureBuilder<Map<String,dynamic>>(
        future:_dashboard,
        builder:(context,snapshot){
          if(snapshot.hasError)return const Card(child:Padding(
            padding:EdgeInsets.all(12),child:Text('Les indicateurs de supervision sont temporairement indisponibles.')));
          if(!snapshot.hasData)return const LinearProgressIndicator();
          final data=snapshot.data??const <String,dynamic>{};
          final tasks=Map<String,dynamic>.from(data['tasks'] as Map? ?? const {});
          final assignments=Map<String,dynamic>.from(data['assignments'] as Map? ?? const {});
          final pending=_dashboardCount(assignments,'pending');
          final overdue=_dashboardCount(tasks,'overdue');
          final blocked=_dashboardCount(assignments,'blocked');
          return Card(child:Padding(
            padding:const EdgeInsets.all(14),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(children:[
                Expanded(child:Text('Supervision du chantier',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),
                IconButton(tooltip:'Actualiser les indicateurs',onPressed:_refreshDashboard,icon:const Icon(Icons.refresh)),
              ]),
              Wrap(spacing:7,runSpacing:7,children:[
                Chip(avatar:const Icon(Icons.assignment_outlined,size:16),label:Text('${_dashboardCount(tasks,'total')} tâche(s)')),
                Chip(avatar:const Icon(Icons.check_circle_outline,size:16),label:Text('${_dashboardCount(tasks,'completed')} terminée(s)')),
                Chip(avatar:Icon(Icons.schedule,color:overdue>0?Theme.of(context).colorScheme.error:null,size:16),label:Text('$overdue en retard')),
                Chip(avatar:const Icon(Icons.hourglass_top,size:16),label:Text('$pending sans réponse')),
                if(blocked>0)Chip(avatar:Icon(Icons.block,color:Theme.of(context).colorScheme.error,size:16),label:Text('$blocked bloquée(s)')),
              ]),
              Align(alignment:Alignment.centerRight,child:TextButton.icon(
                onPressed:()=>_showTaskDashboardDetails(data),
                icon:const Icon(Icons.analytics_outlined),
                label:const Text('Non-répondants et rendement'),
              )),
            ]),
          ));
        },
      ),
    );
  }

  Future<void> _showTaskDashboardDetails(Map<String,dynamic> data) async {
    final nonresponders=(data['nonresponders'] as List? ?? const [])
        .whereType<Map>().map((r)=>Map<String,dynamic>.from(r)).toList();
    final workers=(data['workers'] as List? ?? const [])
        .whereType<Map>().map((r)=>Map<String,dynamic>.from(r)).toList();
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Suivi des équipes et des réponses'),
      content:SizedBox(width:520,child:SingleChildScrollView(child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
          Text('Personnes n’ayant pas encore répondu (${nonresponders.length})',
            style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w800)),
          if(nonresponders.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('Toutes les affectations ont reçu une première réponse.')),
          for(final row in nonresponders)
            ListTile(
              contentPadding:EdgeInsets.zero,
              leading:const Icon(Icons.notifications_active_outlined),
              title:Text(row['member_name']?.toString()??'Membre'),
              subtitle:Text('${row['task_title']??'Tâche'} · Affectée le ${_date(row['assigned_at']?.toString()??'')}'),
            ),
          const Divider(height:28),
          Text('Indicateurs par membre',
            style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w800)),
          if(workers.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('Aucune affectation enregistrée.')),
          for(final row in workers)
            ListTile(
              contentPadding:EdgeInsets.zero,
              leading:const Icon(Icons.person_outline),
              title:Text(row['member_name']?.toString()??'Membre'),
              subtitle:Text('${row['completed_count']??0}/${row['assigned_count']??0} terminée(s) · ${row['pending_count']??0} en attente · ${row['blocked_count']??0} bloquée(s) · Taux ${row['completion_rate']??0}%'),
            ),
        ],
      ))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Fermer'))],
    ));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SiteAccessSummary>>(
    future: _sites,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _state(
          'Les chantiers n’ont pas pu être chargés.',
          retry: () => setState(() => _sites = _repository.mySiteAccess()),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final sites = snapshot.data!;
      if (sites.isEmpty) {
        return const Center(
          child: Text('Aucun chantier accessible pour le moment.'),
        );
      }
      final selected = _selected ?? sites.first;
      if (_selected == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selected == null) _select(sites.first);
        });
      }
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<SiteAccessSummary>(
                    initialValue: selected,
                    decoration: const InputDecoration(labelText: 'Chantier'),
                    items: sites
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              s.site.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) _select(value);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _canManageTasks ? () => _create(selected) : null,
                  icon: const Icon(Icons.add),
                  label: const Text('Nouvelle tâche'),
                ),
              ],
            ),
          ),
          _taskDashboard(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Liste'), icon: Icon(Icons.view_list_rounded)),
                    ButtonSegment(value: true, label: Text('Chronologie'), icon: Icon(Icons.timeline_rounded)),
                  ],
                  selected: {_showTimeline},
                  onSelectionChanged: (value) => setState(() => _showTimeline = value.first),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Wrap(
              spacing: 7,
              children: [
                ChoiceChip(
                  label: const Text('Toutes les tâches'),
                  selected: _taskFilter == 'all',
                  onSelected: (_) => setState(() => _taskFilter = 'all'),
                ),
                ChoiceChip(
                  label: const Text('Mes tâches'),
                  selected: _taskFilter == 'mine',
                  onSelected: (_) => setState(() => _taskFilter = 'mine'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _tasks == null
                ? const Center(child: CircularProgressIndicator())
                : FutureBuilder<List<SiteTaskSummary>>(
                    future: _tasks,
                    builder: (context, taskSnapshot) {
                      if (taskSnapshot.hasError) {
                        return _state(
                          'Les tâches n’ont pas pu être chargées.',
                          retry: () => _select(selected),
                        );
                      }
                      if (!taskSnapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final tasks = taskSnapshot.data!;
                      final visibleTasks = tasks.where((task) {
                        if (_taskFilter == 'mine') return _myAssignedTaskIds.contains(task.id);
                        return true;
                      }).toList();
                      if (visibleTasks.isEmpty) {
                        return Center(
                          child: Text(
                            tasks.isEmpty
                                ? 'Aucune tâche planifiée sur ce chantier.'
                                : 'Aucune tâche ne correspond à ce filtre.',
                          ),
                        );
                      }
                      if (_showTimeline) return _TaskTimeline(tasks: visibleTasks);
                      return ListView.builder(
                        padding: const EdgeInsets.all(18),
                        itemCount: visibleTasks.length,
                        itemBuilder: (context, index) {
                          final task = visibleTasks[index];
                          final statusLabel = switch (task.status) {
                            'done' => 'Terminée',
                            'in_progress' => 'En cours',
                            'blocked' => 'Bloquée',
                            _ => 'À faire',
                          };
                          final subtitleParts = <String>[
                            statusLabel,
                            'Priorité : ${_priorityLabel(task.priority)}',
                            if (task.startsOn != null) 'Début ${_date(task.startsOn!)}',
                            if (task.dueOn != null) 'Échéance ${_date(task.dueOn!)}',
                            if (task.description?.isNotEmpty == true) task.description!,
                          ];
                          return Card(
                            color: task.id == widget.initialTaskId
                                ? Theme.of(context).colorScheme.secondaryContainer
                                : null,
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Column(
                                children: [
                                  ListTile(
                                    leading: Icon(
                                      task.status == 'done'
                                          ? Icons.task_alt_rounded
                                          : task.status == 'blocked'
                                              ? Icons.block_rounded
                                              : task.status == 'in_progress'
                                                  ? Icons.timelapse_rounded
                                                  : Icons.radio_button_unchecked_rounded,
                                      color: task.status == 'blocked'
                                          ? Theme.of(context).colorScheme.error
                                          : Theme.of(context).colorScheme.primary,
                                    ),
                                    title: Text(task.title,style:const TextStyle(fontWeight:FontWeight.w700)),
                                    subtitle: Text(subtitleParts.join(' · ')),
                                  ),
                                  if (_canManageTasks)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 14, right: 10, bottom: 6),
                                      child: Row(
                                        children: [
                                          IconButton(
                                            tooltip: 'Modifier la tâche',
                                            onPressed: () => _editTask(task),
                                            icon: const Icon(Icons.edit_outlined),
                                          ),
                                          PopupMenuButton<String>(
                                            tooltip: 'Changer la priorité',
                                            onSelected: (value) => _setPriority(task, value),
                                            itemBuilder: (_) => const [
                                              PopupMenuItem(value: 'low', child: Text('Priorité basse')),
                                              PopupMenuItem(value: 'normal', child: Text('Priorité normale')),
                                              PopupMenuItem(value: 'high', child: Text('Priorité élevée')),
                                              PopupMenuItem(value: 'urgent', child: Text('Urgente')),
                                            ],
                                            child: Chip(
                                              avatar: const Icon(Icons.flag_outlined, size: 16),
                                              label: Text(_priorityLabel(task.priority)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 14, right: 10, bottom: 8),
                                    child: Row(children: [
                                      if (_canManageTasks || _myAssignedTaskIds.contains(task.id))
                                        TextButton.icon(
                                          onPressed: () => _showTaskAssignments(task),
                                          icon: const Icon(Icons.fact_check_outlined, size: 17),
                                          label: const Text('Suivi individuel'),
                                        ),
                                      const Spacer(),
                                      if (_canManageTasks)
                                        TextButton.icon(
                                          onPressed: () => _manageTaskAssignments(task),
                                          icon: const Icon(Icons.group_add_outlined, size: 17),
                                          label: const Text('Affecter'),
                                        ),
                                    ]),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );

  Future<void> _create(SiteAccessSummary site) async {
    final title = TextEditingController(),
        description = TextEditingController(),
        start = TextEditingController(),
        due = TextEditingController();
    var priority = 'normal';
    try {
      final key = GlobalKey<FormState>();
      final value = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Planifier une tâche'),
          content: Form(
            key: key,
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: title,
                    autofocus: true,
                    validator: (v) => v == null || v.trim().length < 3
                        ? 'Saisissez un intitulé précis.'
                        : null,
                    decoration: const InputDecoration(labelText: 'Intitulé'),
                  ),
                  TextField(
                    controller: description,
                    decoration: const InputDecoration(
                      labelText: 'Description (facultative)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: priority,
                    decoration: const InputDecoration(labelText: 'Priorité'),
                    items: const [
                      DropdownMenuItem(value: 'low', child: Text('Basse')),
                      DropdownMenuItem(value: 'normal', child: Text('Normale')),
                      DropdownMenuItem(value: 'high', child: Text('Élevée')),
                      DropdownMenuItem(value: 'urgent', child: Text('Urgente')),
                    ],
                    onChanged: (value) => priority = value ?? 'normal',
                  ),
                  TextFormField(
                    controller: start,
                    decoration: const InputDecoration(
                      labelText: 'Date de début (AAAA-MM-JJ, facultative)',
                    ),
                    validator: (v) => v != null && v.isNotEmpty && DateTime.tryParse(v) == null
                        ? 'Utilisez le format AAAA-MM-JJ.'
                        : null,
                  ),
                  TextFormField(
                    controller: due,
                    decoration: const InputDecoration(
                      labelText: 'Échéance (AAAA-MM-JJ, facultative)',
                    ),
                    validator: (v) {
                      if (v != null && v.isNotEmpty && DateTime.tryParse(v) == null) {
                        return 'Utilisez le format AAAA-MM-JJ.';
                      }
                      final startDate=DateTime.tryParse(start.text);
                      final dueDate=DateTime.tryParse(v??'');
                      if(startDate!=null&&dueDate!=null&&startDate.isAfter(dueDate)){
                        return 'L’échéance doit être après la date de début.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (key.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      );
      if (value != true) return;
      await _repository.createTask(
        access: site,
        title: title.text,
        description: description.text,
        startsOn: start.text.isEmpty ? null : start.text,
        dueOn: due.text.isEmpty ? null : due.text,
        priority: priority,
      );
      if (!mounted) return;
      _select(site);
      RenovaFeedback.show(
        context,
        message: 'La tâche a été ajoutée au planning.',
        kind: FeedbackKind.success,
      );
    } catch (_) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message:
              'La tâche n’a pas pu être créée. Vérifiez vos droits et réessayez.',
          kind: FeedbackKind.error,
        );
      }
    } finally {
      title.dispose();
      description.dispose();
      start.dispose();
      due.dispose();
    }
  }


  Future<void> _editTask(SiteTaskSummary task) async {
    final title = TextEditingController(text: task.title);
    final description = TextEditingController(text: task.description ?? '');
    final start = TextEditingController(text: task.startsOn ?? '');
    final due = TextEditingController(text: task.dueOn ?? '');
    var priority = task.priority;
    final form = GlobalKey<FormState>();
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Modifier la tâche'),
            content: Form(
              key: form,
              child: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextFormField(
                      controller: title,
                      autofocus: true,
                      decoration: const InputDecoration(labelText: 'Intitulé'),
                      validator: (value) => value == null || value.trim().length < 3
                          ? 'Saisissez un intitulé précis.'
                          : null,
                    ),
                    TextFormField(
                      controller: description,
                      decoration: const InputDecoration(labelText: 'Description'),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: priority,
                      decoration: const InputDecoration(labelText: 'Priorité'),
                      items: const [
                        DropdownMenuItem(value: 'low', child: Text('Basse')),
                        DropdownMenuItem(value: 'normal', child: Text('Normale')),
                        DropdownMenuItem(value: 'high', child: Text('Élevée')),
                        DropdownMenuItem(value: 'urgent', child: Text('Urgente')),
                      ],
                      onChanged: (value) => setDialogState(() => priority = value ?? 'normal'),
                    ),
                    TextFormField(
                      controller: start,
                      decoration: const InputDecoration(labelText: 'Début (AAAA-MM-JJ)'),
                      validator: (value) => value != null && value.isNotEmpty && DateTime.tryParse(value) == null
                          ? 'Date invalide.'
                          : null,
                    ),
                    TextFormField(
                      controller: due,
                      decoration: const InputDecoration(labelText: 'Échéance (AAAA-MM-JJ)'),
                      validator: (value) {
                        if (value != null && value.isNotEmpty && DateTime.tryParse(value) == null) return 'Date invalide.';
                        final a = DateTime.tryParse(start.text);
                        final b = DateTime.tryParse(value ?? '');
                        if (a != null && b != null && a.isAfter(b)) return 'L’échéance doit suivre le début.';
                        return null;
                      },
                    ),
                  ]),
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Annuler')),
              FilledButton(onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(dialogContext, true);
              }, child: const Text('Enregistrer')),
            ],
          ),
        ),
      );
      if (saved != true) return;
      await _repository.updateTaskDetails(
        taskId: task.id,
        title: title.text,
        description: description.text,
        startsOn: start.text.isEmpty ? null : start.text,
        dueOn: due.text.isEmpty ? null : due.text,
        priority: priority,
      );
      if (!mounted || _selected == null) return;
      _select(_selected!);
      RenovaFeedback.show(context, message: 'La tâche a été mise à jour.', kind: FeedbackKind.success);
    } catch (_) {
      if (mounted) RenovaFeedback.show(context, message: 'La tâche n’a pas pu être modifiée. Vérifiez vos droits et les dates.', kind: FeedbackKind.error);
    } finally {
      title.dispose();
      description.dispose();
      start.dispose();
      due.dispose();
    }
  }

  Future<void> _setPriority(SiteTaskSummary task, String priority) async {
    try {
      await _repository.updateTaskPriority(task.id, priority);
      if (mounted && _selected != null) _select(_selected!);
      if (mounted) {
        RenovaFeedback.show(context, message: 'La priorité de la tâche a été mise à jour.', kind: FeedbackKind.success);
      }
    } catch (_) {
      if (mounted) RenovaFeedback.show(context, message: 'La priorité n’a pas pu être modifiée.', kind: FeedbackKind.error);
    }
  }

  Future<void> _manageTaskAssignments(SiteTaskSummary task) async {
    if (_selected == null) return;
    try {
      final memberRows = await _repository.siteMemberDirectory(_selected!.site.id);
      final teams = await _repository.siteTeams(_selected!.site.id);
      if (!mounted) return;
      final users = memberRows;
      final selectedUsers = <String>{};
      final selectedTeams = <String>{};
      final selectedRoles = <String>{};
      const roleLabels = <String,String>{'engineer':'Ingénieurs','architect':'Architectes','project_manager':'Chefs de projet','site_supervisor':'Chefs de chantier','mason':'Maçons','artisan':'Artisans','technician':'Techniciens','contractor':'Entrepreneurs','supplier':'Fournisseurs','laborer':'Manœuvres','member':'Membres','owner':'Propriétaires / clients','client':'Clients'};
      final result = await showDialog<bool>(context:context,builder:(dialogContext)=>StatefulBuilder(
        builder:(context,refresh)=>AlertDialog(
          title:Text('Affecter · ${task.title}'),
          content:SizedBox(width:460,child:SingleChildScrollView(child:Column(
            mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('Personnes'),
              for(final member in users)
                CheckboxListTile(
                  dense:true,contentPadding:EdgeInsets.zero,
                  value:selectedUsers.contains(member['user_id']),
                  onChanged:(v)=>refresh(()=>v==true?selectedUsers.add(member['user_id'] as String):selectedUsers.remove(member['user_id'] as String)),
                  title:Text(_assignmentMemberName(member)),
                  subtitle:Text(member['role_key']?.toString()??'Membre'),
                ),
              const Divider(),
              const Text('Par rôle sur le chantier'),
              for(final entry in roleLabels.entries)
                CheckboxListTile(
                  dense:true,contentPadding:EdgeInsets.zero,
                  value:selectedRoles.contains(entry.key),
                  onChanged:(v)=>refresh(()=>v==true?selectedRoles.add(entry.key):selectedRoles.remove(entry.key)),
                  title:Text(entry.value),
                ),
              const Divider(),
              const Text('Équipes'),
              for(final team in teams)
                CheckboxListTile(
                  dense:true,contentPadding:EdgeInsets.zero,
                  value:selectedTeams.contains(team['id']),
                  onChanged:(v)=>refresh(()=>v==true?selectedTeams.add(team['id'] as String):selectedTeams.remove(team['id'] as String)),
                  title:Text(team['name']?.toString()??'Équipe'),
                ),
            ],
          ))),
          actions:[
            TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Annuler')),
            FilledButton(onPressed:selectedUsers.isEmpty&&selectedTeams.isEmpty&&selectedRoles.isEmpty?null:()=>Navigator.pop(dialogContext,true),child:const Text('Affecter')),
          ],
        ),
      ));
      if(result!=true)return;
      final count=await _repository.assignSiteTask(taskId:task.id,userIds:selectedUsers.toList(),teamIds:selectedTeams.toList(),roleKeys:selectedRoles.toList());
      _refreshDashboard();
      if(mounted)RenovaFeedback.show(context,message:count==0?'Aucune nouvelle affectation : vérifiez les membres des équipes et les rôles sélectionnés.':'Affectation enregistrée pour $count personne(s).',kind:count==0?FeedbackKind.warning:FeedbackKind.success);
      if(mounted)_showTaskAssignments(task);
    }catch(error){
      if(mounted)RenovaFeedback.show(context,message:error is PostgrestException?error.message:'Les affectations n’ont pas pu être enregistrées.',kind:FeedbackKind.error);
    }
  }

  Future<void> _showTaskAssignments(SiteTaskSummary task) async {
    if(_selected!=null){
      try{
        final directory=await _repository.siteMemberDirectory(_selected!.site.id);
        _siteMemberNames
          ..clear()
          ..addEntries(directory.map((m)=>MapEntry(m['user_id'] as String,m['full_name']?.toString()??'Membre')));
      }catch(_){}
    }
    Future<List<Map<String,dynamic>>> load()=>_repository.taskAssignments(task.id);
    var future=load();
    await showDialog<void>(context:context,builder:(dialogContext)=>StatefulBuilder(builder:(context,refresh)=>AlertDialog(
      title:Text('Suivi individuel · ${task.title}'),
      content:SizedBox(width:460,child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snapshot){
        if(snapshot.hasError)return const Text('Impossible de charger le suivi individuel.');
        if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
        final rows=snapshot.data!;
        if(rows.isEmpty)return const Text('Aucune personne n’a encore été affectée à cette tâche.');
        final pending=rows.where((r)=>r['response_status']=='pending').length;
        final acknowledged=rows.where((r)=>r['response_status']=='acknowledged').length;
        final blocked=rows.where((r)=>r['response_status']=='blocked').length;
        final completed=rows.where((r)=>r['response_status']=='completed').length;
        return SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          Wrap(spacing:6,runSpacing:6,children:[
            Chip(label:Text('${rows.length} affecté(s)')),
            Chip(label:Text('$pending en attente')),
            Chip(label:Text('$acknowledged confirmé(s)')),
            if(blocked>0)Chip(label:Text('$blocked bloqué(s)')),
            Chip(label:Text('$completed terminé(s)')),
          ]),
          if(_canManageTasks&&pending>0)
            Align(alignment:Alignment.centerRight,child:TextButton.icon(
              onPressed:()async{
                try{
                  final count=await _repository.remindSiteTaskAssignees(task.id);
                  if(dialogContext.mounted)RenovaFeedback.show(dialogContext,message:'Rappel envoyé à $count personne(s).',kind:FeedbackKind.success);
                  refresh(()=>future=load());
                }catch(error){
                  if(dialogContext.mounted)RenovaFeedback.show(dialogContext,message:error is PostgrestException?error.message:'Les rappels n’ont pas pu être envoyés.',kind:FeedbackKind.error);
                }
              },
              icon:const Icon(Icons.notifications_active_outlined),
              label:const Text('Relancer les non-répondants'),
            )),
          for(final row in rows)
            ListTile(
              contentPadding:EdgeInsets.zero,
              title:Text(_assignmentMemberName(row)),
              subtitle:Text(_assignmentStatus(row['response_status']?.toString()??'pending')+
                ((row['response_note'] as String?)?.isNotEmpty==true?' · ${row['response_note']}':'')),
              trailing:Row(mainAxisSize:MainAxisSize.min,children:[
                if(row['evidence_path'] is String)
                  IconButton(tooltip:'Consulter la preuve',icon:const Icon(Icons.attach_file),onPressed:()async{
                    try{
                      final url=await _repository.signedTaskEvidence(row['evidence_path'] as String);
                      await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication);
                    }catch(error){
                      if(mounted)RenovaFeedback.show(context,message:'La preuve ne peut pas être ouverte.',kind:FeedbackKind.error);
                    }
                  }),
                if(row['user_id']==widget.client.auth.currentUser?.id && !const {'completed','refused'}.contains(row['response_status']))
                  IconButton(tooltip:'Répondre à la tâche',icon:const Icon(Icons.reply_rounded),onPressed:()async{
                    final updated=await _respondToAssignment(row);
                    if(updated==true)refresh(()=>future=load());
                  }),
              ]),
            ),
        ]));
      })),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Fermer'))],
    )));
  }

  Future<bool> _respondToAssignment(Map<String,dynamic> assignment) async {
    final current=assignment['response_status']?.toString()??'pending';
    var status=switch(current){
      'pending'=>'acknowledged','acknowledged'=>'in_progress',
      'clarification_requested'=>'acknowledged','in_progress'=>'completed',
      'blocked'=>'in_progress',_=>'acknowledged',
    };
    final note=TextEditingController();
    PlatformFile? evidenceFile;
    final options=switch(current){
      'pending'=>const ['acknowledged','refused','clarification_requested'],
      'acknowledged'=>const ['in_progress','blocked','refused','clarification_requested'],
      'clarification_requested'=>const ['acknowledged','refused'],
      'in_progress'=>const ['blocked','completed'],
      'blocked'=>const ['in_progress','refused'],
      _=>const ['acknowledged'],
    };
    final labels=<String,String>{
      'acknowledged':'J’ai reçu et compris','refused':'Refuser la tâche',
      'clarification_requested':'Demander des précisions','in_progress':'Commencer / reprendre',
      'blocked':'Signaler un blocage','completed':'Travail terminé',
    };
    final result=await showDialog<bool>(context:context,builder:(dialogContext)=>StatefulBuilder(builder:(context,refresh)=>AlertDialog(
      title:const Text('Votre réponse à la tâche'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<String>(
          initialValue:status,
          decoration:const InputDecoration(labelText:'Votre réponse'),
          items:[for(final value in options)DropdownMenuItem(value:value,child:Text(labels[value]!))],
          onChanged:(v)=>refresh(()=>status=v??status),
        ),
        const SizedBox(height:10),
        TextField(controller:note,minLines:2,maxLines:4,decoration:InputDecoration(
          labelText:const {'refused','clarification_requested','blocked'}.contains(status)?'Motif obligatoire':'Commentaire (facultatif)')),
        const SizedBox(height:8),
        OutlinedButton.icon(
          onPressed:()async{
            final picked=await FilePicker.platform.pickFiles(
              type:FileType.custom,allowedExtensions:['jpg','jpeg','png','webp','pdf'],withData:true);
            if(picked!=null&&picked.files.isNotEmpty)refresh(()=>evidenceFile=picked.files.single);
          },
          icon:const Icon(Icons.attach_file),label:Text(evidenceFile?.name??'Joindre une preuve (facultatif)'),
        ),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:const Text('Envoyer'))],
    )));
    if(result!=true){note.dispose();return false;}
    try{
      String? evidencePath;
      if(evidenceFile!=null){
        final bytes=evidenceFile!.bytes;
        if(bytes==null)throw const FormatException('La preuve sélectionnée ne peut pas être lue.');
        final ext=(evidenceFile!.extension??'').toLowerCase();
        const types={'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/webp','pdf':'application/pdf'};
        evidencePath=await _repository.uploadTaskEvidence(
          siteId:assignment['site_id'] as String,
          taskId:assignment['task_id'] as String,
          fileName:evidenceFile!.name,mimeType:types[ext]??'',
          bytes:bytes,
        );
      }
      await _repository.respondToAssignedTask(
        assignmentId:assignment['id'] as String,status:status,
        note:note.text.trim().isEmpty?null:note.text.trim(),evidencePath:evidencePath);
      _refreshDashboard();
      if(mounted)RenovaFeedback.show(context,message:'Votre réponse a été enregistrée.',kind:FeedbackKind.success);
      note.dispose();return true;
    }catch(error){
      if(mounted)RenovaFeedback.show(context,message:error is PostgrestException?error.message:error.toString(),kind:FeedbackKind.error);
      note.dispose();return false;
    }
  }

  String _assignmentMemberName(Map<String,dynamic> row) {
    final id=row['user_id']?.toString()??'';
    return row['full_name']?.toString()??_siteMemberNames[id]??(id.length>8?'Membre ${id.substring(0,8)}':'Membre');
  }

  String _assignmentStatus(String value)=>switch(value){
    'pending'=>'En attente de confirmation','acknowledged'=>'Réception confirmée',
    'refused'=>'Refusée','clarification_requested'=>'Précisions demandées',
    'in_progress'=>'En cours','blocked'=>'Bloquée','completed'=>'Terminée',_=>value,
  };

  Widget _state(String message, {required VoidCallback retry}) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Réessayer'),
        ),
      ],
    ),
  );
}

class _TaskTimeline extends StatelessWidget {
  const _TaskTimeline({required this.tasks});
  final List<SiteTaskSummary> tasks;

  @override
  Widget build(BuildContext context) {
    final today=DateTime.now();
    DateTime startFor(SiteTaskSummary task)=>DateTime.tryParse(task.startsOn??task.dueOn??'')??today;
    DateTime endFor(SiteTaskSummary task)=>DateTime.tryParse(task.dueOn??task.startsOn??'')??startFor(task);
    final starts=tasks.map(startFor).toList();
    final ends=tasks.map(endFor).toList();
    final earliest=starts.reduce((a,b)=>a.isBefore(b)?a:b);
    final latest=ends.reduce((a,b)=>a.isAfter(b)?a:b);
    final rangeDays=math.max(1,latest.difference(earliest).inDays+1);
    final colors=Theme.of(context).colorScheme;
    final ordered=[...tasks]..sort((a,b)=>startFor(a).compareTo(startFor(b)));
    return ListView(
      padding:const EdgeInsets.fromLTRB(18,8,18,24),
      children:[
        Padding(
          padding:const EdgeInsets.symmetric(horizontal:4,vertical:8),
          child:Row(children:[
            Text(_date(earliest.toIso8601String()),style:Theme.of(context).textTheme.labelMedium),
            const Spacer(),
            Text(_date(latest.toIso8601String()),style:Theme.of(context).textTheme.labelMedium),
          ]),
        ),
        for(final task in ordered)
          Card(
            child:Padding(
              padding:const EdgeInsets.all(14),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[
                  Expanded(child:Text(task.title,style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w800))),
                  Text(task.status=='done'?'Terminée':task.status=='in_progress'?'En cours':task.status=='blocked'?'Bloquée':'À faire',
                    style:TextStyle(color:task.status=='blocked'?colors.error:colors.primary,fontWeight:FontWeight.w700)),
                ]),
                const SizedBox(height:5),
                Text('${_date(startFor(task).toIso8601String())} → ${_date(endFor(task).toIso8601String())}',
                  style:Theme.of(context).textTheme.bodySmall?.copyWith(color:colors.onSurfaceVariant)),
                const SizedBox(height:10),
                LayoutBuilder(builder:(context,constraints){
                  final offset=math.max(0,startFor(task).difference(earliest).inDays)/rangeDays;
                  final duration=math.max(1,endFor(task).difference(startFor(task)).inDays+1)/rangeDays;
                  final left=(offset*constraints.maxWidth).clamp(0.0,math.max(0.0,constraints.maxWidth-10.0)).toDouble();
                  final width=math.max(10.0,math.min(constraints.maxWidth-left,duration*constraints.maxWidth)).toDouble();
                  final color=task.status=='done'?colors.tertiary:task.status=='blocked'?colors.error:task.status=='in_progress'?colors.primary:colors.secondary;
                  return SizedBox(height:16,child:Stack(children:[
                    Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(color:colors.surfaceContainerHighest,borderRadius:BorderRadius.circular(20)))),
                    Positioned(left:left,top:0,bottom:0,width:width,child:DecoratedBox(decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(20)))),
                  ]));
                }),
                if(task.description!=null&&task.description!.isNotEmpty)...[
                  const SizedBox(height:6),
                  Text(task.description!,style:Theme.of(context).textTheme.bodySmall),
                ],
              ]),
            ),
          ),
      ],
    );
  }
}

String _priorityLabel(String priority) => switch (priority) {
  'low' => 'Basse',
  'high' => 'Élevée',
  'urgent' => 'Urgente',
  _ => 'Normale',
};

String _date(String value) {
  final d = DateTime.tryParse(value);
  return d == null
      ? value
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
