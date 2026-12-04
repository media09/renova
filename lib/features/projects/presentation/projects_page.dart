import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/feedback/renova_feedback.dart';
import '../data/workspace_repository.dart';
import '../../owner_portal/site_reports_page.dart';
import 'site_invitations_page.dart';
import 'site_collaboration_page.dart';

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key, required this.client});
  final SupabaseClient client;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  late final WorkspaceRepository _repository = WorkspaceRepository(
    widget.client,
  );
  late Future<List<OrganizationSummary>> _organizations = _repository
      .organizations();
  String? _selectedOrganizationId;
  bool _creatingOrganization = false;

  void _reloadOrganizations({String? selectId}) {
    setState(() {
      _selectedOrganizationId = selectId ?? _selectedOrganizationId;
      _organizations = _repository.organizations();
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(22, 26, 22, 40),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: FutureBuilder<List<OrganizationSummary>>(
          future: _organizations,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _LoadError(onRetry: _reloadOrganizations);
            }
            if (!snapshot.hasData) {
              return const _LoadingContent(
                label: 'Chargement de vos organisations…',
              );
            }
            final organizations = snapshot.data!;
            if (organizations.isEmpty) {
              return _NoOrganization(onCreate: _createOrganization);
            }
            final selected =
                organizations
                    .where((item) => item.id == _selectedOrganizationId)
                    .firstOrNull ??
                organizations.first;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GESTION DE PROJETS',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Projets et chantiers',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Les données affichées proviennent des organisations auxquelles votre compte a accès.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SiteInvitationsPage(client: widget.client),
                      ),
                    ),
                    icon: const Icon(Icons.group_add_outlined),
                    label: const Text('Rejoindre un chantier / Mes invitations'),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(selected.id),
                        initialValue: selected.id,
                        decoration: const InputDecoration(
                          labelText: 'Organisation',
                          prefixIcon: Icon(Icons.business_outlined),
                        ),
                        items: organizations
                            .map(
                              (organization) => DropdownMenuItem(
                                value: organization.id,
                                child: Text(
                                  organization.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _selectedOrganizationId = value),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filledTonal(
                      onPressed: _createOrganization,
                      tooltip: 'Créer une organisation',
                      icon: const Icon(Icons.add_business_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _OrganizationProjects(
                  repository: _repository,
                  organization: selected,
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Future<void> _createOrganization() async {
    if (_creatingOrganization) return;
    final name = TextEditingController();
    final city = TextEditingController();
    var type = 'company';
    final formKey = GlobalKey<FormState>();
    setState(() => _creatingOrganization = true);
    try {
      final values = await showDialog<Map<String, String>?>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, refresh) => AlertDialog(
            title: const Text('Créer une organisation'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    autofocus: true,
                    validator: (value) =>
                        value == null || value.trim().length < 2
                        ? 'Saisissez un nom valide.'
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Nom de l’organisation',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'company',
                        child: Text('Entreprise'),
                      ),
                      DropdownMenuItem(
                        value: 'independent',
                        child: Text('Professionnel indépendant'),
                      ),
                      DropdownMenuItem(
                        value: 'supplier',
                        child: Text('Fournisseur'),
                      ),
                      DropdownMenuItem(
                        value: 'association',
                        child: Text('Association'),
                      ),
                    ],
                    onChanged: (value) =>
                        refresh(() => type = value ?? 'company'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: city,
                    decoration: const InputDecoration(
                      labelText: 'Ville (facultatif)',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(dialogContext, {
                      'name': name.text.trim(),
                      'type': type,
                      'city': city.text.trim(),
                    });
                  }
                },
                child: const Text('Créer'),
              ),
            ],
          ),
        ),
      );
      if (values == null) return;
      final organization = await _repository.createOrganization(
        name: values['name']!,
        type: values['type']!,
        city: values['city'],
      );
      if (!mounted) return;
      _reloadOrganizations(selectId: organization.id);
      RenovaFeedback.show(
        context,
        message: 'L’organisation « ${organization.name} » est créée.',
        kind: FeedbackKind.success,
      );
    } catch (error) {
      if (mounted) {
        final message = error is PostgrestException && error.code == '42501'
            ? 'Le serveur a refusé la création. Vérifiez votre session puis réessayez. Si le problème persiste, contactez le support.'
            : _errorMessage(error);
        RenovaFeedback.show(
          context,
          message: message,
          kind: FeedbackKind.error,
        );
      }
    } finally {
      name.dispose();
      city.dispose();
      if (mounted) setState(() => _creatingOrganization = false);
    }
  }
}

class _OrganizationProjects extends StatefulWidget {
  const _OrganizationProjects({
    required this.repository,
    required this.organization,
  });
  final WorkspaceRepository repository;
  final OrganizationSummary organization;
  @override
  State<_OrganizationProjects> createState() => _OrganizationProjectsState();
}

class _OrganizationProjectsState extends State<_OrganizationProjects> {
  late Future<List<ProjectSummary>> _projects = widget.repository.projects(
    widget.organization.id,
  );

  @override
  void didUpdateWidget(covariant _OrganizationProjects oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.organization.id != widget.organization.id) {
      _projects = widget.repository.projects(widget.organization.id);
    }
  }

  void _reload() => setState(
    () => _projects = widget.repository.projects(widget.organization.id),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ProjectSummary>>(
    future: _projects,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _LoadError(onRetry: _reload);
      if (!snapshot.hasData) {
        return const _LoadingContent(label: 'Chargement des projets…');
      }
      final projects = snapshot.data!;
      if (projects.isEmpty) {
        return _EmptyProjects(
          canCreate: widget.organization.canManageProjects,
          onCreate: _createProject,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Projets (${projects.length})',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.organization.canManageProjects)
                FilledButton.icon(
                  onPressed: _createProject,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nouveau projet'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final project in projects) ...[
            _ProjectCard(
              project: project,
              organization: widget.organization,
              repository: widget.repository,
            ),
            const SizedBox(height: 10),
          ],
        ],
      );
    },
  );

  Future<void> _createProject() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final budget = TextEditingController();
    final formKey = GlobalKey<FormState>();
    try {
      final values = await showDialog<Map<String, String>?>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Nouveau projet'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  autofocus: true,
                  validator: (value) => value == null || value.trim().length < 2
                      ? 'Saisissez un nom valide.'
                      : null,
                  decoration: const InputDecoration(labelText: 'Nom du projet'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: description,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (facultatif)',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: budget,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    final parsed = num.tryParse(
                      value.trim().replaceAll(',', '.'),
                    );
                    return parsed == null || parsed < 0
                        ? 'Saisissez un budget valide.'
                        : null;
                  },
                  decoration: const InputDecoration(
                    labelText: 'Budget prévisionnel (FCFA)',
                    prefixIcon: Icon(Icons.payments_outlined),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, {
                    'name': name.text.trim(),
                    'description': description.text.trim(),
                    'budget': budget.text.trim(),
                  });
                }
              },
              child: const Text('Créer le projet'),
            ),
          ],
        ),
      );
      if (values == null) return;
      final budgetText = values['budget']!;
      final project = await widget.repository.createProject(
        organization: widget.organization,
        name: values['name']!,
        description: values['description'],
        budget: budgetText.isEmpty
            ? null
            : num.parse(budgetText.replaceAll(',', '.')),
      );
      if (!mounted) return;
      _reload();
      RenovaFeedback.show(
        context,
        message: 'Le projet « ${project.name} » est créé.',
        kind: FeedbackKind.success,
      );
    } catch (error) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: _errorMessage(error),
          kind: FeedbackKind.error,
        );
      }
    } finally {
      name.dispose();
      description.dispose();
      budget.dispose();
    }
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.organization,
    required this.repository,
  });
  final ProjectSummary project;
  final OrganizationSummary organization;
  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProjectSitesPage(
              project: project,
              organization: organization,
              repository: repository,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.apartment_outlined, color: colors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      project.description?.isNotEmpty == true
                          ? project.description!
                          : 'Aucune description',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _projectStatus(project.status),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (project.budget != null)
                    Text(
                      '${_formatMoney(project.budget!)} FCFA',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class ProjectSitesPage extends StatefulWidget {
  const ProjectSitesPage({
    super.key,
    required this.project,
    required this.organization,
    required this.repository,
  });
  final ProjectSummary project;
  final OrganizationSummary organization;
  final WorkspaceRepository repository;
  @override
  State<ProjectSitesPage> createState() => _ProjectSitesPageState();
}

class _ProjectSitesPageState extends State<ProjectSitesPage> {
  final Map<String,Future<bool>> _invitePermissions = {};
  late Future<List<ConstructionSiteSummary>> _sites = widget.repository.sites(
    widget.project.id,
  );
  void _reload() =>
      setState(() => _sites = widget.repository.sites(widget.project.id));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.project.name)),
    floatingActionButton: widget.organization.canManageProjects
        ? FloatingActionButton.extended(
            onPressed: _createSite,
            icon: const Icon(Icons.add),
            label: const Text('Ajouter un chantier'),
          )
        : null,
    body: FutureBuilder<List<ConstructionSiteSummary>>(
      future: _sites,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _LoadError(onRetry: _reload);
        if (!snapshot.hasData) {
          return const _LoadingContent(label: 'Chargement des chantiers…');
        }
        final sites = snapshot.data!;
        if (sites.isEmpty) {
          return _EmptySites(
            canCreate: widget.organization.canManageProjects,
            onCreate: _createSite,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Chantiers du projet',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            for (final site in sites)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.construction_outlined),
                  ),
                  title: Text(site.name),
                  subtitle: Text(
                    [site.city, site.address]
                        .whereType<String>()
                        .where((value) => value.isNotEmpty)
                        .join(' · ')
                        .ifEmpty('Adresse non renseignée'),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_siteStatus(site.status)),
                      IconButton(
                        tooltip: 'Gestion du chantier, équipes et discussions',
                        onPressed: () => _openCollaboration(site),
                        icon: const Icon(Icons.tune_rounded),
                      ),
                      FutureBuilder<bool>(
                        future: _invitePermissions.putIfAbsent(
                          site.id, () => widget.repository.canManageSiteMembers(site.id),
                        ),
                        builder: (context, permission) => permission.data == true
                          ? IconButton(
                              tooltip: 'Inviter un membre',
                              onPressed: () => _inviteOwner(site),
                              icon: const Icon(Icons.person_add_alt_1_outlined),
                            )
                          : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  onTap: () => _openSiteReports(site),
                ),
              ),
          ],
        );
      },
    ),
  );

  Future<void> _openCollaboration(ConstructionSiteSummary site) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SiteCollaborationPage(
          client: Supabase.instance.client,
          repository: widget.repository,
          site: site,
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _createSite() async {
    final name = TextEditingController();
    final address = TextEditingController();
    final city = TextEditingController();
    final formKey = GlobalKey<FormState>();
    try {
      final values = await showDialog<Map<String, String>?>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Ajouter un chantier'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  autofocus: true,
                  validator: (value) => value == null || value.trim().length < 2
                      ? 'Saisissez un nom valide.'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Nom du chantier',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: city,
                  decoration: const InputDecoration(
                    labelText: 'Ville (facultatif)',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: address,
                  decoration: const InputDecoration(
                    labelText: 'Adresse (facultatif)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, {
                    'name': name.text.trim(),
                    'city': city.text.trim(),
                    'address': address.text.trim(),
                  });
                }
              },
              child: const Text('Créer le chantier'),
            ),
          ],
        ),
      );
      if (values == null) return;
      final site = await widget.repository.createSite(
        project: widget.project,
        name: values['name']!,
        city: values['city'],
        address: values['address'],
      );
      if (!mounted) return;
      _reload();
      RenovaFeedback.show(
        context,
        message: 'Le chantier « ${site.name} » est créé.',
        kind: FeedbackKind.success,
      );
    } catch (error) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: _errorMessage(error),
          kind: FeedbackKind.error,
        );
      }
    } finally {
      name.dispose();
      address.dispose();
      city.dispose();
    }
  }

  Future<void> _inviteOwner(ConstructionSiteSummary site) async {
    var isPrimary = false;
    try { isPrimary = await Supabase.instance.client.rpc('is_site_primary_admin',params:{'p_site_id':site.id}) == true; } catch (_) {}
    if (!mounted) return;
    final email = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var role = isPrimary ? 'owner' : 'member';
    var canViewFinances = false;
    var canViewDocuments = true;
    var canPostObservations = false;
    final permissions = <String>{};
    const availablePermissions = <String, String>{
      'tasks.manage': 'Gérer les tâches',
      'teams.manage': 'Gérer les équipes',
      'members.manage': 'Gérer les membres',
      'reports.publish': 'Publier les rapports',
      'chat.post': 'Participer aux discussions',
      'documents.manage': 'Gérer les documents',
      'finance.read': 'Consulter les finances',
    };
    try {
      final values = await showDialog<Map<String, Object>?>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, refresh) => AlertDialog(
            title: const Text('Inviter sur le chantier'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Chantier : ${site.name}'),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: email,
                    autofocus: true,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) => value != null && RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim())
                        ? null : 'Saisissez une adresse e-mail valide.',
                    decoration: const InputDecoration(labelText: 'Adresse e-mail'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Rôle sur le chantier'),
                    items: isPrimary ? const [
                      DropdownMenuItem(value:'owner',child:Text('Propriétaire / Client')),
                      DropdownMenuItem(value:'engineer',child:Text('Ingénieur')),
                      DropdownMenuItem(value:'architect',child:Text('Architecte')),
                      DropdownMenuItem(value:'project_manager',child:Text('Chef de projet')),
                      DropdownMenuItem(value:'site_supervisor',child:Text('Chef de chantier')),
                      DropdownMenuItem(value:'mason',child:Text('Maçon')),
                      DropdownMenuItem(value:'artisan',child:Text('Artisan')),
                      DropdownMenuItem(value:'technician',child:Text('Technicien')),
                      DropdownMenuItem(value:'contractor',child:Text('Entrepreneur')),
                      DropdownMenuItem(value:'supplier',child:Text('Fournisseur')),
                      DropdownMenuItem(value:'laborer',child:Text('Manœuvre')),
                      DropdownMenuItem(value:'member',child:Text('Membre')),
                    ] : const [
                      DropdownMenuItem(value:'member',child:Text('Membre')),
                      DropdownMenuItem(value:'laborer',child:Text('Manœuvre')),
                      DropdownMenuItem(value:'client',child:Text('Client')),
                    ],
                    onChanged:(value)=>refresh(()=>role=value??'member'),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,value:canViewDocuments,
                    onChanged:(v)=>refresh(()=>canViewDocuments=v??false),
                    title:const Text('Consulter les documents'),
                    controlAffinity:ListTileControlAffinity.leading),
                  if (isPrimary) CheckboxListTile(
                    contentPadding: EdgeInsets.zero,value:canPostObservations,
                    onChanged:(v)=>refresh(()=>canPostObservations=v??false),
                    title:const Text('Publier des observations'),
                    controlAffinity:ListTileControlAffinity.leading),
                  if (isPrimary) CheckboxListTile(
                    contentPadding: EdgeInsets.zero,value:canViewFinances,
                    onChanged:(v)=>refresh(()=>canViewFinances=v??false),
                    title:const Text('Consulter les finances'),
                    controlAffinity:ListTileControlAffinity.leading),
                  if (isPrimary) const Divider(),
                  if (isPrimary) Align(alignment:Alignment.centerLeft,child:Text('Permissions supplémentaires',
                    style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w700))),
                  if (isPrimary) for(final entry in availablePermissions.entries)
                    CheckboxListTile(
                      dense:true,contentPadding:EdgeInsets.zero,
                      value:permissions.contains(entry.key),
                      onChanged:(v)=>refresh(()=>v==true?permissions.add(entry.key):permissions.remove(entry.key)),
                      title:Text(entry.value),controlAffinity:ListTileControlAffinity.leading),
                ]),
              ),
            ),
            actions:[
              TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Annuler')),
              FilledButton(onPressed:(){
                if(formKey.currentState!.validate()) Navigator.pop(dialogContext,{
                  'email':email.text.trim(),'role':role,'finance':canViewFinances,
                  'documents':canViewDocuments,'observations':canPostObservations,
                  'permissions':permissions.toList(),
                });
              },child:const Text('Créer l’invitation')),
            ],
          ),
        ),
      );
      if(values==null)return;
      final result=await widget.repository.createSiteInvitation(
        siteId:site.id,email:values['email']! as String,role:values['role']! as String,
        canViewFinances:values['finance']! as bool,
        canViewDocuments:values['documents']! as bool,
        canPostObservations:values['observations']! as bool,
        permissionKeys:(values['permissions']! as List).cast<String>(),
      );
      if(!mounted)return;
      final existing=result['existingAccount']==true;
      final code=result['invitationCode'] as String?;
      await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
        title:Text(existing?'Invitation envoyée':'Code d’invitation créé'),
        content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(existing
            ? 'Cette adresse possède déjà un compte RENOVA. Une invitation a été déposée dans son compte. La personne devra accepter avant d’accéder au chantier.'
            : 'Transmettez ce code à la personne invitée. Elle devra créer son compte avec exactement cette adresse e-mail, puis ouvrir « Rejoindre un chantier ». Le code expire dans 7 jours et ne peut être utilisé qu’une fois.'),
          if(code!=null)...[const SizedBox(height:14),SelectableText(code,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800,letterSpacing:1.1))],
        ]),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Fermer')),
          if(code!=null)FilledButton.icon(onPressed:()async{
            await Clipboard.setData(ClipboardData(text:code));
            if(dialogContext.mounted)Navigator.pop(dialogContext);
            if(mounted)RenovaFeedback.show(context,message:'Code copié.',kind:FeedbackKind.success);
          },icon:const Icon(Icons.copy),label:const Text('Copier le code')),
        ],
      ));
    }catch(error){
      if(mounted)RenovaFeedback.show(context,message:_errorMessage(error),kind:FeedbackKind.error);
    }finally{email.dispose();}
  }

  Future<void> _openSiteReports(ConstructionSiteSummary site) async {
    try {
      final access = await widget.repository.siteAccess(site.id);
      if (access == null) {
        if (mounted) {
          RenovaFeedback.show(
            context,
            message: 'Votre accès à ce chantier n’est plus actif.',
            kind: FeedbackKind.error,
          );
        }
        return;
      }
      if (mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SiteReportsPage(
              client: Supabase.instance.client,
              repository: widget.repository,
              access: access,
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: _errorMessage(error),
          kind: FeedbackKind.error,
        );
      }
    }
  }
}

class _NoOrganization extends StatelessWidget {
  const _NoOrganization({required this.onCreate});
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => _EmptyState(
    icon: Icons.business_outlined,
    title: 'Votre espace commence ici',
    message:
        'Créez votre entreprise ou votre espace professionnel indépendant pour organiser vos projets et chantiers.',
    actionLabel: 'Créer mon organisation',
    onAction: onCreate,
  );
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects({required this.canCreate, required this.onCreate});
  final bool canCreate;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => _EmptyState(
    icon: Icons.folder_open_outlined,
    title: 'Aucun projet pour le moment',
    message: canCreate
        ? 'Créez un projet pour y regrouper les chantiers, étapes et équipes concernés.'
        : 'Un responsable de votre organisation peut créer le premier projet.',
    actionLabel: canCreate ? 'Créer un projet' : null,
    onAction: onCreate,
  );
}

class _EmptySites extends StatelessWidget {
  const _EmptySites({required this.canCreate, required this.onCreate});
  final bool canCreate;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => _EmptyState(
    icon: Icons.construction_outlined,
    title: 'Aucun chantier associé',
    message: canCreate
        ? 'Ajoutez le premier chantier à ce projet.'
        : 'Aucun chantier n’est encore associé à ce projet.',
    actionLabel: canCreate ? 'Ajouter un chantier' : null,
    onAction: onCreate,
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    required this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(icon, size: 42, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    ),
  );
}

class _LoadingContent extends StatelessWidget {
  const _LoadingContent({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 100),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(label),
        ],
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => _EmptyState(
    icon: Icons.cloud_off_outlined,
    title: 'Chargement impossible',
    message:
        'Les données n’ont pas pu être récupérées. Vérifiez votre connexion et vos autorisations.',
    actionLabel: 'Réessayer',
    onAction: onRetry,
  );
}

String _errorMessage(Object error) {
  if (error is PostgrestException && error.code == '42501') {
    return 'Votre rôle ne permet pas cette action. Demandez l’accès à un administrateur.';
  }
  if (error is AuthException) {
    return 'Votre session a expiré. Reconnectez-vous puis réessayez.';
  }
  if (error is PostgrestException && error.code == '23505') {
    return 'Cet élément existe déjà.';
  }
  return 'L’enregistrement a échoué. Vérifiez les informations et réessayez.';
}

String _projectStatus(String status) => switch (status) {
  'planning' => 'Planification',
  'active' => 'En cours',
  'on_hold' => 'En pause',
  'completed' => 'Terminé',
  'cancelled' => 'Annulé',
  _ => 'Inconnu',
};
String _siteStatus(String status) => switch (status) {
  'planned' => 'Prévu',
  'active' => 'En cours',
  'paused' => 'En pause',
  'completed' => 'Terminé',
  'archived' => 'Archivé',
  _ => 'Inconnu',
};
String _formatMoney(num value) => value
    .toStringAsFixed(0)
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
