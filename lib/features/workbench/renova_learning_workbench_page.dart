import 'package:flutter/material.dart';

/// Offline-first functional workbench for RENOVA's learning and field modules.
/// Records remain in memory in this first slice; persistence/sync is handled
/// separately by the domain repositories.
class RenovaLearningWorkbenchPage extends StatefulWidget {
  const RenovaLearningWorkbenchPage({super.key});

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
  String _category = 'Béton';
  String _result = '';
  String _unit = '';
  bool _valid = false;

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

  double? _number(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _calculate() {
    final a = _number(_a), b = _number(_b), c = _number(_c);
    if (a == null || a <= 0 || b == null || b <= 0) {
      setState(() { _result = 'Saisissez des valeurs numériques strictement positives.'; _valid = false; });
      return;
    }
    String output;
    String unit;
    switch (_module) {
      case 1: // compressive strength = load / loaded area
        if (c == null || c <= 0) {
          setState(() { _result = 'Renseignez la surface chargée en mm².'; _valid = false; });
          return;
        }
        final strength = a * 1000 / c; // kN / mm² -> MPa
        output = 'Résistance à la compression : ${strength.toStringAsFixed(2)} MPa';
        unit = 'MPa';
      case 2:
        if (c == null || c < 0) {
          setState(() { _result = 'Le retard doit être positif ou nul.'; _valid = false; });
          return;
        }
        final cost = a * b;
        output = 'Coût direct estimé : ${cost.toStringAsFixed(0)} FCFA\nDurée ajustée : ${(b + c).toStringAsFixed(1)} jours';
        unit = 'FCFA · jours';
      case 3:
        final scale = c;
        if (scale == null || scale <= 0) {
          setState(() { _result = 'Indiquez l’échelle réelle en mètres par unité mesurée.'; _valid = false; });
          return;
        }
        output = 'Longueur réelle : ${(a * scale).toStringAsFixed(3)} m\nSurface réelle : ${(a * b * scale * scale).toStringAsFixed(3)} m²';
        unit = 'm · m²';
      default:
        output = 'Score obtenu : ${a.toStringAsFixed(0)} / ${b.toStringAsFixed(0)}\nProgression : ${(a / b * 100).clamp(0, 100).toStringAsFixed(1)} %';
        unit = '%';
    }
    setState(() { _result = output; _unit = unit; _valid = true; });
  }

  void _save() {
    final name = _title.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Donnez un titre à cet élément avant de l’enregistrer.')));
      return;
    }
    setState(() {
      _records.insert(0, _WorkbenchRecord(_modules[_module].name, name,
        _description.text.trim().isEmpty ? _result : _description.text.trim(),
        DateTime.now()));
      _title.clear(); _description.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Élément ajouté à la session en cours.')));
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
        Text('Éléments de cette session (${_records.length})',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (_records.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('Aucun élément enregistré dans cette session.'))),
        ..._records.map((r) => Card(child: ListTile(
          leading: const Icon(Icons.assignment_outlined), title: Text(r.title),
          subtitle: Text('${r.module} • ${r.detail}'),
          trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _records.remove(r)))))),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(
          color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
          child: const Text('Important : les résultats de ce poste de travail sont indicatifs. Les essais normatifs, décisions de chantier, métrés contractuels et évaluations officielles nécessitent des protocoles, sources et validations appropriés. Les éléments saisis ici ne sont pas encore synchronisés avec un compte.')),
      ]),
    );
  }

  Widget _moduleForm() {
    final isAcademy = _module == 0, isMaterials = _module == 1, isSimulator = _module == 2;
    final isPlan = _module == 3, isChallenge = _module == 4;
    final first = isMaterials ? 'Charge de rupture (kN)' : isSimulator ? 'Budget unitaire (FCFA)' : isPlan ? 'Longueur mesurée (unité)' : 'Score obtenu';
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
        FilledButton.icon(onPressed: _save, icon: const Icon(Icons.add), label: const Text('Ajouter à ma session')),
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
        OutlinedButton.icon(onPressed: _valid ? _save : null, icon: const Icon(Icons.save_outlined), label: const Text('Conserver dans la session')),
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
  const _WorkbenchRecord(this.module, this.title, this.detail, this.createdAt);
  final String module, title, detail;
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
