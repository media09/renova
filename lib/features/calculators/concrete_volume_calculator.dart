import 'package:flutter/material.dart';

import 'concrete_volume.dart';

class ConcreteVolumeCalculatorPage extends StatefulWidget {
  const ConcreteVolumeCalculatorPage({super.key,this.onAddToQuotation});
  final Future<void> Function(List<Map<String,dynamic>> lines)? onAddToQuotation;

  @override
  State<ConcreteVolumeCalculatorPage> createState() =>
      _ConcreteVolumeCalculatorPageState();
}

class _ConcreteVolumeCalculatorPageState
    extends State<ConcreteVolumeCalculatorPage> {
  final _formKey = GlobalKey<FormState>();
  final _lengthController = TextEditingController();
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  LengthUnit _unit = LengthUnit.meters;
  ConcreteVolume? _result;

  @override
  void dispose() {
    _lengthController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  void _calculate() {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _result = ConcreteVolume.calculate(
        length: _parse(_lengthController.text),
        width: _parse(_widthController.text),
        thickness: _parse(_heightController.text),
        unit: _unit,
      );
    });
  }

  double _parse(String value) =>
      double.parse(value.trim().replaceAll(',', '.'));

  void _clearResult(String _) {
    if (_result != null) setState(() => _result = null);
  }

  Future<void> _transferToQuotation(ConcreteVolume result) async {
    final callback=widget.onAddToQuotation;
    if(callback==null||result.cubicMeters<=0)return;
    await callback([{
      'description':'Volume de béton — ouvrage rectangulaire',
      'unit':'m³',
      'quantity':result.cubicMeters,
      'unit_price':0,
      'discount_percent':0,
    }]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CALCULATRICES BTP',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Volume de béton',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Calculez le volume géométrique d’un ouvrage rectangulaire.',
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dimensions de l’ouvrage',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 18),
                        DropdownButtonFormField<LengthUnit>(
                          initialValue: _unit,
                          decoration: const InputDecoration(
                            labelText: 'Unité des mesures',
                          ),
                          items: LengthUnit.values
                              .map(
                                (unit) => DropdownMenuItem(
                                  value: unit,
                                  child: Text(unit.label),
                                ),
                              )
                              .toList(),
                          onChanged: (value) => setState(() {
                            _unit = value ?? LengthUnit.meters;
                            _result = null;
                          }),
                        ),
                        const SizedBox(height: 14),
                        LayoutBuilder(
                          builder: (context, box) {
                            final fields = [
                              _DimensionField(
                                key: const ValueKey('length'),
                                controller: _lengthController,
                                label: 'Longueur',
                                suffix: _unit.symbol,
                                onChanged: _clearResult,
                              ),
                              _DimensionField(
                                key: const ValueKey('width'),
                                controller: _widthController,
                                label: 'Largeur',
                                suffix: _unit.symbol,
                                onChanged: _clearResult,
                              ),
                              _DimensionField(
                                key: const ValueKey('thickness'),
                                controller: _heightController,
                                label: 'Épaisseur / hauteur',
                                suffix: _unit.symbol,
                                onChanged: _clearResult,
                              ),
                            ];
                            if (box.maxWidth < 580) {
                              return Column(
                                children: fields
                                    .map(
                                      (field) => Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: field,
                                      ),
                                    )
                                    .toList(),
                              );
                            }
                            return Row(
                              children: [
                                for (var i = 0; i < fields.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 12),
                                  Expanded(child: fields[i]),
                                ],
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _calculate,
                            icon: const Icon(Icons.functions_rounded),
                            label: const Text('Calculer le volume'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_result case final result?) ...[
                const SizedBox(height: 18),
                _ResultCard(result: result, inputUnit: _unit),
                if(widget.onAddToQuotation!=null)...[
                  const SizedBox(height:12),
                  SizedBox(width:double.infinity,child:OutlinedButton.icon(
                    onPressed:()=>_transferToQuotation(result),
                    icon:const Icon(Icons.add_shopping_cart_rounded),
                    label:const Text('Ajouter le volume au devis'),
                  )),
                ],
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lightbulb_outline, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ce résultat est un volume géométrique. Il n’inclut ni pertes, ni foisonnement, ni dosage des constituants du béton.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DimensionField extends StatelessWidget {
  const _DimensionField({
    super.key,
    required this.controller,
    required this.label,
    required this.suffix,
    required this.onChanged,
  });
  final TextEditingController controller;
  final String label;
  final String suffix;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    validator: (value) {
      if (value == null || value.trim().isEmpty) {
        return 'Saisissez une mesure.';
      }
      final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
      if (parsed == null || !parsed.isFinite) return 'Nombre invalide.';
      if (parsed <= 0) return 'Valeur > 0 requise.';
      return null;
    },
    onChanged: onChanged,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label, suffixText: suffix),
  );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.inputUnit});
  final ConcreteVolume result;
  final LengthUnit inputUnit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'VOLUME CALCULÉ',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: const Color(0xFFFFD583),
              letterSpacing: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${result.cubicMeters.toStringAsFixed(3)} m³',
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Soit ${result.cubicMetersInLiters.toStringAsFixed(0)} litres',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.white.withValues(alpha: 0.82),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Longueur × largeur × épaisseur/hauteur (converties depuis ${inputUnit.label})',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
  }
}
