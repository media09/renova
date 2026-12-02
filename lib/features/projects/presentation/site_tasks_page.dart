import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/feedback/renova_feedback.dart';
import '../data/workspace_repository.dart';

class SiteTasksPage extends StatefulWidget {
  const SiteTasksPage({super.key, required this.client});
  final SupabaseClient client;
  @override
  State<SiteTasksPage> createState() => _SiteTasksPageState();
}

class _SiteTasksPageState extends State<SiteTasksPage> {
  late final _repository = WorkspaceRepository(widget.client);
  late Future<List<SiteAccessSummary>> _sites = _repository.mySiteAccess();
  SiteAccessSummary? _selected;
  Future<List<SiteTaskSummary>>? _tasks;

  void _select(SiteAccessSummary site) => setState(() {
    _selected = site;
    _tasks = _repository.tasks(site.site.id);
  });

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
                  onPressed: () => _create(selected),
                  icon: const Icon(Icons.add),
                  label: const Text('Nouvelle tâche'),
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
                      if (tasks.isEmpty) {
                        return const Center(
                          child: Text(
                            'Aucune tâche planifiée sur ce chantier.',
                          ),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(18),
                        itemCount: tasks.length,
                        itemBuilder: (context, index) {
                          final task = tasks[index];
                          final done = task.status == 'done';
                          return Card(
                            child: CheckboxListTile(
                              value: done,
                              onChanged:
                                  selected.roleKey == 'owner' ||
                                      selected.roleKey == 'client'
                                  ? null
                                  : (_) => _setStatus(
                                      task,
                                      done ? 'todo' : 'done',
                                    ),
                              title: Text(
                                task.title,
                                style: TextStyle(
                                  decoration: done
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                '${task.status == 'done'
                                    ? 'Terminée'
                                    : task.status == 'in_progress'
                                    ? 'En cours'
                                    : task.status == 'blocked'
                                    ? 'Bloquée'
                                    : 'À faire'}${task.dueOn == null ? '' : ' · Échéance ${_date(task.dueOn!)}'}${task.description == null ? '' : '\n${task.description}'}',
                              ),
                              secondary: Icon(
                                task.priority == 'urgent'
                                    ? Icons.priority_high
                                    : Icons.task_alt,
                              ),
                              controlAffinity: ListTileControlAffinity.trailing,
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
        due = TextEditingController();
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
                  TextFormField(
                    controller: due,
                    decoration: const InputDecoration(
                      labelText: 'Échéance (AAAA-MM-JJ, facultative)',
                    ),
                    validator: (v) =>
                        v != null &&
                            v.isNotEmpty &&
                            DateTime.tryParse(v) == null
                        ? 'Utilisez le format AAAA-MM-JJ.'
                        : null,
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
        dueOn: due.text.isEmpty ? null : due.text,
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
      due.dispose();
    }
  }

  Future<void> _setStatus(SiteTaskSummary task, String status) async {
    try {
      await _repository.updateTaskStatus(task.id, status);
      if (mounted && _selected != null) _select(_selected!);
    } catch (_) {
      if (mounted) {
        RenovaFeedback.show(
          context,
          message: 'Le statut n’a pas pu être modifié.',
          kind: FeedbackKind.error,
        );
      }
    }
  }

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

String _date(String value) {
  final d = DateTime.tryParse(value);
  return d == null
      ? value
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
