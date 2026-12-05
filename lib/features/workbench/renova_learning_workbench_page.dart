import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/feedback/renova_feedback.dart';

/// Supabase-backed personal workbench for RENOVA's learning and field modules.
class RenovaLearningWorkbenchPage extends StatefulWidget {
  const RenovaLearningWorkbenchPage({super.key, required this.client});
  final SupabaseClient client;

  @override
  State<RenovaLearningWorkbenchPage> createState() => _RenovaLearningWorkbenchPageState();
}

class _RenovaLearningWorkbenchPageState extends State<RenovaLearningWorkbenchPage> {
  int _module = 0;
  final List<_WorkbenchRecord> _records = [];
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _a = TextEditingController();
  final _b = TextEditingController();
  final _c = TextEditingController();
  String _result = '';
  bool _valid = false;
  bool _loadingRecords = true;
  bool _saving = false;
  String? _recordsError;

  static const _moduleKeys = <String>['academy','materials_lab','simulator','plan_intelligence','challenge','career'];

  static const _modules = <_ModuleInfo>[
    _ModuleInfo('ACADEMY', 'Apprendre, enseigner et évaluer', Icons.school_rounded,
      'Préparez un cours, une séance pratique ou une évaluation.'),
    _ModuleInfo('MATERIALS LAB', 'Essais et contrôle des matériaux', Icons.science_rounded,
      'Consignez les éprouvettes, les mesures et les résultats d’essais.'),
    _ModuleInfo('SIMULATOR', 'Scénarios de chantier', Icons.view_timeline_rounded,
      'Évaluez l’effet des ressources, coûts et retards sur un scénario.'),
    _ModuleInfo('PLAN INTELLIGENCE', 'Mesurer et exploiter un plan', Icons.architecture_rounded,
      'Calibrez une échelle puis calculez longueurs et surfaces relevées.'),
    _ModuleInfo('CHALLENGE', 'Défis et évaluations techniques', Icons.emoji_events_rounded,
      'Créez un défi, saisissez un score et suivez la progression.'),
    _ModuleInfo('CAREER', 'Compétences et portfolio', Icons.badge_rounded,
      'Construisez un profil de compétences et documentez vos réalisations.'),
  ];

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  @override
  void dispose() {
    _title.dispose(); _description.dispose(); _a.dispose(); _b.dispose(); _c.dispose();
    super.dispose();
  }

  void _select(int index) {
    setState(() {
      _module = index; _title.clear(); _description.clear();
      _a.clear(); _b.clear(); _c.clear(); _result = ''; _valid = false;
    });
  }

  Future<void> _loadRecords() async {
    setState(() { _loadingRecords = true; _recordsError = null; });
    try {
      final userId = widget.client.auth.currentUser?.id;
      if (userId == null) throw const AuthException('Session expirée.');
      final rows = await widget.client
          .from('professional_workbench_records')
          .select('id,module_key,title,description,result_text,created_at')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(200);
      if (!mounted) return;
      setState(() {
        _records
          ..clear()
          ..addAll(rows.map((row) => _WorkbenchRecord(
            id: row['id'] as String,
            module: row['module_key'] as String,
            title: row['title'] as String,
            detail: (row['description'] as String?)?.isNotEmpty == true
                ? row['description'] as String
                : (row['result_text'] as String? ?? ''),
            createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
          )));
      });
    } catch (_) {
      if (mounted) setState(() => _recordsError =
          'Impossible de charger vos éléments. Vérifiez votre connexion puis réessayez.');
    } finally {
      if (mounted) setState(() => _loadingRecords = false);
    }
  }

  double? _number(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _calculate() {
    final a = _number(_a), b = _number(_b), c = _number(_c);
    if (a == null || a <= 0 || b == null || b <= 0) {
      setState(() { _result = 'Saisissez des valeurs numériques strictement positives.'; _valid = false; });
      return;
    }
    String output;
    switch (_module) {
      case 1: // compressive strength = load / loaded area
        if (c == null || c <= 0) {
          setState(() { _result = 'Renseignez la surface chargée en mm².'; _valid = false; });
          return;
        }
        final strength = a * 1000 / c; // kN / mm² -> MPa
        output = 'Résistance à la compression : ${strength.toStringAsFixed(2)} MPa';
        break;
      case 2:
        if (c == null || c < 0) {
          setState(() { _result = 'Le retard doit être positif ou nul.'; _valid = false; });
          return;
        }
        final cost = a * b;
        output = 'Coût direct estimé : ${cost.toStringAsFixed(0)} FCFA\nDurée ajustée : ${(b + c).toStringAsFixed(1)} jours';
        break;
      case 3:
        final scale = c;
        if (scale == null || scale <= 0) {
          setState(() { _result = 'Indiquez l’échelle réelle en mètres par unité mesurée.'; _valid = false; });
          return;
        }
        output = 'Longueur réelle : ${(a * scale).toStringAsFixed(3)} m\nSurface réelle : ${(a * b * scale * scale).toStringAsFixed(3)} m²';
        break;
      default:
        output = 'Score obtenu : ${a.toStringAsFixed(0)} / ${b.toStringAsFixed(0)}\nProgression : ${(a / b * 100).clamp(0, 100).toStringAsFixed(1)} %';
        break;
    }
    setState(() { _result = output; _valid = true; });
  }

  Future<void> _save() async {
    final name = _title.text.trim();
    final requiresCalculation = _module != 0 && _module != 5;
    if (name.length < 2 || (requiresCalculation && !_valid) || _saving) {
      RenovaFeedback.show(context,
        message: 'Donnez un titre et, pour un calcul, obtenez un résultat valide avant l’enregistrement.',
        kind: FeedbackKind.warning);
      return;
    }
    final userId = widget.client.auth.currentUser?.id;
    if (userId == null) {
      RenovaFeedback.show(context, message: 'Connectez-vous pour enregistrer vos travaux.',
        kind: FeedbackKind.error);
      return;
    }
    setState(() => _saving = true);
    try {
      final row = await widget.client.from('professional_workbench_records').insert({
        'user_id': userId,
        'module_key': _moduleKeys[_module],
        'title': name,
        'description': _description.text.trim(),
        'input_values': {'a': _a.text, 'b': _b.text, 'c': _c.text},
        'result_text': _result,
      }).select('id,module_key,title,description,result_text,created_at').single();
      if (!mounted) return;
      setState(() {
        _records.insert(0, _WorkbenchRecord(
          id: row['id'] as String,
          module: row['module_key'] as String,
          title: row['title'] as String,
          detail: (row['description'] as String?)?.isNotEmpty == true
              ? row['description'] as String : row['result_text'] as String,
          createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
        ));
        _title.clear(); _description.clear();
      });
      RenovaFeedback.show(context, message: 'Votre élément est enregistré dans votre compte RENOVA.',
        kind: FeedbackKind.success);
    } catch (_) {
      if (mounted) RenovaFeedback.show(context,
        message: 'Enregistrement impossible. Vérifiez votre connexion et réessayez.',
        kind: FeedbackKind.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteRecord(_WorkbenchRecord record) async {
    try {
      await widget.client.from('professional_workbench_records')
          .delete().eq('id', record.id)
          .eq('user_id', widget.client.auth.currentUser!.id);
      if (mounted) setState(() => _records.removeWhere((item) => item.id == record.id));
    } catch (_) {
      if (mounted) RenovaFeedback.show(context,
        message: 'Suppression impossible. Réessayez.',
        kind: FeedbackKind.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _modules[_module];
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('RENOVA • Espaces spécialisés')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Text('APPRENDRE • ANALYSER • PROGRESSER',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
        const SizedBox(height: 8),
        Text('Votre atelier technique', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        SizedBox(height: 112, child: ListView.separated(scrollDirection: Axis.horizontal,
          itemCount: _modules.length, separatorBuilder: (_, __) => const SizedBox(width: 9),
          itemBuilder: (context, i) => SizedBox(width: 148, child: _ModuleChip(
            info: _modules[i], selected: i == _module, onTap: () => _select(i))))),
        const SizedBox(height: 16),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(info.icon, color: colors.primary, size: 27), const SizedBox(width: 10),
            Expanded(child: Text(info.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)))]),
          const SizedBox(height: 5), Text(info.subtitle, style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8), Text(info.description),
          const Divider(height: 28),
          _moduleForm(),
        ]))),
        if (_result.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(color: _valid ? colors.primaryContainer : colors.errorContainer,
            child: Padding(padding: const EdgeInsets.all(16), child: Text(_result, style: const TextStyle(fontWeight: FontWeight.w700)))),
        ],
        const SizedBox(height: 18),
        Row(children: [Expanded(child: Text('Mes éléments enregistrés (${_records.length})',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))), IconButton(onPressed: _loadRecords, tooltip: 'Actualiser', icon: const Icon(Icons.refresh))]),
        const SizedBox(height: 8),
        if (_loadingRecords) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
        if (_recordsError != null) TextButton.icon(onPressed: _loadRecords, icon: const Icon(Icons.refresh), label: Text(_recordsError!)),
        if (!_loadingRecords && _records.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Aucun élément enregistré pour le moment.'))),
        ..._records.map((r) => Card(child: ListTile(
          leading: const Icon(Icons.assignment_outlined), title: Text(r.title),
          subtitle: Text('${r.module} • ${r.detail}'),
          trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _deleteRecord(r))))),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(
          color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
          child: const Text('Important : les résultats de ce poste de travail sont indicatifs. Les essais normatifs, décisions de chantier, métrés contractuels et évaluations officielles nécessitent des protocoles, sources et validations appropriés. Les éléments enregistrés sont privés à votre compte RENOVA et synchronisés avec Supabase.')),
      ]),
    );
  }

  Widget _moduleForm() {
    final isAcademy = _module == 0, isMaterials = _module == 1, isSimulator = _module == 2;
    final isPlan = _module == 3, isChallenge = _module == 4;
    final first = isMaterials ? 'Charge de rupture (kN)' : isSimulator ? 'Coût unitaire (FCFA)' : isPlan ? 'Longueur mesurée (unité)' : 'Score obtenu';
    final second = isMaterials ? '—' : isSimulator ? 'Quantité de ressources' : isPlan ? 'Largeur mesurée (unité)' : 'Score maximal';
    final third = isMaterials ? 'Surface chargée (mm²)' : isSimulator ? 'Retard (jours)' : isPlan ? 'Mètres par unité (échelle)' : '';
    if (isAcademy || _module == 5) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(isAcademy ? 'Créer une activité pédagogique' : 'Ajouter une compétence ou réalisation',
          style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: InputDecoration(labelText: isAcademy ? 'Titre du cours / devoir / examen' : 'Compétence ou réalisation', border: const OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _description, minLines: 3, maxLines: 5,
          decoration: InputDecoration(labelText: isAcademy ? 'Objectifs, consignes, contenu et critères' : 'Niveau, expérience, contexte et preuves', border: const OutlineInputBorder())),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.add), label: Text(_saving ? 'Enregistrement…' : 'Enregistrer dans mon compte')),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(isMaterials ? 'Essai de compression — saisie des mesures' : isSimulator ? 'Estimation simplifiée de scénario' : isPlan ? 'Mesure calibrée' : 'Résultat du défi',
        style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      TextField(controller: _a, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: first, border: const OutlineInputBorder())),
      const SizedBox(height: 10),
      TextField(controller: _b, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: second, border: const OutlineInputBorder())),
      if (!isChallenge) ...[
        const SizedBox(height: 10),
        TextField(controller: _c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: third, border: const OutlineInputBorder())),
      ],
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _calculate, icon: const Icon(Icons.calculate_rounded), label: const Text('Calculer / analyser')),
      if (_result.isNotEmpty) ...[
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Nom de cet essai / scénario / mesure / défi', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: _description, decoration: const InputDecoration(labelText: 'Notes et observations (facultatif)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _valid && !_saving ? _save : null, icon: const Icon(Icons.save_outlined), label: Text(_saving ? 'Enregistrement…' : 'Enregistrer dans mon compte')),
      ],
    ]);
  }
}

class _ModuleInfo {
  const _ModuleInfo(this.name, this.subtitle, this.icon, this.description);
  final String name, subtitle, description;
  final IconData icon;
}
class _WorkbenchRecord {
  const _WorkbenchRecord({required this.id, required this.module, required this.title, required this.detail, required this.createdAt});
  final String id, module, title, detail;
  final DateTime createdAt;
}
class _ModuleChip extends StatelessWidget {
  const _ModuleChip({required this.info, required this.selected, required this.onTap});
  final _ModuleInfo info;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(color: selected ? colors.primaryContainer : null, child: InkWell(
      borderRadius: BorderRadius.circular(12), onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(info.icon, color: selected ? colors.primary : colors.onSurfaceVariant),
          const SizedBox(height: 7),
          Text(info.name, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
          Text(info.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall),
        ]))),
    );
  }
}
