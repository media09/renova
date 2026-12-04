import 'package:flutter_test/flutter_test.dart';
import 'package:renova/features/architect/schematic_plan_generator.dart';

void main() {
  group('SchematicPlanGenerator', () {
    const generator = SchematicPlanGenerator();

    test('generates requested rooms inside the site without overlaps', () {
      final plan = generator.generate(
        siteWidth: 20,
        siteLength: 30,
        roomNames: const ['Séjour', 'Cuisine', 'Chambre 1', 'Chambre 2'],
        columns: 2,
      );
      expect(plan.rooms, hasLength(4));
      expect(plan.validate(), isEmpty);
      expect(plan.totalRoomArea, closeTo(20 * 30 * 0.72, 1e-8));
    });

    test('rejects invalid site dimensions', () {
      expect(
        () => generator.generate(siteWidth: 0, siteLength: 10, roomNames: const ['Séjour']),
        throwsArgumentError,
      );
    });

    test('rejects an empty room program', () {
      expect(
        () => generator.generate(siteWidth: 10, siteLength: 10, roomNames: const []),
        throwsArgumentError,
      );
    });

    test('validation detects overlapping rooms', () {
      final plan = SchematicFloorPlan(
        siteWidth: 10,
        siteLength: 10,
        rooms: const [
          PlanRoom(id: 'a', name: 'A', x: 0, y: 0, width: 4, height: 4),
          PlanRoom(id: 'b', name: 'B', x: 2, y: 2, width: 4, height: 4),
        ],
      );
      expect(plan.validate(), isNotEmpty);
    });
  });
}
