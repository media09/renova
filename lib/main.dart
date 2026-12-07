import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/notifications/push_notification_service.dart';

import 'core/config/supabase_config.dart';
import 'core/feedback/renova_feedback.dart';
import 'core/routing/invitation_link_handler.dart';
import 'core/theme/renova_theme.dart';
import 'features/calculators/calculator_toolkit_page.dart';
import 'features/takeoff/quantity_workspace_page.dart';
import 'features/takeoff/offline_quantity_calculator_page.dart';
import 'features/workbench/renova_learning_workbench_page.dart';
import 'features/authentication/authentication_gate.dart';
import 'features/authentication/authentication_page.dart';
import 'features/projects/presentation/projects_page.dart';
import 'features/owner_portal/owner_portal_page.dart';
import 'features/owner_portal/site_reports_page.dart';
import 'features/projects/presentation/site_tasks_page.dart';
import 'features/projects/presentation/site_collaboration_page.dart';
import 'features/projects/presentation/site_invitations_page.dart';
import 'features/business/business_workspace_page.dart';
import 'features/sales/sales_workspace_page.dart';
import 'features/notifications/notifications_page.dart';
import 'features/projects/data/workspace_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SupabaseClient? client;
  String? initializationError;
  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
      client = Supabase.instance.client;
    } catch (error) {
      initializationError = error.toString();
    }
  }
  await PushNotificationService.initialize(client);
  runApp(RenovaApp(client: client, initializationError: initializationError));
}

class RenovaApp extends StatelessWidget {
  const RenovaApp({super.key, this.client, this.initializationError});
  final SupabaseClient? client;
  final String? initializationError;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'RENOVA',
    debugShowCheckedModeBanner: false,
    theme: RenovaTheme.light,
    darkTheme: RenovaTheme.dark,
    themeMode: ThemeMode.system,
    home: client == null
        ? AuthenticationPage(configurationMessage: initializationError)
        : InvitationLinkHandler(
            client: client!,
            child: AuthenticationGate(client: client!),
          ),
  );
}

class RenovaHomePage extends StatefulWidget {
  const RenovaHomePage({super.key, this.client});
  final SupabaseClient? client;

  @override
  State<RenovaHomePage> createState() => _RenovaHomePageState();
}

class _RenovaHomePageState extends State<RenovaHomePage> {
  int _selectedIndex = 0;
  Future<bool>? _ownerOnlyMode;

  Future<bool> _resolveOwnerOnlyMode() async {
    final client = widget.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return false;
    final profile = await client
        .from('profiles')
        .select('professional_category')
        .eq('id', userId)
        .maybeSingle();
    final category = (profile?['professional_category'] as String? ??
            client.auth.currentUser?.userMetadata?['professional_category'] as String? ??
            'other')
        .trim()
        .toLowerCase();

    // An explicit owner/client account always receives the owner-only shell.
    if (const {'owner', 'client'}.contains(category)) return true;

    // A company member/administrator is a professional workspace user;
    // organization role "owner" must not be confused with a site owner.
    final organizations = await WorkspaceRepository(client).organizations();
    if (organizations.isNotEmpty) return false;

    // For accounts created through an invitation, the active site role is
    // authoritative when no professional organization is attached.
    final siteAccess = await WorkspaceRepository(client).mySiteAccess();
    final ownerAccess = siteAccess.any(
      (site) => const {'owner', 'client'}.contains(site.roleKey),
    );
    final professionalAccess = siteAccess.any(
      (site) => !const {'owner', 'client'}.contains(site.roleKey),
    );
    return ownerAccess && !professionalAccess;
  }

  Future<void> _openCalculationQuotation(List<Map<String,dynamic>> lines) async {
    final client=widget.client;
    if(client==null){
      RenovaFeedback.show(context,message:'Connectez-vous pour transférer les calculs vers un devis.',kind:FeedbackKind.error);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder:(_)=>SalesWorkspacePage(client:client,initialLines:lines),
    ));
  }

  @override
  void initState() {
    super.initState();
    PushNotificationService.setNotificationOpenHandler(_handlePushOpened);
    _ownerOnlyMode = _resolveOwnerOnlyMode();
  }

  @override
  void dispose() {
    PushNotificationService.clearNotificationOpenHandler();
    super.dispose();
  }

  Future<void> _handlePushOpened(Map<String,dynamic> data) async {
    final client=widget.client;
    if(client==null||!mounted)return;
    final repository=WorkspaceRepository(client);
    final siteId=data['site_id']?.toString();
    final taskId=data['task_id']?.toString();
    final conversationId=data['conversation_id']?.toString();
    final category=data['category']?.toString()??'';
    if(category=='site_invitation'||category=='site_invitation_revoked'){
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder:(_)=>SiteInvitationsPage(client:client),
      ));
      return;
    }
    if(taskId!=null&&siteId!=null){
      final ownerOnly = await (_ownerOnlyMode ??= _resolveOwnerOnlyMode());
      if (!mounted) return;
      if (ownerOnly) {
        final access = await repository.siteAccess(siteId);
        if (!mounted) return;
        if (access != null) {
          await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => SiteReportsPage(
              client: client,
              repository: repository,
              access: access,
              ownerMode: true,
            ),
          ));
        }
      } else {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder:(_)=>SiteTasksPage(client:client,initialSiteId:siteId,initialTaskId:taskId),
        ));
      }
      return;
    }
    if(siteId!=null){
      final access=await repository.mySiteAccess();
      if(!mounted)return;
      final match=access.where((item)=>item.site.id==siteId);
      if(match.isNotEmpty){
        final ownerOnly = await (_ownerOnlyMode ??= _resolveOwnerOnlyMode());
        if (!mounted) return;
        final isChatNotification = conversationId != null || category.startsWith('chat_');
        final isProfessionalManagementNotification =
            category=='site_completed' ||
            category=='site_reopened' ||
            category=='site_role_changed' ||
            category=='site_status_changed' ||
            category=='site_permissions_changed' ||
            category=='site_invitation_declined' ||
            category=='site_team_member_added' ||
            category=='site_team_member_removed' ||
            category=='site_team_role_changed';
        if (isChatNotification) {
          await Navigator.of(context).push(MaterialPageRoute<void>(
            builder:(_)=>SiteCollaborationPage(
              client:client,
              repository:repository,
              site:match.first.site,
              initialConversationId:conversationId,
              chatOnly:true,
            ),
          ));
        } else if (isProfessionalManagementNotification && !ownerOnly) {
          await Navigator.of(context).push(MaterialPageRoute<void>(
            builder:(_)=>SiteCollaborationPage(
              client:client,
              repository:repository,
              site:match.first.site,
              initialConversationId:conversationId,
            ),
          ));
        } else {
          await Navigator.of(context).push(MaterialPageRoute<void>(
            builder:(_)=>SiteReportsPage(
              client:client,
              repository:repository,
              access:match.first,
              ownerMode:ownerOnly,
            ),
          ));
        }
        return;
      }
    }
    final organizations=await repository.organizations();
    if(!mounted)return;
    OrganizationSummary? organization;
    final organizationId=data['organization_id']?.toString();
    if(organizationId!=null){
      for(final item in organizations){if(item.id==organizationId){organization=item;break;}}
    }
    organization??=organizations.isEmpty?null:organizations.first;
    if(organization!=null){
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder:(_)=>NotificationsPage(client:client,organization:organization!),
      ));
    }else{
      RenovaFeedback.show(context,message:'Notification reçue. Ouvrez vos notifications pour consulter les détails.',kind:FeedbackKind.information);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.client == null) return _buildWorkspace(context);
    return FutureBuilder<bool>(
      future: _ownerOnlyMode,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_outline_rounded, size: 42),
                      const SizedBox(height: 16),
                      Text(
                        'Espace sécurisé indisponible',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'RENOVA ne peut pas vérifier votre rôle. Pour protéger vos accès, aucun espace professionnel ne sera ouvert avant la vérification.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: () => setState(
                          () => _ownerOnlyMode = _resolveOwnerOnlyMode(),
                        ),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Réessayer'),
                      ),
                      TextButton(
                        onPressed: () => widget.client!.auth.signOut(),
                        child: const Text('Se déconnecter'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        if (snapshot.data == true) {
          return _OwnerOnlyShell(client: widget.client!);
        }
        // If the role lookup fails, keep the normal workspace reachable.
        return _buildWorkspace(context);
      },
    );
  }

  Widget _buildWorkspace(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 850;
    final currentPage = switch (_selectedIndex) {
      0 => _DashboardContent(
        client: widget.client,
        onOpenCalculators: () => setState(() => _selectedIndex = 1),
        onOpenProjects: () => setState(() => _selectedIndex = 2),
        onOpenOwnerPortal: () => setState(() => _selectedIndex = 3),
        onOpenPlanning: () => setState(() => _selectedIndex = 4),
        onOpenManagement: () => setState(() => _selectedIndex = 5),
      ),
      1 => CalculatorToolkitPage(onAddToQuotation: _openCalculationQuotation),
      6 => _ToolsHubPage(client: widget.client),
      2 => widget.client == null
          ? const Center(child: Text('Connectez votre compte pour consulter vos projets.'))
          : ProjectsPage(client: widget.client!),
      3 => widget.client == null
          ? const Center(child: Text('Connectez votre compte pour consulter vos chantiers partagés.'))
          : OwnerPortalPage(client: widget.client!),
      4 => widget.client == null
          ? const Center(child: Text('Connectez votre compte pour consulter le planning.'))
          : SiteTasksPage(client: widget.client!),
      _ => widget.client == null
          ? const Center(child: Text('Connectez votre compte pour accéder à la gestion de votre entreprise.'))
          : BusinessWorkspacePage(client: widget.client!),
    };

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (isWide)
              _SideNavigation(selectedIndex: _selectedIndex, onSelect: _select),
            Expanded(
              child: Column(
                children: [
                  _TopBar(isWide: isWide),
                  Expanded(child: currentPage),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _select,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_rounded),
                  label: 'Accueil',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calculate_outlined),
                  label: 'Calculs',
                ),
                NavigationDestination(
                  icon: Icon(Icons.folder_outlined),
                  label: 'Projets',
                ),
                NavigationDestination(
                  icon: Icon(Icons.home_work_outlined),
                  label: 'Portail',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_note_outlined),
                  label: 'Planning',
                ),
                NavigationDestination(
                  icon: Icon(Icons.business_center_outlined),
                  label: 'Gestion',
                ),
                NavigationDestination(
                  icon: Icon(Icons.construction_outlined),
                  label: 'Outils',
                ),
              ],
            ),
    );
  }

  void _select(int index) => setState(() => _selectedIndex = index);
}

class _OwnerOnlyShell extends StatelessWidget {
  const _OwnerOnlyShell({required this.client});
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Row(
        children: [
          Icon(Icons.home_work_outlined),
          SizedBox(width: 10),
          Text('Espace propriétaire'),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Rejoindre un chantier',
          icon: const Icon(Icons.add_home_work_outlined),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => SiteInvitationsPage(client: client),
          )),
        ),
        IconButton(
          tooltip: 'Se déconnecter',
          icon: const Icon(Icons.logout_rounded),
          onPressed: () async {
            await client.auth.signOut();
          },
        ),
      ],
    ),
    body: OwnerPortalPage(client: client),
  );
}

class _DashboardContent extends StatefulWidget {
  const _DashboardContent({
    required this.client,
    required this.onOpenCalculators,
    required this.onOpenProjects,
    required this.onOpenOwnerPortal,
    required this.onOpenPlanning,
    required this.onOpenManagement,
  });
  final SupabaseClient? client;
  final VoidCallback onOpenCalculators;
  final VoidCallback onOpenProjects;
  final VoidCallback onOpenOwnerPortal;
  final VoidCallback onOpenPlanning;
  final VoidCallback onOpenManagement;

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  List<OrganizationSummary> _organizations = [];
  List<SiteAccessSummary> _sharedSites = [];
  OrganizationSummary? _organization;
  List<Map<String, dynamic>> _projects = [];
  int _activeSites = 0;
  int _openTasks = 0;
  int _unreadNotifications = 0;
  num _outstandingInvoices = 0;
  num _monthExpenses = 0;
  bool _canViewFinance = false;
  String _greetingName = '';
  String _professionalCategory = 'other';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final client = widget.client;
    if (client == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthException('Session expirée.');
      final profile = await client
          .from('profiles')
          .select('full_name, professional_category')
          .eq('id', user.id)
          .maybeSingle();
      final workspace = WorkspaceRepository(client);
      final organizations = await workspace.organizations();
      final sharedSites = organizations.isEmpty ? await workspace.mySiteAccess() : <SiteAccessSummary>[];
      if (!mounted) return;
      _organizations = organizations;
      _sharedSites = sharedSites;
      if (profile != null) {
        _greetingName = (profile['full_name'] as String? ?? '').trim();
        _professionalCategory = (profile['professional_category'] as String? ?? 'other').trim();
      }
      if (_organization == null ||
          !organizations.any((o) => o.id == _organization!.id)) {
        _organization = organizations.isEmpty ? null : organizations.first;
      }
      await _loadOrganization();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Votre tableau de bord n’a pas pu être actualisé. Vérifiez votre connexion puis réessayez.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadOrganization() async {
    final client = widget.client;
    final organization = _organization;
    if (client == null || organization == null) {
      setState(() {
        _projects = [];
        _activeSites = 0;
        _openTasks = 0;
        _outstandingInvoices = 0;
        _monthExpenses = 0;
        _unreadNotifications = 0;
        _canViewFinance = false;
      });
      return;
    }
    final canViewFinance = await client.rpc(
      'has_organization_permission',
      params: {'p_organization_id': organization.id, 'p_permission': 'finance.read'},
    );
    final results = await Future.wait<dynamic>([
      client
          .from('projects')
          .select('id,name,status,created_at')
          .eq('organization_id', organization.id)
          .order('created_at', ascending: false)
          .limit(5),
      client
          .from('construction_sites')
          .select('id,status')
          .eq('organization_id', organization.id),
      client
          .from('site_tasks')
          .select('id,status')
          .eq('organization_id', organization.id),
      canViewFinance == true
          ? client.from('invoices').select('total,amount_paid,status').eq('organization_id', organization.id)
          : Future.value(<dynamic>[]),
      canViewFinance == true
          ? client.from('expenses').select('amount,expense_date').eq('organization_id', organization.id)
          : Future.value(<dynamic>[]),
      client
          .from('user_notifications')
          .select('id')
          .eq('user_id', client.auth.currentUser!.id)
          .eq('organization_id', organization.id)
          .isFilter('read_at', null),
    ]);
    if (!mounted) return;
    final projects = (results[0] as List)
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final sites = results[1] as List;
    final tasks = results[2] as List;
    final invoices = results[3] as List;
    final expenses = results[4] as List;
    final notifications = results[5] as List;
    final now = DateTime.now();
    final monthExpenses = expenses.fold<num>(0, (sum, row) {
      final date = DateTime.tryParse(row['expense_date'].toString());
      if (date == null || date.year != now.year || date.month != now.month) {
        return sum;
      }
      return sum + (row['amount'] as num);
    });
    final outstanding = invoices.fold<num>(0, (sum, row) {
      final status = row['status'].toString();
      if (!{'issued', 'partially_paid', 'overdue'}.contains(status)) {
        return sum;
      }
      return sum + (row['total'] as num) - (row['amount_paid'] as num);
    });
    setState(() {
      _projects = projects;
      _activeSites = sites.where((s) => s['status'] == 'active').length;
      _openTasks = tasks
          .where((t) => !{'done', 'completed', 'cancelled'}.contains(t['status']))
          .length;
      _outstandingInvoices = outstanding;
      _monthExpenses = monthExpenses;
      _unreadNotifications = notifications.length;
      _canViewFinance = canViewFinance == true;
    });
  }

  Future<void> _selectOrganization(String? id) async {
    if (id == null) return;
    setState(() {
      _organization = _organizations.firstWhere((o) => o.id == id);
      _loading = true;
    });
    try {
      await _loadOrganization();
    } catch (_) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message:
              'Les indicateurs de cette organisation n’ont pas pu être chargés.',
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = constraints.maxWidth < 600 ? 20.0 : 40.0;
        return RefreshIndicator(
          onRefresh: _load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              28,
              horizontalPadding,
              40,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ESPACE DE TRAVAIL',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _greetingName.isEmpty
                          ? 'Construire mieux.\nGérer intelligemment.'
                          : 'Bonjour, $_greetingName',
                      style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Voici la situation réelle de votre activité.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _WelcomeBanner(
                      onOpenCalculators: widget.onOpenCalculators,
                    ),
                    if (widget.client != null && _organization != null) ...[
                      const SizedBox(height: 14),
                      _RoleFocusCard(
                        roleKey: _organization!.roleKey,
                        professionalCategory: _professionalCategory,
                        onOpenProjects: widget.onOpenProjects,
                        onOpenOwnerPortal: widget.onOpenOwnerPortal,
                        onOpenPlanning: widget.onOpenPlanning,
                        onOpenManagement: widget.onOpenManagement,
                      ),
                    ],
                    if (widget.client != null && _organization == null && _sharedSites.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _SharedSitesCard(sites: _sharedSites, onOpen: widget.onOpenOwnerPortal),
                    ],
                    const SizedBox(height: 24),
                    if (widget.client == null)
                      _GuestDashboard(
                        onOpenCalculators: widget.onOpenCalculators,
                        onOpenProjects: widget.onOpenProjects,
                      )
                    else if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      _DashboardMessage(
                        message: _error!,
                        onRetry: _load,
                      )
                    else if (_organizations.isEmpty)
                      _DashboardMessage(
                        message:
                            'Aucune organisation n’est encore associée à votre compte. Créez votre entreprise ou rejoignez une organisation depuis l’espace Gestion.',
                        actionLabel: 'Ouvrir la gestion',
                        onAction: widget.onOpenManagement,
                      )
                    else ...[
                      DropdownButtonFormField<String>(
                        value: _organization?.id,
                        decoration: const InputDecoration(
                          labelText: 'Organisation active',
                          prefixIcon: Icon(Icons.business_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: _organizations
                            .map(
                              (o) => DropdownMenuItem(
                                value: o.id,
                                child: Text(o.name),
                              ),
                            )
                            .toList(),
                        onChanged: _selectOrganization,
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'Indicateurs de votre activité',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, box) {
                          final columns = box.maxWidth > 900
                              ? 4
                              : box.maxWidth > 560
                              ? 2
                              : 1;
                          final width =
                              (box.maxWidth - (columns - 1) * 12) / columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.folder_outlined,
                                  label: 'Projets récents',
                                  value: _projects.length.toString(),
                                  detail: '5 derniers projets affichés',
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.apartment_outlined,
                                  label: 'Chantiers actifs',
                                  value: _activeSites.toString(),
                                  detail: 'Chantiers en cours',
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.task_alt_outlined,
                                  label: 'Tâches ouvertes',
                                  value: _openTasks.toString(),
                                  detail: 'Tâches non clôturées',
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.notifications_active_outlined,
                                  label: 'Notifications',
                                  value: _unreadNotifications.toString(),
                                  detail: 'Non lues · Ouvrir le centre',
                                  onTap: widget.client == null || _organization == null
                                      ? null
                                      : () => Navigator.of(context).push(MaterialPageRoute<void>(
                                          builder: (_) => NotificationsPage(
                                            client: widget.client!,
                                            organization: _organization!,
                                          ),
                                        )),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (_canViewFinance) ...[
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, box) {
                          final columns = box.maxWidth > 700 ? 2 : 1;
                          final width =
                              (box.maxWidth - (columns - 1) * 12) / columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.receipt_long_outlined,
                                  label: 'Créances clients',
                                  value: _money(_outstandingInvoices),
                                  detail: 'Factures restant à encaisser',
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: Icons.payments_outlined,
                                  label: 'Dépenses du mois',
                                  value: _money(_monthExpenses),
                                  detail: 'Dépenses enregistrées ce mois',
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      ],
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Projets récents',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onOpenProjects,
                            child: const Text('Voir les projets'),
                          ),
                        ],
                      ),
                      if (_projects.isEmpty)
                        const _DashboardMessage(
                          message:
                              'Aucun projet enregistré pour cette organisation.',
                        )
                      else
                        ..._projects.map(
                          (project) => Card(
                            child: ListTile(
                              leading: const Icon(Icons.construction_outlined),
                              title: Text(project['name'].toString()),
                              subtitle: Text(
                                'Statut : ' + project['status'].toString(),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: widget.onOpenProjects,
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Accès rapides',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          _ToolCard(
                            icon: Icons.calculate_outlined,
                            title: 'Calculatrices BTP',
                            description:
                                'Estimez les quantités et dimensions de vos ouvrages.',
                            tag: '25 outils',
                            onTap: widget.onOpenCalculators,
                          ),
                          _ToolCard(
                            icon: Icons.business_center_outlined,
                            title: 'Gestion d’entreprise',
                            description:
                                'Comptabilité, devis, factures, stocks et achats.',
                            tag: 'Ouvrir la gestion',
                            onTap: widget.onOpenManagement,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _money(num amount) =>
      amount.toStringAsFixed(0) + ' XAF';
}

class _GuestDashboard extends StatelessWidget {
  const _GuestDashboard({
    required this.onOpenCalculators,
    required this.onOpenProjects,
  });
  final VoidCallback onOpenCalculators;
  final VoidCallback onOpenProjects;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Vos outils', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 14),
      _ToolCard(
        icon: Icons.calculate_outlined,
        title: 'Calculatrices BTP',
        description: 'Estimez les quantités et dimensions de vos ouvrages.',
        tag: '25 outils',
        onTap: onOpenCalculators,
      ),
      const SizedBox(height: 12),
      _ToolCard(
        icon: Icons.folder_open_outlined,
        title: 'Projets',
        description: 'Connectez-vous pour suivre vos projets et chantiers.',
        tag: 'Connexion requise',
        onTap: onOpenProjects,
      ),
      const SizedBox(height: 18),
      const _DashboardMessage(
        message:
            'Connectez votre compte RENOVA pour afficher les données réelles de vos organisations.',
      ),
    ],
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    this.onTap,
  });
  final IconData icon;
  final String label, value, detail;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({
    required this.message,
    this.actionLabel,
    this.onAction,
    this.onRetry,
  });
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction, onRetry;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          if (onAction != null || onRetry != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onAction ?? onRetry,
                child: Text(actionLabel ?? 'Réessayer'),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SharedSitesCard extends StatelessWidget {
  const _SharedSitesCard({required this.sites,required this.onOpen});
  final List<SiteAccessSummary> sites;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors=Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width:48,height:48,
              decoration:BoxDecoration(color:colors.secondary.withValues(alpha:0.18),borderRadius:BorderRadius.circular(15)),
              child:Icon(Icons.home_work_rounded,color:colors.primary,size:25),
            ),
            const SizedBox(width:14),
            Expanded(
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('Vos chantiers partagés',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w900)),
                const SizedBox(height:4),
                Text(
                  sites.length==1
                    ? 'Vous avez accès au chantier « '+sites.first.site.name+' ».'
                    : 'Vous avez accès à '+sites.length.toString()+' chantiers partagés.',
                  style:Theme.of(context).textTheme.bodySmall?.copyWith(color:colors.onSurfaceVariant),
                ),
              ]),
            ),
            const SizedBox(width:10),
            FilledButton.tonal(onPressed:onOpen,child:const Text('Ouvrir le portail')),
          ],
        ),
      ),
    );
  }
}

class _RoleFocusCard extends StatelessWidget {
  const _RoleFocusCard({
    required this.roleKey,
    required this.professionalCategory,
    required this.onOpenProjects,
    required this.onOpenOwnerPortal,
    required this.onOpenPlanning,
    required this.onOpenManagement,
  });
  final String roleKey;
  final String professionalCategory;
  final VoidCallback onOpenProjects;
  final VoidCallback onOpenOwnerPortal;
  final VoidCallback onOpenPlanning;
  final VoidCallback onOpenManagement;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    late final IconData icon;
    late final String title, description, action;
    late final VoidCallback onTap;
    final focusRole = const {'owner', 'admin', 'member'}.contains(roleKey) && professionalCategory != 'other' && professionalCategory != 'company'
        ? professionalCategory
        : roleKey;
    switch (focusRole) {
      case 'accountant':
        icon = Icons.account_balance_wallet_rounded;
        title = 'Votre espace financier';
        description = 'Suivez les factures, les encaissements et les dépenses autorisés pour votre rôle.';
        action = 'Ouvrir la gestion';
        onTap = onOpenManagement;
      case 'procurement':
        icon = Icons.inventory_2_rounded;
        title = 'Achats et approvisionnements';
        description = 'Gardez un œil sur les achats, les fournisseurs et les mouvements de stock.';
        action = 'Gérer les opérations';
        onTap = onOpenManagement;
      case 'site_supervisor':
      case 'site_manager':
      case 'mason':
      case 'artisan':
      case 'technician':
        icon = Icons.construction_rounded;
        title = 'Conduite des travaux';
        description = 'Concentrez-vous sur les chantiers, les tâches et les observations de terrain.';
        action = 'Voir mes tâches';
        onTap = onOpenPlanning;
      case 'engineer':
      case 'architect':
      case 'project_manager':
        icon = Icons.architecture_rounded;
        title = 'Conception et coordination';
        description = 'Retrouvez vos projets, les étapes d’exécution et les points à contrôler.';
        action = 'Voir les projets';
        onTap = onOpenProjects;
      case 'contractor':
        icon = Icons.business_center_rounded;
        title = 'Pilotage de votre entreprise BTP';
        description = 'Coordonnez vos chantiers, vos équipes, vos achats et vos propositions commerciales.';
        action = 'Gérer l’entreprise';
        onTap = onOpenManagement;
      case 'supplier':
        icon = Icons.local_shipping_rounded;
        title = 'Espace fournisseur';
        description = 'Retrouvez les besoins, les matériaux et les opérations d’approvisionnement accessibles.';
        action = 'Ouvrir la gestion';
        onTap = onOpenManagement;
      case 'client':
        icon = Icons.home_work_rounded;
        title = 'Suivi de vos travaux';
        description = 'Consultez les projets auxquels vous êtes associé et les informations partagées.';
        action = 'Ouvrir le portail propriétaire';
        onTap = onOpenOwnerPortal;
      default:
        icon = Icons.business_center_rounded;
        title = 'Vue d’ensemble de votre activité';
        description = 'Pilotez les équipes, les projets et les opérations de votre organisation.';
        action = 'Gérer l’entreprise';
        onTap = onOpenManagement;
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.secondary.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: colors.primary, size: 25),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(description, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.tonal(onPressed: onTap, child: Text(action)),
          ],
        ),
      ),
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.onOpenCalculators});
  final VoidCallback onOpenCalculators;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primary, const Color(0xFF263E59)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'BOÎTE À OUTILS',
                  style: TextStyle(
                    color: Color(0xFFFFD583),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Des calculs fiables,\nsur votre chantier.',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'Commencez par estimer le volume de béton de votre ouvrage.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onOpenCalculators,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Ouvrir les calculatrices'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD9A441),
                  foregroundColor: const Color(0xFF101C2C),
                ),
              ),
            ],
          );
          if (box.maxWidth < 520) return content;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: content),
              const SizedBox(width: 20),
              Container(
                width: 116,
                height: 116,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.foundation_rounded,
                  color: Color(0xFFFFD583),
                  size: 58,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.tag,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String description;
  final String tag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              Text(
                description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: onTap == null ? colors.outline : colors.tertiary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    tag,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.isWide});
  final bool isWide;

  @override
  Widget build(BuildContext context) => Container(
    height: 68,
    padding: EdgeInsets.symmetric(horizontal: isWide ? 34 : 18),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.45),
        ),
      ),
    ),
    child: Row(
      children: [
        if (!isWide) const _BrandMark(),
        if (!isWide) const Spacer(),
        Icon(
          SupabaseConfig.isConfigured
              ? Icons.verified_user_outlined
              : Icons.calculate_outlined,
          size: 18,
        ),
        const SizedBox(width: 7),
        Text(
          SupabaseConfig.isConfigured ? 'Compte connecté' : 'Calculs locaux',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(width: 18),
        if (SupabaseConfig.isConfigured)
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: () async {
              try {
                await PushNotificationService.unregisterCurrentDevice();
                await Supabase.instance.client.auth.signOut();
                if (context.mounted) {
                  RenovaFeedback.show(
                    context,
                    message: 'Vous êtes déconnecté.',
                    kind: FeedbackKind.information,
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  RenovaFeedback.show(
                    context,
                    message: 'La déconnexion n’a pas abouti. Réessayez.',
                    kind: FeedbackKind.error,
                  );
                }
              }
            },
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                Icons.person_outline,
                size: 20,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          )
        else
          CircleAvatar(
            radius: 18,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(
              Icons.person_outline,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
      ],
    ),
  );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(9),
        ),
        child: const Icon(
          Icons.architecture_rounded,
          color: Color(0xFFD9A441),
          size: 18,
        ),
      ),
      const SizedBox(width: 9),
      Text(
        'RENOVA',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    ],
  );
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({required this.selectedIndex, required this.onSelect});
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    width: 244,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      border: Border(
        right: BorderSide(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
        ),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 22, 16, 28),
          child: _BrandMark(),
        ),
        _NavItem(
          icon: Icons.grid_view_rounded,
          label: 'Vue d’ensemble',
          selected: selectedIndex == 0,
          onTap: () => onSelect(0),
        ),
        _NavItem(
          icon: Icons.calculate_outlined,
          label: 'Calculatrices BTP',
          selected: selectedIndex == 1,
          onTap: () => onSelect(1),
        ),
        _NavItem(
          icon: Icons.folder_outlined,
          label: 'Projets et chantiers',
          selected: selectedIndex == 2,
          onTap: () => onSelect(2),
        ),
        _NavItem(
          icon: Icons.home_work_outlined,
          label: 'Portail propriétaire',
          selected: selectedIndex == 3,
          onTap: () => onSelect(3),
        ),
        _NavItem(
          icon: Icons.event_note_outlined,
          label: 'Tâches et planning',
          selected: selectedIndex == 4,
          onTap: () => onSelect(4),
        ),
        _NavItem(
          icon: Icons.business_center_outlined,
          label: 'Gestion de l’entreprise',
          selected: selectedIndex == 5,
          onTap: () => onSelect(5),
        ),
        _NavItem(
          icon: Icons.construction_outlined,
          label: 'Outils techniques',
          selected: selectedIndex == 6,
          onTap: () => onSelect(6),
        ),
        const Spacer(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Construire mieux. Gérer intelligemment.',
            style: TextStyle(fontSize: 12, color: Color(0xFF788696)),
          ),
        ),
      ],
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: ListTile(
        leading: Icon(icon, size: 21),
        title: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        selected: selected,
        selectedColor: colors.primary,
        selectedTileColor: colors.primaryContainer.withValues(alpha: 0.65),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
      ),
    );
  }
}



void _showComingSoon(BuildContext context, String moduleName) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.construction_rounded),
      title: Text('$moduleName · Bientôt disponible'),
      content: const Text(
        'Ce module est temporairement indisponible. Notre équipe prépare son ouverture dans une prochaine mise à jour de RENOVA.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Compris'),
        ),
      ],
    ),
  );
}

class _ToolsHubPage extends StatelessWidget {
  const _ToolsHubPage({required this.client});
  final SupabaseClient? client;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (client == null) {
      return const Center(child: Text('Connectez-vous pour accéder aux espaces techniques.'));
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('ESPACE TECHNIQUE', style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: colors.primary, letterSpacing: 1.4, fontWeight: FontWeight.w800,
        )),
        const SizedBox(height: 8),
        Text('Concevoir et expérimenter', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Retrouvez ici les outils spécialisés de RENOVA. Les modules s’ouvrent dans leur propre espace afin de garder la navigation mobile simple.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: 20),
        _ToolLaunchCard(
          icon: Icons.calculate_rounded,
          title: 'CALCULATRICE BTP HORS LIGNE',
          subtitle: 'Calculs immédiats, sans API ni connexion',
          description: 'Dalle, béton, maçonnerie, terrassement, carrelage, peinture, toiture, enduits et autres quantités. Historique facultatif conservé sur cet appareil.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const OfflineQuantityCalculatorPage(),
          )),
        ),
        const SizedBox(height: 12),
        _ToolLaunchCard(
          icon: Icons.straighten_rounded,
          title: 'RENOVA QUANTITÉ PRO',
          subtitle: 'Métré, plans et estimation des matériaux',
          description: 'Centraliser les ouvrages, calibrer les mesures de plans, calculer les besoins en matériaux et préparer un devis.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => QuantityWorkspacePage(client: client!),
          )),
        ),
        const SizedBox(height: 12),
        _ToolLaunchCard(
          icon: Icons.school_rounded,
          title: 'ACADEMY · MATERIALS LAB · SIMULATOR',
          subtitle: 'Apprentissage et expérimentations',
          description: 'Accéder aux espaces pédagogiques, essais de matériaux, scénarios, mesures de plans, défis et portfolio professionnel.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => RenovaLearningWorkbenchPage(client: client!),
          )),
        ),
        const SizedBox(height: 12),
        _ToolLaunchCard(
          icon: Icons.architecture_rounded,
          title: 'RENOVA ARCHITECT',
          subtitle: 'Études préliminaires et conception de plans',
          description: 'Préparer une première distribution des pièces à partir des dimensions du terrain.',
          onTap: () => _showComingSoon(context, 'RENOVA ARCHITECT'),
        ),
        const SizedBox(height: 12),
        _ToolLaunchCard(
          icon: Icons.science_outlined,
          title: 'RENOVA LAB',
          subtitle: 'Laboratoire de résistance des matériaux',
          description: 'Explorer le comportement pédagogique d’une poutre sous charge répartie.',
          onTap: () => _showComingSoon(context, 'RENOVA LAB'),
        ),
      ],
    );
  }
}

class _ToolLaunchCard extends StatelessWidget {
  const _ToolLaunchCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: colors.onPrimaryContainer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text(description, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
