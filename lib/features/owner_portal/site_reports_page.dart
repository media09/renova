import 'dart:async';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';
import '../projects/presentation/site_collaboration_page.dart';
import 'site_documents_page.dart';

class SiteReportsPage extends StatefulWidget {
  const SiteReportsPage({
    super.key,
    required this.client,
    required this.repository,
    required this.access,
    this.ownerMode = false,
  });
  final SupabaseClient client;
  final WorkspaceRepository repository;
  final SiteAccessSummary access;
  final bool ownerMode;
  @override
  State<SiteReportsPage> createState() => _SiteReportsPageState();
}

class _SiteReportsPageState extends State<SiteReportsPage> {
  RealtimeChannel? _siteRealtime;
  late Future<bool> _canPublish = widget.ownerMode
      ? Future<bool>.value(false)
      : widget.repository.canPublishReports(widget.access.site.id);
  late Future<List<SiteReportVersionSummary>> _reports = widget.repository
      .reportVersions(widget.access.site.id);
  late Future<List<SiteMilestoneSummary>> _milestones = widget.repository
      .milestones(widget.access.site.id);
  late Future<num?> _overallProgress = widget.repository
      .siteOverallProgress(widget.access.site.id);
  bool _canManageMilestones = false;
  bool _canGrantFinances = false;
  bool _canViewFinances = false;
  Future<_SiteFinanceSummary?>? _financeSummary;

  @override
  void initState() {
    super.initState();
    if (!widget.ownerMode) _loadMilestonePermission();
    _loadFinancePermission();
    _watchSiteUpdates();
  }

  void _watchSiteUpdates() {
    final siteId = widget.access.site.id;
    final channel = widget.client.channel('renova-site-reports-$siteId')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'site_reports',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'site_id',
          value: siteId,
        ),
        callback: (_) { if (mounted) _reload(); },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'site_report_versions',
        callback: (_) { if (mounted) _reload(); },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'site_milestones',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'site_id',
          value: siteId,
        ),
        callback: (_) { if (mounted) _reload(); },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'construction_sites',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'id',
          value: siteId,
        ),
        callback: (_) { if (mounted) _reload(); },
      );
    _siteRealtime = channel;
    channel.subscribe();
  }

  @override
  void dispose() {
    final channel = _siteRealtime;
    if (channel != null) {
      unawaited(widget.client.removeChannel(channel).then<void>((_) {}));
    }
    super.dispose();
  }

  Future<void> _loadFinancePermission() async {
    try {
      final canView = await widget.client.rpc('has_site_permission', params: {
        'p_site_id': widget.access.site.id,
        'p_permission': 'finance.read',
      });
      final site = await widget.client.from('construction_sites')
          .select('organization_id').eq('id', widget.access.site.id).single();
      final canManage = await widget.client.rpc('has_organization_permission', params: {
        'p_organization_id': site['organization_id'],
        'p_permission': 'finance.manage',
      });
      if (!mounted) return;
      setState(() {
        _canViewFinances = canView == true;
        _canGrantFinances = !widget.ownerMode && canManage == true;
        _financeSummary = _canViewFinances ? _loadFinanceSummary() : null;
      });
    } catch (_) {
      if (mounted) setState(() {
        _canViewFinances = false; _canGrantFinances = false; _financeSummary = null;
      });
    }
  }

  Future<void> _recordExpense() async {
    if (!_canGrantFinances) {
      RenovaFeedback.show(context, message: 'Vous ne disposez pas du droit de gérer les finances de cette organisation.', kind: FeedbackKind.warning);
      return;
    }
    final draft = await showDialog<_ExpenseDraft>(context: context, builder: (_) => const _ExpenseDialog());
    if (draft == null || !mounted) return;
    try {
      final site = await widget.client.from('construction_sites')
          .select('id,project_id,organization_id').eq('id', widget.access.site.id).single();
      final userId = widget.client.auth.currentUser?.id;
      if (userId == null) throw StateError('Votre session a expiré. Reconnectez-vous.');
      await widget.client.from('expenses').insert({
        'organization_id': site['organization_id'], 'project_id': site['project_id'],
        'site_id': site['id'], 'category': draft.category, 'description': draft.description,
        'amount': draft.amount, 'currency_code': 'XAF', 'expense_date': draft.date,
        'status': 'recorded', 'recorded_by': userId,
      });
      if (!mounted) return;
      RenovaFeedback.show(context, message: 'Dépense enregistrée. Le budget du chantier vient d’être actualisé.', kind: FeedbackKind.success);
      _reload();
    } on PostgrestException catch (error) {
      if (!mounted) return;
      final message = error.code == '42501'
          ? 'Votre rôle ne permet pas d’enregistrer une dépense. Demandez le droit finance.manage à un administrateur.'
          : 'Dépense non enregistrée : ${error.message}';
      RenovaFeedback.show(context, message: message, kind: FeedbackKind.error);
    } catch (error) {
      if (mounted) RenovaFeedback.show(context, message: 'La dépense n’a pas été enregistrée : ${error}', kind: FeedbackKind.error);
    }
  }

  Future<_SiteFinanceSummary?> _loadFinanceSummary() async {
    final site = await widget.client.from('construction_sites')
        .select('project_id').eq('id', widget.access.site.id).single();
    final projectId = site['project_id']?.toString();
    if (projectId == null) return null;
    final project = await widget.client.from('projects')
        .select('budget').eq('id', projectId).maybeSingle();
    final expenseRows = await widget.client.from('expenses')
        .select('amount,description,category,expense_date,status')
        .or('project_id.eq.$projectId,site_id.eq.${widget.access.site.id}')
        .inFilter('status', ['recorded', 'reimbursed'])
        .order('expense_date', ascending: false);
    final invoiceRows = await widget.client.from('invoices')
        .select('total,amount_paid,status')
        .eq('project_id', projectId)
        .inFilter('status', ['issued', 'partially_paid', 'paid', 'overdue']);
    num sum(List rows, String key) => rows.fold<num>(0, (total, row) => total + ((row[key] as num?) ?? 0));
    final budget = (project?['budget'] as num?) ?? 0;
    final expenseTotal = sum(expenseRows, 'amount');
    final billed = sum(invoiceRows, 'total');
    final paid = sum(invoiceRows, 'amount_paid');
    return _SiteFinanceSummary(
      budget: budget,
      expenses: expenseTotal,
      billed: billed,
      paid: paid,
      remaining: budget - expenseTotal,
      recentExpenses: expenseRows.take(5).map((row) => Map<String,dynamic>.from(row)).toList(),
    );
  }

  Future<void> _loadMilestonePermission() async {
    try {
      final site = await widget.client.from('construction_sites')
          .select('organization_id').eq('id', widget.access.site.id).single();
      final results = await Future.wait([
        widget.client.rpc('has_organization_permission', params: {
          'p_organization_id': site['organization_id'],
          'p_permission': 'sites.manage',
        }),
        widget.client.rpc('has_site_permission', params: {
          'p_site_id': widget.access.site.id,
          'p_permission': 'sites.manage',
        }),
      ]);
      if (mounted) setState(() {
        _canManageMilestones = !widget.ownerMode && results.any((value) => value == true);
      });
    } catch (_) {
      if (mounted) setState(() { _canManageMilestones = false; });
    }
  }

  Future<void> _inviteSiteMember() async {
    final email = TextEditingController();
    final form = GlobalKey<FormState>();
    String selectedRole = 'owner';
    bool canViewFinances = false;
    const roles = <String, String>{
      'owner': 'Propriétaire', 'client': 'Client', 'engineer': 'Ingénieur',
      'architect': 'Architecte', 'project_manager': 'Gestionnaire de projet',
      'site_supervisor': 'Chef de chantier', 'mason': 'Maçon',
      'artisan': 'Artisan', 'contractor': 'Entrepreneur',
      'technician': 'Technicien', 'supplier': 'Fournisseur', 'member': 'Membre',
    };
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Inviter sur le chantier'),
          content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('La personne devra utiliser cette adresse e-mail pour créer son compte ou se connecter avant d’accepter l’invitation.'),
              const SizedBox(height: 14),
              TextFormField(
                controller: email,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Adresse e-mail', prefixIcon: Icon(Icons.mail_outline)),
                validator: (value) {
                  final address = value?.trim() ?? '';
                  final at = address.indexOf('@');
                  final dot = address.lastIndexOf('.');
                  final valid = at > 0 && at == address.lastIndexOf('@') && !address.contains(' ') && dot > at + 1 && dot < address.length - 1;
                  return valid ? null : 'Saisissez une adresse e-mail valide.';
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedRole,
                decoration: const InputDecoration(labelText: 'Rôle sur ce chantier', prefixIcon: Icon(Icons.badge_outlined)),
                items: roles.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
                onChanged: (value) => setDialogState(() => selectedRole = value ?? 'owner'),
              ),
              if (_canGrantFinances)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: canViewFinances,
                  title: const Text('Autoriser la consultation des finances'),
                  subtitle: const Text('Désactivé par défaut pour protéger les données financières.'),
                  onChanged: (value) => setDialogState(() => canViewFinances = value),
                )
              else
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.lock_outline),
                  title: Text('Accès financier contrôlé par l’organisation'),
                  subtitle: Text('Seul un responsable de l’organisation peut accorder cette permission.'),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
            FilledButton.icon(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(dialogContext, {'email': email.text.trim().toLowerCase(), 'role': selectedRole, 'canViewFinances': canViewFinances.toString()});
              },
              icon: const Icon(Icons.send_rounded),
              label: const Text('Créer l’invitation'),
            ),
          ],
        ),
      ),
    );
    email.dispose();
    if (values == null) return;
    try {
      final response = await widget.client.functions.invoke(
        'create-site-invitation',
        body: {
          'siteId': widget.access.site.id,
          'email': values['email'],
          'role': values['role'],
          'canViewFinances': values['canViewFinances'] == 'true',
          'canViewDocuments': true,
          'canPostObservations': true,
        },
      );
      final data = response.data;
      if (data is! Map || data['invitationId'] is! String) {
        throw const FormatException('Le serveur n’a pas confirmé l’invitation.');
      }
      final existingAccount = data['existingAccount'] == true;
      final invitationCode = data['invitationCode'] as String?;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(existingAccount ? 'Invitation envoyée' : 'Code d’invitation créé'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Invitation créée pour ' + (values['email'] ?? '') + ' — rôle : ' + (roles[values['role']] ?? 'Membre') + '. Elle expire après 7 jours.'),
            const SizedBox(height: 12),
            if (existingAccount)
              const Text('Cette adresse possède déjà un compte RENOVA. La personne recevra l’invitation dans son compte et pourra l’accepter depuis « Rejoindre un chantier ».')
            else ...[
              SelectableText(invitationCode ?? ''),
              const SizedBox(height: 8),
              const Text('Transmettez ce code à la personne invitée. Elle devra créer son compte avec exactement cette adresse e-mail, puis ouvrir « Rejoindre un chantier » dans RENOVA.'),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fermer')),
            if (invitationCode != null)
              FilledButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: invitationCode));
                  Navigator.pop(dialogContext);
                  if (mounted) RenovaFeedback.show(context, message: 'Code copié. Transmettez-le à la personne invitée.', kind: FeedbackKind.success);
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copier le code'),
              ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) RenovaFeedback.show(context, message: 'L’invitation n’a pas pu être créée. Vérifiez l’adresse e-mail et vos droits sur ce chantier.', kind: FeedbackKind.error);
    }
  }

  Future<void> _openOwnerDiscussion() async {
    try {
      final allowed = await widget.client.rpc('has_site_permission', params: {
        'p_site_id': widget.access.site.id,
        'p_permission': 'chat.read',
      });
      if (allowed != true) {
        if (mounted) RenovaFeedback.show(
          context,
          message: 'La consultation des discussions n’est pas autorisée pour votre accès actuel.',
          kind: FeedbackKind.warning,
        );
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => SiteCollaborationPage(
          client: widget.client,
          repository: widget.repository,
          site: widget.access.site,
          chatOnly: true,
        ),
      ));
    } catch (_) {
      if (mounted) RenovaFeedback.show(
        context,
        message: 'Les discussions ne sont pas accessibles pour le moment.',
        kind: FeedbackKind.error,
      );
    }
  }

  void _reload() {
    setState(() {
      _canPublish = widget.ownerMode
          ? Future<bool>.value(false)
          : widget.repository.canPublishReports(widget.access.site.id);
      _reports = widget.repository.reportVersions(widget.access.site.id);
      _milestones = widget.repository.milestones(widget.access.site.id);
      _overallProgress = widget.repository.siteOverallProgress(widget.access.site.id);
      _financeSummary = _canViewFinances ? _loadFinanceSummary() : null;
    });
    if (!widget.ownerMode) _loadMilestonePermission();
    _loadFinancePermission();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: widget.ownerMode
          ? Text('Suivi · ${widget.access.site.name}')
          : Text(widget.access.site.name),
      actions: [
        if (widget.ownerMode)
          IconButton(
            tooltip: 'Discuter avec l’équipe',
            icon: const Icon(Icons.forum_outlined),
            onPressed: _openOwnerDiscussion,
          ),
        if (!widget.ownerMode && _canManageMilestones)
          IconButton(
            tooltip: 'Inviter un membre sur le chantier',
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: _inviteSiteMember,
          ),
        if (widget.access.canViewDocuments)
          IconButton(
            tooltip: 'Documents partagés',
            icon: const Icon(Icons.folder_open_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SiteDocumentsPage(
                  client: widget.client,
                  siteId: widget.access.site.id,
                  siteName: widget.access.site.name,
                ),
              ),
            ),
          ),
      ],
    ),
    floatingActionButton: FutureBuilder<bool>(
      future: _canPublish,
      builder: (context, permission) {
        if (widget.ownerMode || permission.data != true) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          onPressed: _compose,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Ajouter un rapport'),
        );
      },
    ),
    body: FutureBuilder<bool>(
      future: _canPublish,
      builder: (context, permission) {
        if (permission.hasError) return _LoadFailure(onRetry: _reload);
        if (!permission.hasData) return const _LoadingReportState();
        final canPublish = permission.data!;
        return FutureBuilder<List<SiteReportVersionSummary>>(
          future: _reports,
          builder: (context, snapshot) {
            if (snapshot.hasError) return _LoadFailure(onRetry: _reload);
            if (!snapshot.hasData) return const _LoadingReportState();
            final reports = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 90),
              children: [
                _MilestoneProgressSection(
                  milestones: _milestones,
                  overallProgress: _overallProgress,
                  canUpdate: !widget.ownerMode && canPublish,
                  canCreate: !widget.ownerMode && _canManageMilestones,
                  onUpdate: widget.ownerMode ? (_) {} : _updateMilestone,
                  onCreate: widget.ownerMode ? () {} : _createMilestone,
                ),
                if (_canViewFinances && _financeSummary != null) ...[
                  const SizedBox(height: 18),
                  _SiteFinanceOverview(future: _financeSummary!, canAddExpense: !widget.ownerMode && _canGrantFinances, onAddExpense: _recordExpense),
                ],
                const SizedBox(height: 20),
                if (reports.isEmpty)
                  _EmptyReports(canPublish: canPublish, onCreate: _compose)
                else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Rapports officiels (${reports.length})',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (canPublish)
                      FilledButton.icon(
                        onPressed: _compose,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Nouveau rapport'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final report in reports) ...[
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.fact_check_outlined),
                      ),
                      title: Text(
                        report.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Version ${report.versionNumber} · ${_dateLabel(report.publishedAt)}${report.progressPercent == null ? '' : ' · ${report.progressPercent!.toStringAsFixed(0)} % d’avancement'}',
                        maxLines: 2,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SiteReportDetailPage(
                            repository: widget.repository,
                            report: report,
                            canPostObservations:
                                widget.access.canPostObservations,
                            canRespond: !widget.ownerMode && canPublish,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                ],
              ],
            );
          },
        );
      },
    ),
  );

  Future<void> _createMilestone() async {
    final title = TextEditingController();
    final weight = TextEditingController(text: '10');
    final description = TextEditingController();
    final formKey = GlobalKey<FormState>();
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Créer un jalon'),
          content: Form(
            key: formKey,
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Nom du jalon'),
                    validator: (v) => v == null || v.trim().length < 3 ? 'Saisissez un nom précis.' : null,
                  ),
                  TextFormField(
                    controller: weight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Pondération du projet', suffixText: '%'),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                      return n == null || !n.isFinite || n <= 0 || n > 100 ? 'Indiquez un poids entre 0 et 100 %.' : null;
                    },
                  ),
                  TextFormField(
                    controller: description,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Description (facultative)'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
            FilledButton(onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, {
                  'title': title.text.trim(),
                  'weight': weight.text.trim(),
                  'description': description.text.trim(),
                });
              }
            }, child: const Text('Créer le jalon')),
          ],
        ),
      );
      if (values == null) return;
      await widget.repository.createSiteMilestone(
        siteId: widget.access.site.id,
        title: values['title']!,
        weightPercent: double.parse(values['weight']!.replaceAll(',', '.')),
        description: values['description']!.isEmpty ? null : values['description'],
      );
      if (!mounted) return;
      _reload();
      RenovaFeedback.show(context, message: 'Le jalon a été créé. Ajustez les pondérations pour atteindre 100 %.', kind: FeedbackKind.success);
    } catch (error) {
      if (mounted) RenovaFeedback.show(context, message: _errorText(error), kind: FeedbackKind.error);
    } finally {
      title.dispose();
      weight.dispose();
      description.dispose();
    }
  }

  Future<void> _updateMilestone(SiteMilestoneSummary milestone) async {
    double progress = milestone.progressPercent;
    final value = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Avancement · ${milestone.title}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${progress.toStringAsFixed(0)} %'),
              Slider(
                value: progress.clamp(0, 100).toDouble(),
                min: 0,
                max: 100,
                divisions: 100,
                label: '${progress.toStringAsFixed(0)} %',
                onChanged: (next) => setDialogState(() => progress = next),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, progress), child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (value == null) return;
    try {
      final nextStatus = {'not_started', 'delayed', 'revision_required'}.contains(milestone.status)
          ? 'in_progress'
          : null;
      await widget.repository.updateMilestoneProgress(
        milestoneId: milestone.id,
        progressPercent: value,
        status: nextStatus,
      );
      if (!mounted) return;
      _reload();
      RenovaFeedback.show(
        context,
        message: 'L’avancement du jalon a été mis à jour. Le taux global est recalculé lorsque les pondérations totalisent 100 %.',
        kind: FeedbackKind.success,
      );
    } catch (error) {
      if (mounted) RenovaFeedback.show(context, message: _errorText(error), kind: FeedbackKind.error);
    }
  }

  Future<void> _compose() async {
    final title = TextEditingController();
    final body = TextEditingController();
    final progress = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? selectedMilestoneId;
    List<PlatformFile> selectedPhotos = [];
    try {
      final availableMilestones = await widget.repository.milestones(widget.access.site.id);
      final values = await showDialog<Map<String, String>?>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Publier un rapport de chantier'),
            content: Form(
              key: formKey,
              child: SizedBox(width: 460, child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextFormField(controller: title, autofocus: true,
                    validator: (v) => v == null || v.trim().length < 3 ? 'Saisissez un titre plus précis.' : null,
                    decoration: const InputDecoration(labelText: 'Titre du rapport')),
                  const SizedBox(height: 12),
                  TextFormField(controller: body, minLines: 4, maxLines: 8,
                    validator: (v) => v == null || v.trim().isEmpty ? 'Décrivez l’avancement du chantier.' : null,
                    decoration: const InputDecoration(labelText: 'Compte rendu', alignLabelWithHint: true)),
                  if (availableMilestones.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: selectedMilestoneId,
                      decoration: const InputDecoration(labelText: 'Jalon associé (facultatif)'),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('Rapport général du chantier')),
                        ...availableMilestones.map((m) => DropdownMenuItem<String?>(value: m.id, child: Text(m.title))),
                      ],
                      onChanged: (v) => selectedMilestoneId = v,
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(controller: progress, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
                      return parsed == null || parsed < 0 || parsed > 100 ? 'Indiquez un pourcentage entre 0 et 100.' : null;
                    },
                    decoration: const InputDecoration(labelText: 'Avancement global (facultatif)', suffixText: '%')),
                  const SizedBox(height: 14),
                  Align(alignment: Alignment.centerLeft,
                    child: Text('Photos du chantier', style: Theme.of(dialogContext).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                  const SizedBox(height: 5),
                  const Text('Ajoutez des photos réelles des travaux. Elles seront visibles par les membres autorisés après publication. Maximum 8 photos, 10 Mo chacune.', style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final result = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: true, withData: true);
                      if (result == null) return;
                      final valid = result.files.where((f) => f.bytes != null && f.bytes!.isNotEmpty &&
                        f.bytes!.length <= 10 * 1024 * 1024 &&
                        const ['jpg','jpeg','png','webp'].contains(f.extension?.toLowerCase())).take(8).toList();
                      setDialogState(() => selectedPhotos = valid);
                      if (valid.length != result.files.length && dialogContext.mounted) {
                        RenovaFeedback.show(dialogContext, message: 'Seules 8 photos JPG, PNG ou WebP de 10 Mo maximum chacune sont acceptées.', kind: FeedbackKind.warning);
                      }
                    },
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(selectedPhotos.isEmpty ? 'Ajouter des photos' : 'Choisir d’autres photos')),
                  if (selectedPhotos.isNotEmpty)
                    ...selectedPhotos.map((photo) => ListTile(
                      dense: true, leading: const Icon(Icons.image_outlined),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          photo.bytes!,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: Text(photo.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${(photo.size / 1024 / 1024).toStringAsFixed(1)} Mo'),
                      trailing: IconButton(tooltip: 'Retirer cette photo', icon: const Icon(Icons.close),
                        onPressed: () => setDialogState(() => selectedPhotos = selectedPhotos.where((p) => p.name != photo.name).toList())),
                    )),
                  const SizedBox(height: 10),
                  const Text('La publication crée une version officielle horodatée. Elle ne pourra pas être modifiée; un correctif devra être publié comme nouvelle version.', style: TextStyle(fontSize: 12)),
                ]),
              )),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
              FilledButton.icon(onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(dialogContext, {
                  'title': title.text.trim(), 'body': body.text.trim(), 'progress': progress.text.trim(),
                  'milestoneId': selectedMilestoneId ?? '',
                });
              }, icon: const Icon(Icons.publish_outlined), label: const Text('Publier')),
            ],
          ),
        ),
      );
      if (values == null) return;
      final progressText = values['progress']!;
      final parsedProgress = progressText.isEmpty ? null : double.parse(progressText.replaceAll(',', '.'));
      final created = await widget.client.rpc('create_site_report_draft', params: {
        'p_site_id': widget.access.site.id, 'p_title': values['title'],
        'p_body': values['body'], 'p_progress_percent': parsedProgress,
      });
      final createdRow = (created as List).first as Map;
      final versionId = createdRow['report_version_id'] as String;
      final site = await widget.client.from('construction_sites').select('organization_id')
          .eq('id', widget.access.site.id).single();
      final orgId = site['organization_id'] as String;
      final uploadedPaths = <String>[];
      try {
        for (var i = 0; i < selectedPhotos.length; i++) {
          final photo = selectedPhotos[i];
          final ext = photo.extension!.toLowerCase();
          final mime = ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg';
          final storagePath = '$orgId/${widget.access.site.id}/${versionId}_${DateTime.now().microsecondsSinceEpoch}_$i.$ext';
          await widget.client.storage.from('construction-site-reports').uploadBinary(
            storagePath, photo.bytes!, fileOptions: FileOptions(contentType: mime, upsert: false));
          uploadedPaths.add(storagePath);
          await widget.client.from('site_report_media').insert({
            'report_version_id': versionId, 'storage_path': storagePath, 'media_type': 'photo',
            'caption': photo.name, 'created_by': widget.client.auth.currentUser!.id,
          });
        }
        final milestoneId = values['milestoneId']!;
        if (milestoneId.isNotEmpty) {
          await widget.client.rpc('publish_site_milestone_report_version', params: {
            'p_report_version_id': versionId,
            'p_milestone_id': milestoneId,
            'p_progress_percent': parsedProgress,
          });
        } else {
          await widget.client.rpc('publish_site_report_version', params: {
            'p_report_version_id': versionId,
          });
        }
      } catch (_) {
        for (final storagePath in uploadedPaths) {
          try { await widget.client.storage.from('construction-site-reports').remove([storagePath]); } catch (_) {}
        }
        rethrow;
      }
      if (!mounted) return;
      _reload();
      RenovaFeedback.show(context, message: selectedPhotos.isEmpty ? 'Le rapport officiel a été publié.' :
        'Le rapport et ${selectedPhotos.length} photo(s) ont été publiés.', kind: FeedbackKind.success);
    } catch (error) {
      if (mounted) RenovaFeedback.show(context, message: _errorText(error), kind: FeedbackKind.error);
    } finally {
      title.dispose(); body.dispose(); progress.dispose();
    }
  }

}

// Site expense entry is scoped to the active site and requires finance.manage.
class _ExpenseDraft {
  const _ExpenseDraft({required this.category, required this.description, required this.amount, required this.date});
  final String category, description, date;
  final num amount;
}
class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog();
  @override State<_ExpenseDialog> createState() => _ExpenseDialogState();
}
class _ExpenseDialogState extends State<_ExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController(), _amount = TextEditingController();
  static const _categories = ['Matériaux','Main-d’œuvre','Transport','Équipement et location','Carburant','Restauration','Services et sous-traitance','Frais administratifs','Autre'];
  String _category = _categories.first;
  late String _date = DateTime.now().toIso8601String().substring(0,10);
  @override void dispose(){_description.dispose();_amount.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(
    title: const Text('Enregistrer une dépense'),
    content: ConstrainedBox(constraints: const BoxConstraints(maxWidth:440,maxHeight:520),child:SingleChildScrollView(child:Form(key:_formKey,child:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButtonFormField<String>(value:_category,decoration:const InputDecoration(labelText:'Catégorie',prefixIcon:Icon(Icons.category_outlined)),items:_categories.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)setState(()=>_category=v);}),
      const SizedBox(height:12),
      TextFormField(controller:_description,textCapitalization:TextCapitalization.sentences,maxLength:180,decoration:const InputDecoration(labelText:'Description',hintText:'Ex. Achat de 20 sacs de ciment',prefixIcon:Icon(Icons.description_outlined)),validator:(v)=>v==null||v.trim().length<3?'Précisez la dépense.':null),
      const SizedBox(height:8),
      TextFormField(controller:_amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Montant dépensé',suffixText:'FCFA',prefixIcon:Icon(Icons.payments_outlined)),validator:(v){final n=num.tryParse((v??'').trim().replaceAll(' ','').replaceAll(',','.'));return n==null||!n.isFinite||n<=0?'Saisissez un montant supérieur à zéro.':null;}),
      ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_month_outlined),title:const Text('Date de la dépense'),subtitle:Text(_date),trailing:IconButton(icon:const Icon(Icons.edit_calendar_outlined),onPressed:()async{final p=await showDatePicker(context:context,initialDate:DateTime.tryParse(_date)??DateTime.now(),firstDate:DateTime(2000),lastDate:DateTime.now().add(const Duration(days:1)));if(p!=null)setState(()=>_date=p.toIso8601String().substring(0,10));})),
      const Text('Cette dépense sera rattachée à ce chantier et à son projet. Elle sera comptabilisée dans le budget dès son enregistrement.',style:TextStyle(fontSize:12)),
    ])))),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),FilledButton.icon(onPressed:(){if(!_formKey.currentState!.validate())return;Navigator.pop(context,_ExpenseDraft(category:_category,description:_description.text.trim(),amount:num.parse(_amount.text.trim().replaceAll(' ','').replaceAll(',','.')),date:_date));},icon:const Icon(Icons.save_outlined),label:const Text('Enregistrer'))],
  );
}

class _SiteFinanceSummary {
  const _SiteFinanceSummary({
    required this.budget,
    required this.expenses,
    required this.billed,
    required this.paid,
    required this.remaining,
    required this.recentExpenses,
  });
  final num budget, expenses, billed, paid, remaining;
  final List<Map<String,dynamic>> recentExpenses;
}

class _SiteFinanceOverview extends StatelessWidget {
  const _SiteFinanceOverview({required this.future, required this.canAddExpense, required this.onAddExpense});
  final Future<_SiteFinanceSummary?> future;
  final bool canAddExpense;
  final VoidCallback onAddExpense;

  String _money(num value) {
    final digits=value.round().abs().toString();
    final buffer=StringBuffer();
    for(var i=0;i<digits.length;i++){
      if(i>0&&(digits.length-i)%3==0)buffer.write(' ');
      buffer.write(digits[i]);
    }
    return '${value<0?'-':''}${buffer.toString()} FCFA';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_SiteFinanceSummary?>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Card(child: ListTile(
          leading: const Icon(Icons.lock_clock_outlined),
          title: const Text('Suivi financier indisponible'),
          subtitle: const Text('Les données financières du chantier n’ont pas pu être chargées.'),
        ));
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return const Card(child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ));
      }
      final data = snapshot.data;
      if (data == null) {
        return const Card(child: ListTile(
          leading: Icon(Icons.account_balance_wallet_outlined),
          title: Text('Suivi financier'),
          subtitle: Text('Aucun projet n’est encore lié à ce chantier.'),
        ));
      }
      final colors=Theme.of(context).colorScheme;
      final double ratio=data.budget<=0?0.0:(data.expenses/data.budget).clamp(0,1).toDouble();
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[
              Icon(Icons.account_balance_wallet_rounded,color:colors.primary),
              const SizedBox(width:10),
              Expanded(child:Text('Suivi financier du chantier',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w900))),
              if (canAddExpense) IconButton(tooltip: 'Enregistrer une dépense', onPressed: onAddExpense, icon: const Icon(Icons.add_circle_outline))
              else const Text('FCFA',style:TextStyle(fontWeight:FontWeight.w800)),
            ]),
            if (canAddExpense)
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                onPressed: onAddExpense, icon: const Icon(Icons.add_rounded), label: const Text('Enregistrer une dépense'),
              )),
            const SizedBox(height:16),
            Wrap(spacing:12,runSpacing:12,children:[
              _FinanceMetric(label:'Budget prévu',value:_money(data.budget)),
              _FinanceMetric(label:'Dépenses enregistrées',value:_money(data.expenses)),
              _FinanceMetric(label:'Facturé',value:_money(data.billed)),
              _FinanceMetric(label:'Déjà payé',value:_money(data.paid)),
              _FinanceMetric(label:'Reste à payer',value:_money(data.billed-data.paid)),
              _FinanceMetric(label:'Budget restant',value:_money(data.remaining)),
            ]),
            if(data.budget>0)...[
              const SizedBox(height:16),
              Row(children:[
                Expanded(child:Text('Consommation du budget',style:Theme.of(context).textTheme.labelLarge)),
                Text('${(ratio*100).toStringAsFixed(0)}%',style:const TextStyle(fontWeight:FontWeight.w800)),
              ]),
              const SizedBox(height:7),
              ClipRRect(borderRadius:BorderRadius.circular(20),child:LinearProgressIndicator(value:ratio,minHeight:9)),
            ],
            if(data.recentExpenses.isNotEmpty)...[
              const SizedBox(height:18),
              Text('Dépenses récentes',style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w800)),
              const SizedBox(height:8),
              for(final expense in data.recentExpenses)
                ListTile(
                  dense:true,
                  contentPadding:EdgeInsets.zero,
                  leading:const Icon(Icons.receipt_long_outlined),
                  title:Text((expense['description']??expense['category']??'Dépense').toString(),maxLines:1,overflow:TextOverflow.ellipsis),
                  subtitle:Text('${expense['category']??''} · ${expense['expense_date']??''}'),
                  trailing:Text(_money((expense['amount'] as num?)??0),style:const TextStyle(fontWeight:FontWeight.w800)),
                ),
            ],
          ]),
        ),
      );
    },
  );
}

class _FinanceMetric extends StatelessWidget {
  const _FinanceMetric({required this.label,required this.value});
  final String label,value;
  @override
  Widget build(BuildContext context)=>SizedBox(
    width:155,
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:Theme.of(context).textTheme.labelSmall?.copyWith(color:Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height:4),
      Text(value,style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w900),maxLines:1,overflow:TextOverflow.ellipsis),
    ]),
  );
}

class _MilestoneProgressSection extends StatelessWidget {
  const _MilestoneProgressSection({
    required this.milestones,
    required this.overallProgress,
    required this.canUpdate,
    required this.canCreate,
    required this.onUpdate,
    required this.onCreate,
  });
  final Future<List<SiteMilestoneSummary>> milestones;
  final Future<num?> overallProgress;
  final bool canUpdate, canCreate;
  final ValueChanged<SiteMilestoneSummary> onUpdate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('Avancement des jalons', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
            if (canCreate) IconButton(tooltip: 'Créer un jalon', onPressed: onCreate, icon: const Icon(Icons.add_circle_outline)),
          ]),
          const SizedBox(height: 10),
          FutureBuilder<num?>(
            future: overallProgress,
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data == null) {
                return const Text('Le taux global sera calculé lorsque la somme des pondérations actives sera exactement égale à 100 %.');
              }
              final progress = snapshot.data!.toDouble();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Avancement global : ${progress.toStringAsFixed(1)} %', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: progress / 100, minHeight: 8),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<SiteMilestoneSummary>>(
            future: milestones,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Les jalons ne peuvent pas être chargés.');
              if (!snapshot.hasData) return const LinearProgressIndicator();
              if (snapshot.data!.isEmpty) return const Text('Aucun jalon défini pour ce chantier.');
              return Column(
                children: snapshot.data!.map((milestone) {
                  final status = switch (milestone.status) {
                    'not_started' => 'Non démarré',
                    'in_progress' => 'En cours',
                    'pending_submission' => 'À soumettre',
                    'submitted' => 'Soumis',
                    'under_review' => 'En examen',
                    'observation_requested' => 'Observation demandée',
                    'revision_required' => 'Révision requise',
                    'acknowledged' => 'Pris en compte',
                    'completed' => 'Terminé',
                    'delayed' => 'En retard',
                    _ => milestone.status,
                  };
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(milestone.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${milestone.weightPercent.toStringAsFixed(1)} % du projet · $status${milestone.dueOn == null ? '' : ' · Échéance ${milestone.dueOn}'}'),
                        const SizedBox(height: 5),
                        LinearProgressIndicator(value: milestone.progressPercent / 100),
                      ],
                    ),
                    trailing: canUpdate
                        ? IconButton(
                            tooltip: 'Mettre à jour l’avancement',
                            onPressed: () => onUpdate(milestone),
                            icon: const Icon(Icons.edit_outlined),
                          )
                        : Text('${milestone.progressPercent.toStringAsFixed(0)} %'),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class SiteReportDetailPage extends StatefulWidget {
  const SiteReportDetailPage({
    super.key,
    required this.repository,
    required this.report,
    required this.canPostObservations,
    required this.canRespond,
  });
  final WorkspaceRepository repository;
  final SiteReportVersionSummary report;
  final bool canPostObservations;
  final bool canRespond;
  @override
  State<SiteReportDetailPage> createState() => _SiteReportDetailPageState();
}

class _SiteReportDetailPageState extends State<SiteReportDetailPage> {
  final _observation = TextEditingController();
  late Future<List<SiteObservationSummary>> _observations = widget.repository
      .observations(widget.report.id);
  late Future<List<Map<String, dynamic>>> _media = widget.repository
      .reportMedia(widget.report.id);
  late Future<bool> _acknowledged = widget.repository.hasAcknowledged(
    widget.report.id,
  );
  bool _savingObservation = false;
  bool _acknowledging = false;
  bool _responding = false;

  @override
  void dispose() {
    _observation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Rapport · Version ${widget.report.versionNumber}'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          widget.report.title,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Publié le ${_dateLabel(widget.report.publishedAt)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (widget.report.progressPercent != null) ...[
          const SizedBox(height: 14),
          LinearProgressIndicator(
            value: widget.report.progressPercent! / 100,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 5),
          Text(
            '${widget.report.progressPercent!.toStringAsFixed(0)} % d’avancement',
          ),
        ],
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: SelectableText(
              widget.report.body,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(height: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _media,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Les photos de ce rapport ne sont pas accessibles pour le moment.');
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            if (snapshot.data!.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Photos du chantier', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: snapshot.data!.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10,
                  childAspectRatio: 1,
                ),
                itemBuilder: (context, index) {
                  final media = snapshot.data![index];
                  final url = media['signed_url'] as String;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => Dialog(
                          child: InteractiveViewer(
                            child: Image.network(url, fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, size: 48))),
                          ),
                        ),
                      ),
                      child: Image.network(url, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined))),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ]);
          },
        ),
        FutureBuilder<bool>(
          future: _acknowledged,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const LinearProgressIndicator();
            if (snapshot.data!) {
              return const Chip(
                avatar: Icon(Icons.check_circle_outline),
                label: Text('Rapport pris en compte'),
              );
            }
            return Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: _acknowledging ? null : _acknowledge,
                icon: const Icon(Icons.task_alt),
                label: Text(
                  _acknowledging ? 'Enregistrement…' : 'Accuser réception',
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        Text(
          'Observations',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<SiteObservationSummary>>(
          future: _observations,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'Les observations n’ont pas pu être chargées. Réessayez plus tard.',
              );
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            if (snapshot.data!.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Aucune observation pour ce rapport.'),
              );
            }
            return Column(
              children: [
                for (final observation in snapshot.data!)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.chat_bubble_outline, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Observation · ${_dateLabel(observation.createdAt)}',
                                  style: Theme.of(context).textTheme.labelMedium,
                                ),
                              ),
                              if (observation.responseBody != null)
                                const Chip(label: Text('Répondu')),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(observation.body),
                          if (observation.responseBody != null) ...[
                            const Divider(height: 22),
                            Text('Réponse de l’équipe', style: Theme.of(context).textTheme.labelLarge),
                            const SizedBox(height: 5),
                            Text(observation.responseBody!),
                            if (observation.respondedAt != null)
                              Text('Répondu le ${_dateLabel(observation.respondedAt!)}', style: Theme.of(context).textTheme.bodySmall),
                          ] else if (widget.canRespond) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _responding ? null : () => _respondToObservation(observation),
                                icon: const Icon(Icons.reply_outlined),
                                label: const Text('Répondre'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (widget.canPostObservations) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _observation,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Ajouter une observation',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _savingObservation ? null : _addObservation,
              icon: const Icon(Icons.send_outlined),
              label: Text(
                _savingObservation ? 'Envoi…' : 'Envoyer l’observation',
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Future<void> _respondToObservation(
    SiteObservationSummary observation,
  ) async {
    final controller = TextEditingController();
    final response = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Répondre à l’observation'),
        content: TextField(
          controller: controller,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'Réponse technique',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Envoyer la réponse'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (response == null || response.trim().isEmpty) return;
    setState(() => _responding = true);
    try {
      await widget.repository.respondToObservation(
        observationId: observation.id,
        response: response,
      );
      if (!mounted) return;
      setState(() {
        _observations = widget.repository.observations(widget.report.id);
      });
      RenovaFeedback.show(
        context,
        message: 'Votre réponse a été transmise au propriétaire du chantier.',
        kind: FeedbackKind.success,
      );
    } catch (error) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: _errorText(error),
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _responding = false);
    }
  }

  Future<void> _acknowledge() async {
    setState(() => _acknowledging = true);
    try {
      await widget.repository.acknowledgeReport(widget.report.id);
      if (!mounted) return;
      setState(
        () =>
            _acknowledged = widget.repository.hasAcknowledged(widget.report.id),
      );
      RenovaFeedback.show(
        context,
        message: 'Votre accusé de réception a été enregistré.',
        kind: FeedbackKind.success,
      );
    } catch (error) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: _errorText(error),
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _acknowledging = false);
    }
  }

  Future<void> _addObservation() async {
    final value = _observation.text.trim();
    if (value.isEmpty) {
      RenovaFeedback.show(
        context,
        message: 'Écrivez une observation avant de l’envoyer.',
        kind: FeedbackKind.warning,
      );
      return;
    }
    setState(() => _savingObservation = true);
    try {
      await widget.repository.addObservation(
        reportVersionId: widget.report.id,
        body: value,
      );
      if (!mounted) return;
      _observation.clear();
      setState(
        () => _observations = widget.repository.observations(widget.report.id),
      );
      RenovaFeedback.show(
        context,
        message: 'Votre observation a été transmise à l’équipe du chantier.',
        kind: FeedbackKind.success,
      );
    } catch (error) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: _errorText(error),
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _savingObservation = false);
    }
  }
}

class _EmptyReports extends StatelessWidget {
  const _EmptyReports({required this.canPublish, required this.onCreate});
  final bool canPublish;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.description_outlined,
            size: 44,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 14),
          Text(
            canPublish
                ? 'Aucun rapport publié'
                : 'Aucun rapport officiel disponible',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            canPublish
                ? 'Publiez le premier compte rendu de ce chantier.'
                : 'Les rapports apparaîtront ici après publication par l’équipe technique.',
            textAlign: TextAlign.center,
          ),
          if (canPublish) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('Rédiger un rapport'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 40),
          const SizedBox(height: 12),
          const Text('Le contenu du chantier n’a pas pu être chargé.'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    ),
  );
}

class _LoadingReportState extends StatelessWidget {
  const _LoadingReportState();
  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 12),
        Text('Chargement du rapport…'),
      ],
    ),
  );
}

String _dateLabel(DateTime? date) {
  if (date == null) return 'Date inconnue';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String _errorText(Object error) {
  if (error is PostgrestException && error.code == '42501') {
    return 'Votre compte ne dispose pas des droits nécessaires à cette action.';
  }
  if (error is FunctionException) {
    return 'Le service sécurisé n’a pas pu traiter la demande. Réessayez.';
  }
  return 'La demande a échoué. Vérifiez votre connexion puis réessayez.';
}
