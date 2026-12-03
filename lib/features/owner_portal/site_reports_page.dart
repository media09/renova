import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/feedback/renova_feedback.dart';
import '../projects/data/workspace_repository.dart';
import 'site_documents_page.dart';

class SiteReportsPage extends StatefulWidget {
  const SiteReportsPage({
    super.key,
    required this.client,
    required this.repository,
    required this.access,
  });
  final SupabaseClient client;
  final WorkspaceRepository repository;
  final SiteAccessSummary access;
  @override
  State<SiteReportsPage> createState() => _SiteReportsPageState();
}

class _SiteReportsPageState extends State<SiteReportsPage> {
  late Future<bool> _canPublish = widget.repository.canPublishReports(
    widget.access.site.id,
  );
  late Future<List<SiteReportVersionSummary>> _reports = widget.repository
      .reportVersions(widget.access.site.id);
  late Future<List<SiteMilestoneSummary>> _milestones = widget.repository
      .milestones(widget.access.site.id);
  late Future<num?> _overallProgress = widget.repository
      .siteOverallProgress(widget.access.site.id);
  bool _canManageMilestones = false;

  @override
  void initState() {
    super.initState();
    _loadMilestonePermission();
  }

  Future<void> _loadMilestonePermission() async {
    try {
      final site = await widget.client.from('construction_sites')
          .select('organization_id').eq('id', widget.access.site.id).single();
      final allowed = await widget.client.rpc('has_organization_permission', params: {
        'p_organization_id': site['organization_id'],
        'p_permission': 'sites.manage',
      });
      if (mounted) setState(() => _canManageMilestones = allowed == true);
    } catch (_) {
      if (mounted) setState(() => _canManageMilestones = false);
    }
  }

  Future<void> _inviteOwner() async {
    final email = TextEditingController();
    final form = GlobalKey<FormState>();
    final values = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Inviter le propriétaire'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Le propriétaire pourra créer son compte RENOVA puis rejoindre ce chantier avec un accès dédié.'),
              const SizedBox(height: 14),
              TextFormField(
                controller: email,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Adresse e-mail du propriétaire', prefixIcon: Icon(Icons.mail_outline)),
                validator: (value) {
                  final address = value?.trim() ?? '';
                  return RegExp(r'^[^\\s@]+@[^\\s@]+\\.[^\\s@]+
    setState(() {
      _canPublish = widget.repository.canPublishReports(widget.access.site.id);
      _reports = widget.repository.reportVersions(widget.access.site.id);
      _milestones = widget.repository.milestones(widget.access.site.id);
      _overallProgress = widget.repository.siteOverallProgress(widget.access.site.id);
    });
    _loadMilestonePermission();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.access.site.name),
      actions: [
        if (_canManageMilestones)
          IconButton(
            tooltip: 'Inviter le propriétaire',
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: _inviteOwner,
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
                  canUpdate: canPublish,
                  canCreate: _canManageMilestones,
                  onUpdate: _updateMilestone,
                  onCreate: _createMilestone,
                ),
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
                            canRespond: canPublish,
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
    try {
      final availableMilestones = await widget.repository.milestones(widget.access.site.id);
      final values = await showDialog<Map<String, String>?>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Publier un rapport de chantier'),
          content: Form(
            key: formKey,
            child: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      autofocus: true,
                      validator: (value) =>
                          value == null || value.trim().length < 3
                          ? 'Saisissez un titre plus précis.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Titre du rapport',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: body,
                      minLines: 4,
                      maxLines: 8,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Décrivez l’avancement du chantier.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Compte rendu',
                        alignLabelWithHint: true,
                      ),
                    ),
                    if (availableMilestones.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        value: selectedMilestoneId,
                        decoration: const InputDecoration(labelText: 'Jalon associé (facultatif)'),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Rapport général du chantier')),
                          ...availableMilestones.map((m) => DropdownMenuItem<String?>(value: m.id, child: Text(m.title))),
                        ],
                        onChanged: (value) => selectedMilestoneId = value,
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: progress,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final parsed = double.tryParse(
                          value.trim().replaceAll(',', '.'),
                        );
                        return parsed == null || parsed < 0 || parsed > 100
                            ? 'Indiquez un pourcentage entre 0 et 100.'
                            : null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Avancement global (facultatif)',
                        suffixText: '%',
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'La publication crée une version officielle horodatée. Elle ne pourra pas être modifiée; un correctif devra être publié comme nouvelle version.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, {
                    'title': title.text.trim(),
                    'body': body.text.trim(),
                    'progress': progress.text.trim(),
                    'milestoneId': selectedMilestoneId ?? '',
                  });
                }
              },
              icon: const Icon(Icons.publish_outlined),
              label: const Text('Publier'),
            ),
          ],
        ),
      );
      if (values == null) return;
      final progressText = values['progress']!;
      final parsedProgress = progressText.isEmpty
          ? null
          : double.parse(progressText.replaceAll(',', '.'));
      final milestoneId = values['milestoneId']!;
      if (milestoneId.isNotEmpty) {
        await widget.repository.publishMilestoneReport(
          milestoneId: milestoneId,
          title: values['title']!,
          body: values['body']!,
          progressPercent: parsedProgress,
        );
      } else {
        await widget.repository.publishReport(
          siteId: widget.access.site.id,
          title: values['title']!,
          body: values['body']!,
          progressPercent: parsedProgress,
        );
      }
      if (!mounted) return;
      _reload();
      RenovaFeedback.show(
        context,
        message: 'Le rapport officiel a été publié.',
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
      title.dispose();
      body.dispose();
      progress.dispose();
    }
  }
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
).hasMatch(address)
                      ? null
                      : 'Saisissez une adresse e-mail valide.';
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
          FilledButton.icon(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialogContext, email.text.trim().toLowerCase());
            },
            icon: const Icon(Icons.send_rounded),
            label: const Text('Créer l’invitation'),
          ),
        ],
      ),
    );
    email.dispose();
    if (values == null) return;

    try {
      final response = await widget.client.functions.invoke(
        'create-site-invitation',
        body: {
          'siteId': widget.access.site.id,
          'email': values,
          'role': 'owner',
          'canViewFinances': false,
          'canViewDocuments': true,
          'canPostObservations': true,
        },
      );
      final data = response.data;
      if (data is! Map || data['invitationUrl'] is! String) {
        throw const FormatException('Lien d’invitation manquant.');
      }
      final link = data['invitationUrl'] as String;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Invitation prête'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Une invitation sécurisée a été créée pour $values. Elle expire après 7 jours.'),
              const SizedBox(height: 12),
              SelectableText(link, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 8),
              const Text('Le propriétaire doit se connecter ou créer son compte avec cette adresse e-mail avant d’ouvrir le lien.'),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fermer')),
            FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: link));
                Navigator.pop(dialogContext);
                if (mounted) RenovaFeedback.show(context, message: 'Lien copié. Envoyez-le au propriétaire par WhatsApp ou e-mail.', kind: FeedbackKind.success);
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copier le lien'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) RenovaFeedback.show(
        context,
        message: 'L’invitation n’a pas pu être créée. Vérifiez l’adresse e-mail et vos droits sur ce chantier.',
        kind: FeedbackKind.error,
      );
    }
  }

  void _reload() {
    setState(() {
      _canPublish = widget.repository.canPublishReports(widget.access.site.id);
      _reports = widget.repository.reportVersions(widget.access.site.id);
      _milestones = widget.repository.milestones(widget.access.site.id);
      _overallProgress = widget.repository.siteOverallProgress(widget.access.site.id);
    });
    _loadMilestonePermission();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.access.site.name),
      actions: [
        if (_canManageMilestones)
          IconButton(
            tooltip: 'Inviter le propriétaire',
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: _inviteOwner,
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
                  canUpdate: canPublish,
                  canCreate: _canManageMilestones,
                  onUpdate: _updateMilestone,
                  onCreate: _createMilestone,
                ),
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
                            canRespond: canPublish,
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
    try {
      final availableMilestones = await widget.repository.milestones(widget.access.site.id);
      final values = await showDialog<Map<String, String>?>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Publier un rapport de chantier'),
          content: Form(
            key: formKey,
            child: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      autofocus: true,
                      validator: (value) =>
                          value == null || value.trim().length < 3
                          ? 'Saisissez un titre plus précis.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Titre du rapport',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: body,
                      minLines: 4,
                      maxLines: 8,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Décrivez l’avancement du chantier.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Compte rendu',
                        alignLabelWithHint: true,
                      ),
                    ),
                    if (availableMilestones.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        value: selectedMilestoneId,
                        decoration: const InputDecoration(labelText: 'Jalon associé (facultatif)'),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Rapport général du chantier')),
                          ...availableMilestones.map((m) => DropdownMenuItem<String?>(value: m.id, child: Text(m.title))),
                        ],
                        onChanged: (value) => selectedMilestoneId = value,
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: progress,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final parsed = double.tryParse(
                          value.trim().replaceAll(',', '.'),
                        );
                        return parsed == null || parsed < 0 || parsed > 100
                            ? 'Indiquez un pourcentage entre 0 et 100.'
                            : null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Avancement global (facultatif)',
                        suffixText: '%',
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'La publication crée une version officielle horodatée. Elle ne pourra pas être modifiée; un correctif devra être publié comme nouvelle version.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, {
                    'title': title.text.trim(),
                    'body': body.text.trim(),
                    'progress': progress.text.trim(),
                    'milestoneId': selectedMilestoneId ?? '',
                  });
                }
              },
              icon: const Icon(Icons.publish_outlined),
              label: const Text('Publier'),
            ),
          ],
        ),
      );
      if (values == null) return;
      final progressText = values['progress']!;
      final parsedProgress = progressText.isEmpty
          ? null
          : double.parse(progressText.replaceAll(',', '.'));
      final milestoneId = values['milestoneId']!;
      if (milestoneId.isNotEmpty) {
        await widget.repository.publishMilestoneReport(
          milestoneId: milestoneId,
          title: values['title']!,
          body: values['body']!,
          progressPercent: parsedProgress,
        );
      } else {
        await widget.repository.publishReport(
          siteId: widget.access.site.id,
          title: values['title']!,
          body: values['body']!,
          progressPercent: parsedProgress,
        );
      }
      if (!mounted) return;
      _reload();
      RenovaFeedback.show(
        context,
        message: 'Le rapport officiel a été publié.',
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
      title.dispose();
      body.dispose();
      progress.dispose();
    }
  }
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
