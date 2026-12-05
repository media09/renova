import 'package:flutter/material.dart';
import 'beam_laboratory.dart';

class BeamLaboratoryPage extends StatefulWidget {
  const BeamLaboratoryPage({super.key});
  @override
  State<BeamLaboratoryPage> createState() => _BeamLaboratoryPageState();
}

class _BeamLaboratoryPageState extends State<BeamLaboratoryPage> {
  final _span = TextEditingController(text: '4');
  final _load = TextEditingController(text: '10');
  final _modulus = TextEditingController(text: '200');
  final _width = TextEditingController(text: '200');
  final _height = TextEditingController(text: '400');
  final _lab = const BeamLaboratory();
  SimplySupportedBeamResult? _result;
  String? _error;

  @override
  void dispose() {
    _span.dispose(); _load.dispose(); _modulus.dispose(); _width.dispose(); _height.dispose();
    super.dispose();
  }

  void _calculate() {
    final values = [_span, _load, _modulus, _width, _height]
        .map((controller) => double.tryParse(controller.text.replaceAll(',', '.')))
        .toList();
    if (values.any((value) => value == null)) {
      setState(() { _result = null; _error = 'Vérifiez les cinq valeurs numériques.'; });
      return;
    }
    try {
      final result = _lab.analyse(
        spanM: values[0]!, uniformLoadKnPerM: values[1]!,
        elasticModulusGpa: values[2]!, widthMm: values[3]!, heightMm: values[4]!,
      );
      setState(() { _result = result; _error = null; });
    } on ArgumentError catch (error) {
      setState(() { _result = null; _error = error.message.toString(); });
    }
  }

  Widget _field(TextEditingController controller, String label, String suffix) =>
      TextField(controller: controller, keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, suffixText: suffix, border: const OutlineInputBorder()));

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('RENOVA LAB', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: colors.primary, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text('Résistance des matériaux', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Étudiez une poutre simplement appuyée soumise à une charge uniformément répartie. Modifiez les paramètres et observez les effets sur les réactions, le moment et la flèche.'),
      const SizedBox(height: 18),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Paramètres de l’expérience', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: _field(_span, 'Portée', 'm')), const SizedBox(width: 10), Expanded(child: _field(_load, 'Charge répartie', 'kN/m'))]),
        const SizedBox(height: 12),
        _field(_modulus, 'Module d’élasticité E', 'GPa'),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: _field(_width, 'Largeur b', 'mm')), const SizedBox(width: 10), Expanded(child: _field(_height, 'Hauteur h', 'mm'))]),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _calculate, icon: const Icon(Icons.science_outlined), label: const Text('Lancer la simulation'))),
      ]))),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: colors.errorContainer, borderRadius: BorderRadius.circular(12)), child: Text(_error!)),
      ],
      if (_result != null) ...[
        const SizedBox(height: 18),
        Text('Résultats calculés', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        _ResultTile(label: 'Réaction à chaque appui', value: '${_result!.leftReactionKn.toStringAsFixed(2)} kN'),
        _ResultTile(label: 'Effort tranchant maximal', value: '${_result!.maxShearKn.toStringAsFixed(2)} kN'),
        _ResultTile(label: 'Moment fléchissant maximal', value: '${_result!.maxMomentKnm.toStringAsFixed(2)} kN·m'),
        _ResultTile(label: 'Flèche maximale (au milieu)', value: '${_result!.maxDeflectionMm.toStringAsFixed(3)} mm'),
        _ResultTile(label: 'Moment quadratique I', value: '${_result!.secondMomentOfAreaM4.toStringAsExponential(3)} m⁴'),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Formules utilisées', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Réactions : R = qL / 2\nMoment maximal : Mmax = qL² / 8\nInertie rectangulaire : I = b h³ / 12\nFlèche maximale : δ = 5 q L⁴ / (384 E I)'),
          const SizedBox(height: 8),
          Text('Le modèle suppose un comportement élastique linéaire, une section rectangulaire constante, de petites déformations et des appuis idéalisés.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
        ]))),
      ],
      const SizedBox(height: 12),
      Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: colors.errorContainer.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(12)),
        child: const Text('Simulation pédagogique uniquement. Ce modèle simplifié ne vérifie ni la résistance ultime, ni le flambement, ni le cisaillement réglementaire, ni les armatures, ni les critères complets de service. Ne l’utilisez pas pour dimensionner un ouvrage réel.')),
    ]);
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(child: ListTile(
    title: Text(label), trailing: Text(value, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
  ));
}
