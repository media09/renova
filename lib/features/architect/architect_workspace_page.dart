import 'package:flutter/material.dart';

import 'schematic_plan_generator.dart';

class ArchitectWorkspacePage extends StatefulWidget {
  const ArchitectWorkspacePage({super.key});

  @override
  State<ArchitectWorkspacePage> createState() => _ArchitectWorkspacePageState();
}

class _ArchitectWorkspacePageState extends State<ArchitectWorkspacePage> {
  final _widthController = TextEditingController(text: '20');
  final _lengthController = TextEditingController(text: '30');
  final _roomController = TextEditingController(text: 'Séjour, Cuisine, Chambre 1, Chambre 2, Salle de bains, WC');
  final _generator = const SchematicPlanGenerator();
  SchematicFloorPlan? _plan;
  String? _message;
  int _columns = 2;

  @override
  void dispose() {
    _widthController.dispose();
    _lengthController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  void _generate() {
    final width = double.tryParse(_widthController.text.replaceAll(',', '.'));
    final length = double.tryParse(_lengthController.text.replaceAll(',', '.'));
    final rooms = _roomController.text
        .split(',')
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    if (width == null || length == null) {
      setState(() => _message = 'Saisissez des dimensions numériques valides.');
      return;
    }
    try {
      final plan = _generator.generate(
        siteWidth: width,
        siteLength: length,
        roomNames: rooms,
        columns: _columns.clamp(1, rooms.length),
      );
      final errors = plan.validate();
      setState(() {
        _plan = errors.isEmpty ? plan : null;
        _message = errors.isEmpty
            ? 'Étude schématique générée. Les dimensions des cellules sont indicatives.'
            : errors.join('\n');
      });
    } on ArgumentError catch (error) {
      setState(() => _message = error.message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('RENOVA ARCHITECT', style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: colors.primary, letterSpacing: 1.4, fontWeight: FontWeight.w800,
        )),
        const SizedBox(height: 8),
        Text('Étude préliminaire de plan', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Définissez le terrain et le programme des pièces pour obtenir une première organisation spatiale locale.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: 18),
        Card(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('1. Terrain', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _widthController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Largeur (m)', border: OutlineInputBorder()))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _lengthController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Longueur (m)', border: OutlineInputBorder()))),
            ]),
            const SizedBox(height: 18),
            Text('2. Programme des pièces', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            TextField(controller: _roomController, minLines: 3, maxLines: 5, decoration: const InputDecoration(
              labelText: 'Pièces séparées par des virgules',
              hintText: 'Séjour, Cuisine, Chambre 1…',
              border: OutlineInputBorder(),
            )),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: _columns,
              decoration: const InputDecoration(labelText: 'Organisation schématique', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 colonne')),
                DropdownMenuItem(value: 2, child: Text('2 colonnes')),
                DropdownMenuItem(value: 3, child: Text('3 colonnes')),
              ],
              onChanged: (value) => setState(() => _columns = value ?? 2),
            ),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _generate,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Générer une étude'),
            )),
          ]),
        )),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: colors.secondaryContainer, borderRadius: BorderRadius.circular(12)),
            child: Text(_message!),
          ),
        ],
        if (_plan != null) ...[
          const SizedBox(height: 18),
          Text('3. Proposition générée', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              AspectRatio(
                aspectRatio: _plan!.siteWidth / _plan!.siteLength,
                child: CustomPaint(painter: _PlanPainter(_plan!, colors)),
              ),
              const SizedBox(height: 12),
              ..._plan!.rooms.map((room) => ListTile(
                dense: true,
                leading: const Icon(Icons.meeting_room_outlined),
                title: Text(room.name),
                subtitle: Text('${room.width.toStringAsFixed(2)} m × ${room.height.toStringAsFixed(2)} m'),
                trailing: Text('${room.area.toStringAsFixed(1)} m²'),
              )),
              const Divider(),
              ListTile(
                title: const Text('Surface totale schématique'),
                trailing: Text('${_plan!.totalRoomArea.toStringAsFixed(1)} m²', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ]),
          )),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.errorContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Limite importante : cette première version produit une répartition rectangulaire pédagogique. Elle ne représente pas un plan architectural professionnel : pas de murs constructifs, portes, fenêtres, circulation validée, retraits réglementaires ni dimensionnement structurel. Faites vérifier tout projet par un architecte ou ingénieur habilité.',
          ),
        ),
      ],
    );
  }
}

class _PlanPainter extends CustomPainter {
  const _PlanPainter(this.plan, this.colors);
  final SchematicFloorPlan plan;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / plan.siteWidth).clamp(0.0, size.height / plan.siteLength);
    final offsetX = (size.width - plan.siteWidth * scale) / 2;
    final offsetY = (size.height - plan.siteLength * scale) / 2;
    final outer = Paint()..color = colors.primary..style = PaintingStyle.stroke..strokeWidth = 2.5;
    final wall = Paint()..color = colors.onSurface..style = PaintingStyle.stroke..strokeWidth = 1.5;
    final bounds = Rect.fromLTWH(offsetX, offsetY, plan.siteWidth * scale, plan.siteLength * scale);
    canvas.drawRect(bounds, outer);
    for (final room in plan.rooms) {
      final rect = Rect.fromLTWH(offsetX + room.x * scale, offsetY + room.y * scale, room.width * scale, room.height * scale);
      canvas.drawRect(rect, wall);
      final text = TextPainter(
        text: TextSpan(text: room.name, style: TextStyle(color: colors.onSurface, fontSize: 10, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 2,
      )..layout(maxWidth: (rect.width - 4).clamp(0.0, 1000.0));
      text.paint(canvas, Offset(rect.center.dx - text.width / 2, rect.center.dy - text.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _PlanPainter oldDelegate) =>
      oldDelegate.plan != plan || oldDelegate.colors != colors;
}
