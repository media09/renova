import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/feedback/renova_feedback.dart';
import 'takeoff_engine.dart';

/// Calculatrice BTP autonome : aucune requête réseau n'est effectuée ici.
class OfflineQuantityCalculatorPage extends StatefulWidget {
  const OfflineQuantityCalculatorPage({super.key});
  @override State<OfflineQuantityCalculatorPage> createState() => _OfflineQuantityCalculatorPageState();
}

class _OfflineQuantityCalculatorPageState extends State<OfflineQuantityCalculatorPage> {
  final _form = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {
    'length': TextEditingController(text: '10'),
    'width': TextEditingController(text: '8'),
    'height': TextEditingController(text: '0.15'),
    'count': TextEditingController(text: '1'),
    'waste': TextEditingController(text: '5'),
    'cement': TextEditingController(text: '350'),
    'sand': TextEditingController(text: '0.45'),
    'gravel': TextEditingController(text: '0.80'),
    'blocks': TextEditingController(text: '12.5'),
    'openings': TextEditingController(text: '0'),
    'bag': TextEditingController(text: '50'),
    'yield': TextEditingController(text: '10'),
    'coats': TextEditingController(text: '2'),
    'plaster': TextEditingController(text: '0.015'),
    'slope': TextEditingController(text: '1.10'),
    'steel': TextEditingController(text: '100'),
    'compaction': TextEditingController(text: '1.15'),
    'diameter': TextEditingController(text: '12'),
  };
  String _category = 'slab';
  TakeoffCalculation? _result;
  String? _error;
  bool _saving = false;
  List<Map<String, dynamic>> _history = [];

  double _n(String key) => double.parse(_fields[key]!.text.trim().replaceAll(',', '.'));
  bool get _needsHeight => !{'tiling','custom','roofing','waterproofing','doors_windows','electrical','plumbing','gutters','reinforcement'}.contains(_category);
  bool get _needsWidth => !{'electrical','plumbing','gutters','reinforcement'}.contains(_category);
  bool get _isWall => {'masonry','painting','plaster','fence'}.contains(_category);

  @override void initState() { super.initState(); _loadHistory(); }
  @override void dispose() { for (final c in _fields.values) { c.dispose(); } super.dispose(); }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('renova_offline_takeoff_history_v1');
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as List;
      if (mounted) setState(() => _history = decoded.map((e) => Map<String,dynamic>.from(e as Map)).toList());
    } catch (_) { await prefs.remove('renova_offline_takeoff_history_v1'); }
  }

  Future<void> _persistHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('renova_offline_takeoff_history_v1', jsonEncode(_history));
  }

  void _calculate() {
    if (!_form.currentState!.validate()) return;
    try {
      final result = TakeoffEngine.calculate(
        category: _category, length: _n('length'), width: _needsWidth ? _n('width') : 1,
        height: _needsHeight ? _n('height') : 1, count: _n('count'),
        wastePercent: _n('waste'), cementKgPerM3: _n('cement'),
        sandM3PerM3: _n('sand'), gravelM3PerM3: _n('gravel'),
        blockPerM2: _n('blocks'), openingAreaM2: _n('openings'),
        bagWeightKg: _n('bag'), paintYieldM2PerL: _n('yield'),
        paintCoats: _n('coats'), plasterThicknessM: _n('plaster'),
        roofSlopeFactor: _n('slope'), steelKgPerM3: _n('steel'),
        backfillCompactionFactor: _n('compaction'),
        barDiameterMm: _n('diameter'),
      );
      setState(() { _result = result; _error = null; });
    } on ArgumentError catch (e) { setState(() { _result = null; _error = e.message.toString(); }); }
    catch (_) { setState(() { _result = null; _error = 'Vérifiez les paramètres saisis.'; }); }
  }

  Map<String,dynamic> _snapshot() {
    final result = _result!;
    return {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'title': TakeoffEngine.categories[_category],
      'category': _category,
      'created_at': DateTime.now().toIso8601String(),
      'quantity': result.quantity, 'unit': result.unit,
      'formula': result.formula, 'assumptions': result.assumptions,
      'materials': result.materials.map((m) => {
        'name': m.name, 'quantity': m.quantity, 'unit': m.unit,
        'with_waste': m.quantityWithWaste, 'waste': m.wastePercent, 'basis': m.basis,
      }).toList(),
      'inputs': _fields.map((k,v) => MapEntry(k, v.text)),
    };
  }

  Future<void> _saveLocally() async {
    if (_result == null || _saving) return;
    setState(() => _saving = true);
    try {
      _history.insert(0, _snapshot());
      if (_history.length > 100) _history = _history.take(100).toList();
      await _persistHistory();
      if (mounted) RenovaFeedback.show(context, message: 'Calcul enregistré sur cet appareil.', kind: FeedbackKind.success);
    } catch (_) {
      if (mounted) RenovaFeedback.show(context, message: 'Impossible d’enregistrer ce calcul localement.', kind: FeedbackKind.error);
    } finally { if (mounted) setState(() => _saving = false); }
  }

  void _showHistoryDetails(Map<String, dynamic> entry) {
    final materials = (entry['materials'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map)).toList();
    showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(entry['title'].toString()),
      content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
        children: [
          Text('${(entry['quantity'] as num).toStringAsFixed(3)} ${entry['unit']}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(entry['formula'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8), Text(entry['assumptions'].toString()),
          if (materials.isNotEmpty) ...[
            const Divider(height: 24), const Text('Matériaux estimés', style: TextStyle(fontWeight: FontWeight.w800)),
            ...materials.map((m) => ListTile(
              contentPadding: EdgeInsets.zero, title: Text(m['name'].toString()),
              subtitle: Text(m['basis'].toString()),
              trailing: Text('${(m['with_waste'] as num).toStringAsFixed(2)} ${m['unit']}'),
            )),
          ],
        ],
      ))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fermer'))],
    ));
  }

  Future<void> _deleteHistory(String id) async {
    setState(() => _history.removeWhere((e) => e['id'] == id));
    await _persistHistory();
  }

  Widget _number(String key, String label, String unit, {bool mustBePositive = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: _fields[key], keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, suffixText: unit, border: const OutlineInputBorder()),
        validator: (value) {
          final n = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
          if (n == null || !n.isFinite || n < 0 || (mustBePositive && n == 0)) return 'Saisissez une valeur valide.';
          return null;
        },
      ),
    );
  }

  @override Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Calculatrice BTP autonome')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(color: colors.primaryContainer, child: Padding(padding: const EdgeInsets.all(16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.offline_bolt_outlined, color: colors.onPrimaryContainer, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Text('Les calculs sont exécutés sur votre téléphone. Aucune API ni connexion Internet n’est utilisée pour obtenir les résultats.', style: TextStyle(color: colors.onPrimaryContainer, fontWeight: FontWeight.w600))),
        ]))),
        const SizedBox(height: 12),
        Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          DropdownButtonFormField<String>(
            value: _category, isExpanded: true, decoration: const InputDecoration(labelText: 'Travail à calculer', border: OutlineInputBorder()),
            items: TakeoffEngine.categories.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (v) => setState(() { _category = v ?? 'slab'; _result = null; }),
          ),
          const SizedBox(height: 12),
          Text('Dimensions principales', style: Theme.of(context).textTheme.titleMedium),
          _number('length', _isWall ? 'Longueur totale des murs' : 'Longueur', 'm'),
          if (_needsWidth) _number('width', 'Largeur', 'm'),
          if (_needsHeight) _number('height', _category == 'excavation' ? 'Profondeur' : _isWall ? 'Hauteur des murs' : 'Épaisseur / hauteur', 'm'),
          _number('count', 'Nombre d’éléments / surfaces', 'unité'),
          _number('waste', 'Marge de pertes', '%', mustBePositive: false),
          if (_isWall || _category == 'tiling') _number('openings', 'Surface totale à déduire (portes, fenêtres, réservations)', 'm²', mustBePositive: false),
          if ({'concrete','slab','screed'}.contains(_category)) ...[
            const Divider(height: 24), Text('Dosage et conditionnement', style: Theme.of(context).textTheme.titleMedium),
            _number('cement', 'Ciment par m³', 'kg'),
            _number('bag', 'Poids du sac de ciment', 'kg'),
            if (_category != 'screed') ...[
              _number('sand', 'Sable par m³', 'm³'),
              _number('gravel', 'Gravier par m³', 'm³'),
            ],
          ],
          if (_category == 'masonry' || _category == 'fence') _number('blocks', 'Blocs par m²', 'blocs'),
          if (_category == 'painting') ...[
            const Divider(height: 24), Text('Peinture', style: Theme.of(context).textTheme.titleMedium),
            _number('yield', 'Rendement fabricant', 'm²/L'),
            _number('coats', 'Nombre de couches', 'couches'),
          ],
          if (_category == 'plaster') _number('plaster', 'Épaisseur moyenne de l’enduit', 'm'),
          if (_category == 'roofing') _number('slope', 'Coefficient de pente', '×'),
          if (_category == 'steel') _number('steel', 'Ratio indicatif acier / béton', 'kg/m³'),
          if (_category == 'backfill') _number('compaction', 'Coefficient d’approvisionnement', '×'),
          if (_category == 'reinforcement') _number('diameter', 'Diamètre des barres', 'mm'),
          FilledButton.icon(onPressed: _calculate, icon: const Icon(Icons.calculate_outlined), label: const Text('Calculer maintenant')),
        ])),
        if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: TextStyle(color: colors.error))],
        if (_result != null) ...[
          const SizedBox(height: 18),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('RÉSULTAT', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: colors.primary, letterSpacing: 1.2)),
            const SizedBox(height: 6),
            Text('${_result!.quantity.toStringAsFixed(3)} ${_result!.unit}', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8), Text(_result!.formula, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6), Text(_result!.assumptions),
            if (_result!.materials.isNotEmpty) ...[
              const Divider(height: 24), Text('Matériaux estimés', style: Theme.of(context).textTheme.titleMedium),
              ..._result!.materials.map((m) => ListTile(contentPadding: EdgeInsets.zero, title: Text(m.name), subtitle: Text(m.basis), trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(m.quantityWithWaste.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(m.unit, style: Theme.of(context).textTheme.bodySmall),
              ]))),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _saving ? null : _saveLocally, icon: const Icon(Icons.save_outlined), label: Text(_saving ? 'Enregistrement…' : 'Enregistrer sur cet appareil')),
            TextButton(onPressed: () => setState(() => _result = null), child: const Text('Ne pas enregistrer / nouveau calcul')),
          ]))),
        ],
        const SizedBox(height: 24),
        Row(children: [Expanded(child: Text('Historique local', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))), Text('${_history.length}/100', style: Theme.of(context).textTheme.bodySmall)]),
        const SizedBox(height: 8),
        if (_history.isEmpty) const Text('Aucun calcul sauvegardé. Vous pouvez utiliser la calculatrice sans créer de dossier.'),
        ..._history.map((entry) => Card(child: ListTile(
          leading: const Icon(Icons.history), title: Text(entry['title'].toString()),
          subtitle: Text('${(entry['quantity'] as num).toStringAsFixed(3)} ${entry['unit']} • ${entry['created_at'].toString().substring(0,16).replaceAll('T',' ')}'),
          onTap: () => _showHistoryDetails(entry),
          trailing: IconButton(tooltip: 'Supprimer', onPressed: () => _deleteHistory(entry['id'].toString()), icon: const Icon(Icons.delete_outline)),
        ))),
        const SizedBox(height: 18),
        const Text('Les ratios de matériaux sont des estimations de métré. Les calculs de ferraillage et de structure doivent être réalisés et validés par un ingénieur compétent.', style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}
