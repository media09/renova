import 'package:flutter/material.dart';

import '../../core/feedback/renova_feedback.dart';
import 'calculator_engine.dart';
import 'concrete_volume_calculator.dart';

class CalculatorToolkitPage extends StatefulWidget {
  const CalculatorToolkitPage({super.key,this.onAddToQuotation});
  final Future<void> Function(List<Map<String,dynamic>> lines)? onAddToQuotation;
  @override
  State<CalculatorToolkitPage> createState() => _CalculatorToolkitPageState();
}

class _CalculatorToolkitPageState extends State<CalculatorToolkitPage> {
  CalculatorCategory? _category;

  @override
  Widget build(BuildContext context) {
    final definitions = _category == null
        ? CalculatorCatalog.definitions
        : CalculatorCatalog.forCategory(_category!);
    return LayoutBuilder(builder: (context, box) {
      final horizontal = box.maxWidth < 600 ? 20.0 : 36.0;
      final columns = box.maxWidth > 1050 ? 3 : box.maxWidth > 680 ? 2 : 1;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(horizontal, 28, horizontal, 42),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('BOÎTE À OUTILS', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
              const SizedBox(height: 8),
              Text('Calculatrices BTP', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Des estimations ajustables pour préparer vos travaux. Vérifiez toujours les hypothèses sur le chantier.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 18),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _CategoryChip(label: 'Tout', selected: _category == null, onTap: () => setState(() => _category = null)),
                for (final category in CalculatorCategory.values)
                  _CategoryChip(label: category.label, selected: _category == category, onTap: () => setState(() => _category = category)),
              ]),
              const SizedBox(height: 18),
              GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: columns == 1 ? 3.4 : 2.0,
                children: [
                  if (_category == null || _category == CalculatorCategory.concrete)
                    _CalculatorCard(title: 'Volume de béton', description: 'Volume géométrique d’un ouvrage rectangulaire.', category: 'Béton et maçonnerie', icon: Icons.view_in_ar_outlined, onTap: () => _openConcrete(context)),
                  if (_category == null || _category == CalculatorCategory.estimation)
                    _CalculatorCard(title: 'Conversion d’unités', description: 'Convertissez longueur, surface, volume et masse.', category: 'Estimations', icon: Icons.swap_horiz_rounded, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const UnitConversionPage()))),
                  for (final definition in definitions)
                    _CalculatorCard(
                      title: definition.title,
                      description: definition.description,
                      category: definition.category.label,
                      icon: _iconFor(definition.icon),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CalculatorFormPage(definition: definition,onAddToQuotation:widget.onAddToQuotation))),
                    ),
                ],
              ),
            ]),
          ),
        ),
      );
    });
  }

  void _openConcrete(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: SafeArea(child: ConcreteVolumeCalculatorPage(onAddToQuotation:widget.onAddToQuotation)))));
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});
  final String label; final bool selected; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap());
}

class _CalculatorCard extends StatelessWidget {
  const _CalculatorCard({required this.title, required this.description, required this.category, required this.icon, required this.onTap});
  final String title; final String description; final String category; final IconData icon; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(18), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
      Container(width: 44, height: 44, decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: colors.primary)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Text(category.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.primary, letterSpacing: .5, fontWeight: FontWeight.w700)), const SizedBox(height: 3), Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)), const SizedBox(height: 3), Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant))])),
      const SizedBox(width: 8), Icon(Icons.arrow_forward_rounded, size: 18, color: colors.primary),
    ]))));
  }
}

IconData _iconFor(String key) => switch (key) {
      'mix' => Icons.science_outlined,
      'cement' => Icons.inventory_2_outlined,
      'sand' || 'gravel' => Icons.landscape_outlined,
      'blocks' => Icons.grid_view_rounded,
      'mortar' || 'plaster' => Icons.format_paint_outlined,
      'foundation' || 'footing' || 'beam' => Icons.architecture_outlined,
      'dig' || 'earth' || 'cutfill' => Icons.terrain_outlined,
      'slab' => Icons.crop_square_rounded,
      'steel' => Icons.straighten_rounded,
      'tile' => Icons.dashboard_outlined,
      'paint' => Icons.format_paint_outlined,
      'roof' => Icons.home_work_outlined,
      'stairs' => Icons.stairs,
      'electric' => Icons.electrical_services_outlined,
      'plumbing' => Icons.plumbing_outlined,
      'waste' => Icons.percent_rounded,
      'cost' => Icons.payments_outlined,
      _ => Icons.calculate_outlined,
    };

class CalculatorFormPage extends StatefulWidget {
  const CalculatorFormPage({super.key, required this.definition,this.onAddToQuotation});
  final CalculatorDefinition definition;
  final Future<void> Function(List<Map<String,dynamic>> lines)? onAddToQuotation;
  @override
  State<CalculatorFormPage> createState() => _CalculatorFormPageState();
}

class _CalculatorFormPageState extends State<CalculatorFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controllers = {
    for (final input in widget.definition.inputs)
      input.key: TextEditingController(text: input.initialValue.toString()),
  };
  CalculationResult? _result;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _calculate() {
    if (!_formKey.currentState!.validate()) return;
    try {
      final values = {for (final entry in _controllers.entries) entry.key: double.parse(entry.value.text.trim().replaceAll(',', '.'))};
      setState(() => _result = widget.definition.calculate(values));
    } catch (_) {
      RenovaFeedback.show(context, message: 'Le calcul n’a pas abouti. Vérifiez les dimensions et les unités.', kind: FeedbackKind.error);
    }
  }

  Future<void> _transferToQuotation(CalculationResult result) async {
    final callback = widget.onAddToQuotation;
    if (callback == null) return;
    final available = result.metrics
        .asMap()
        .entries
        .where((entry) => entry.value.value > 0)
        .toList();
    if (available.isEmpty) return;

    final parameters = widget.definition.inputs.map((input) {
      final value = _controllers[input.key]!.text.trim();
      return '${input.label}: $value ${input.unit}';
    }).join(' · ');

    final selected = <int>{for (final entry in available) entry.key};
    final chosen = await showDialog<List<int>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Préparer les postes du devis'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Choisissez les quantités à transférer. Les résultats restent des estimations : vérifiez les unités et renseignez les prix du marché avant d’envoyer le devis.'),
                  const SizedBox(height: 12),
                  for (final entry in available)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selected.contains(entry.key),
                      title: Text(entry.value.label),
                      subtitle: Text('${_formatMetric(entry.value.value)} ${entry.value.unit}'),
                      onChanged: (checked) => setDialogState(() {
                        if (checked == true) {
                          selected.add(entry.key);
                        } else {
                          selected.remove(entry.key);
                        }
                      }),
                    ),
                  const Divider(),
                  Text('Hypothèse : ${widget.definition.assumption}', style: Theme.of(dialogContext).textTheme.bodySmall),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
            FilledButton.icon(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, selected.toList()),
              icon: const Icon(Icons.playlist_add_check_rounded),
              label: Text('Ajouter ${selected.length} poste(s)'),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || chosen.isEmpty || !mounted) return;

    final lines = available
        .where((entry) => chosen.contains(entry.key))
        .map((entry) => <String, dynamic>{
              'description': '${widget.definition.title} — ${entry.value.label}\nCalcul RENOVA : ${result.formula}\nParamètres : $parameters\nHypothèse : ${widget.definition.assumption}',
              'unit': entry.value.unit,
              'quantity': entry.value.value,
              'unit_price': 0,
              'discount_percent': 0,
            })
        .toList();
    await callback(lines);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.definition.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.definition.description, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant)),
              const SizedBox(height: 20),
              Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
                for (var index = 0; index < widget.definition.inputs.length; index++) ...[
                  if (index > 0) const SizedBox(height: 12),
                  TextFormField(
                    key: ValueKey(widget.definition.inputs[index].key),
                    controller: _controllers[widget.definition.inputs[index].key],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) { if (_result != null) setState(() => _result = null); },
                    validator: (value) {
                      final number = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
                      if (number == null || !number.isFinite) return 'Saisissez un nombre valide.';
                      if (number < 0) return 'La valeur ne peut pas être négative.';
                      const zeroAllowed = {'cutVolume', 'fillVolume', 'lightsPerRoom', 'outletsPerRoom', 'wastePercent', 'contingencyPercent', 'overlapPercent', 'unitPrice'};
                      if (number == 0 && !zeroAllowed.contains(widget.definition.inputs[index].key)) return 'La valeur doit être supérieure à zéro.';
                      return null;
                    },
                    decoration: InputDecoration(labelText: widget.definition.inputs[index].label, suffixText: widget.definition.inputs[index].unit),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _calculate, icon: const Icon(Icons.functions_rounded), label: const Text('Calculer'))),
              ]))),
              if (_result case final result?) ...[
                const SizedBox(height: 16),
                _CalculationResultCard(result: result),
                if(widget.onAddToQuotation!=null && result.metrics.any((metric)=>metric.value>0))...[
                  const SizedBox(height:12),
                  SizedBox(
                    width:double.infinity,
                    child:OutlinedButton.icon(
                      onPressed:()=>_transferToQuotation(result),
                      icon:const Icon(Icons.add_shopping_cart_rounded),
                      label:const Text('Ajouter les quantités au devis'),
                    ),
                  ),
                  const SizedBox(height:6),
                  Text('Les quantités calculées seront ajoutées comme postes. Vous pourrez compléter les prix unitaires et les remises dans le devis.',style:Theme.of(context).textTheme.bodySmall?.copyWith(color:colors.onSurfaceVariant)),
                ],
              ],
              const SizedBox(height: 16),
              Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: colors.surfaceContainerLow, borderRadius: BorderRadius.circular(14)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.info_outline, color: colors.primary), const SizedBox(width: 10), Expanded(child: Text(widget.definition.assumption, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)))])),
            ])),
          ),
        ),
      ),
    );
  }
}

class _CalculationResultCard extends StatelessWidget {
  const _CalculationResultCard({required this.result});
  final CalculationResult result;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(width: double.infinity, padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('RÉSULTATS ESTIMATIFS', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: const Color(0xFFFFD583), letterSpacing: 1.2, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      for (final metric in result.metrics) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Expanded(child: Text(metric.label, style: const TextStyle(color: Colors.white))), Text('${_formatMetric(metric.value)} ${metric.unit}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17))])),
      const Divider(color: Colors.white24, height: 22),
      Text(result.formula, style: TextStyle(color: Colors.white.withValues(alpha: .76), fontSize: 12)),
    ]));
  }
}

String _formatMetric(double value) {
  if (value.abs() >= 1000) return value.toStringAsFixed(0);
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  return value.toStringAsFixed(2);
}

enum _UnitFamily { length, area, volume, mass }

extension on _UnitFamily {
  String get label => switch (this) {
        _UnitFamily.length => 'Longueur',
        _UnitFamily.area => 'Surface',
        _UnitFamily.volume => 'Volume',
        _UnitFamily.mass => 'Masse',
      };
  Map<String, double> get units => switch (this) {
        _UnitFamily.length => {'mm': .001, 'cm': .01, 'm': 1, 'km': 1000},
        _UnitFamily.area => {'cm²': .0001, 'm²': 1, 'are': 100, 'ha': 10000},
        _UnitFamily.volume => {'cm³': .000001, 'L': .001, 'm³': 1},
        _UnitFamily.mass => {'g': .001, 'kg': 1, 't': 1000},
      };
}

class UnitConversionPage extends StatefulWidget {
  const UnitConversionPage({super.key});
  @override
  State<UnitConversionPage> createState() => _UnitConversionPageState();
}

class _UnitConversionPageState extends State<UnitConversionPage> {
  final _value = TextEditingController(text: '1');
  _UnitFamily _family = _UnitFamily.length;
  String? _from;
  String? _to;
  double? _result;

  @override
  void dispose() { _value.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final units = _family.units;
    final from = units.containsKey(_from) ? _from! : units.keys.first;
    final to = units.containsKey(_to) ? _to! : units.keys.elementAt(units.length > 1 ? 1 : 0);
    return Scaffold(
      appBar: AppBar(title: const Text('Conversion d’unités')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Convertisseur', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<_UnitFamily>(
                      initialValue: _family,
                      decoration: const InputDecoration(labelText: 'Grandeur'),
                      items: _UnitFamily.values.map((family) => DropdownMenuItem(value: family, child: Text(family.label))).toList(),
                      onChanged: (family) => setState(() { _family = family ?? _UnitFamily.length; _from = null; _to = null; _result = null; }),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _value,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() => _result = null),
                      decoration: InputDecoration(labelText: 'Valeur à convertir', suffixText: from),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: from,
                      decoration: const InputDecoration(labelText: 'Unité de départ'),
                      items: units.keys.map((unit) => DropdownMenuItem(value: unit, child: Text(unit))).toList(),
                      onChanged: (unit) => setState(() { _from = unit; _result = null; }),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: to,
                      decoration: const InputDecoration(labelText: 'Unité d’arrivée'),
                      items: units.keys.map((unit) => DropdownMenuItem(value: unit, child: Text(unit))).toList(),
                      onChanged: (unit) => setState(() { _to = unit; _result = null; }),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          final value = double.tryParse(_value.text.trim().replaceAll(',', '.'));
                          if (value == null || !value.isFinite || value < 0) {
                            RenovaFeedback.show(context, message: 'Saisissez une valeur positive valide.', kind: FeedbackKind.error);
                            return;
                          }
                          setState(() => _result = value * units[from]! / units[to]!);
                        },
                        icon: const Icon(Icons.swap_horiz_rounded),
                        label: const Text('Convertir'),
                      ),
                    ),
                    if (_result != null) ...[
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(16)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('RÉSULTAT', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: const Color(0xFFFFD583), letterSpacing: 1.2)),
                          const SizedBox(height: 6),
                          Text('${_formatMetric(_result!)} $to', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
