import 'package:flutter_test/flutter_test.dart';
import 'package:renova/features/takeoff/takeoff_engine.dart';

void main() {
  group('TakeoffEngine — calculs locaux', () {
    test('calcule le volume de dalle, ciment, sable, gravier et pertes', () {
      final r = TakeoffEngine.calculate(
        category: 'slab', length: 10, width: 8, height: 0.15,
        count: 1, wastePercent: 5,
      );
      expect(r.quantity, closeTo(12, 1e-8));
      expect(r.unit, 'm³');
      expect(r.materials.first.quantity, closeTo(84, 1e-8));
      expect(r.materials.first.quantityWithWaste, closeTo(88.2, 1e-8));
      expect(r.materials[1].quantity, closeTo(5.4, 1e-8));
      expect(r.materials[2].quantity, closeTo(9.6, 1e-8));
    });

    test('prend en compte les ouvertures en maçonnerie', () {
      final r = TakeoffEngine.calculate(
        category: 'masonry', length: 10, width: 0.15, height: 3,
        count: 2, wastePercent: 5, openingAreaM2: 6,
      );
      expect(r.quantity, 54);
      expect(r.materials.first.quantity, 675);
    });

    test('calcule excavation et remblai avec coefficient', () {
      final excavation = TakeoffEngine.calculate(
        category: 'excavation', length: 10, width: 2, height: 1.5,
        count: 1, wastePercent: 0,
      );
      expect(excavation.quantity, 30);
      final backfill = TakeoffEngine.calculate(
        category: 'backfill', length: 10, width: 2, height: 1.5,
        count: 1, wastePercent: 0, backfillCompactionFactor: 1.2,
      );
      expect(backfill.quantity, 30);
      expect(backfill.materials.single.quantity, 36);
    });

    test('calcule carrelage, peinture et enduit avec paramètres explicites', () {
      final tile = TakeoffEngine.calculate(
        category: 'tiling', length: 5, width: 4, height: 1,
        count: 1, wastePercent: 10, openingAreaM2: 2,
      );
      expect(tile.quantity, 18);
      expect(tile.materials.first.quantityWithWaste, 19.8);

      final paint = TakeoffEngine.calculate(
        category: 'painting', length: 10, width: 0.15, height: 3,
        count: 2, wastePercent: 0, openingAreaM2: 4,
        paintYieldM2PerL: 8, paintCoats: 2,
      );
      expect(paint.quantity, 56);
      expect(paint.materials.single.quantity, 14);

      final plaster = TakeoffEngine.calculate(
        category: 'plaster', length: 10, width: 0.15, height: 3,
        count: 1, wastePercent: 0, plasterThicknessM: 0.02,
      );
      expect(plaster.quantity, 30);
      expect(plaster.materials.first.quantity, closeTo(3.6, 1e-8));
    });

    test('calcule chape, toiture, coffrage et acier indicatif', () {
      final screed = TakeoffEngine.calculate(
        category: 'screed', length: 5, width: 4, height: 0.06,
        count: 1, wastePercent: 0, cementKgPerM3: 300,
      );
      expect(screed.quantity, 1.2);
      expect(screed.materials.first.quantity, closeTo(7.2, 1e-8));

      final roof = TakeoffEngine.calculate(
        category: 'roofing', length: 10, width: 8, height: 1,
        count: 1, wastePercent: 10, roofSlopeFactor: 1.2,
      );
      expect(roof.quantity, 96);
      expect(roof.materials.single.quantityWithWaste, closeTo(105.6, 1e-8));

      final formwork = TakeoffEngine.calculate(
        category: 'formwork', length: 4, width: 3, height: 0.2,
        count: 1, wastePercent: 0,
      );
      expect(formwork.quantity, closeTo(14.8, 1e-8));

      final steel = TakeoffEngine.calculate(
        category: 'steel', length: 4, width: 3, height: 0.2,
        count: 1, wastePercent: 0, steelKgPerM3: 120,
      );
      expect(steel.quantity, closeTo(288, 1e-8));
      expect(steel.assumptions, contains('jamais'));
    });

    test('consolide les matériaux identiques avec leurs pertes', () {
      const rows = [
        TakeoffMaterial(name: 'Sable', quantity: 0.4, unit: 'm³', wastePercent: 5, basis: 'test'),
        TakeoffMaterial(name: 'Sable', quantity: 0.6, unit: 'm³', wastePercent: 10, basis: 'test'),
      ];
      expect(TakeoffEngine.consolidate(rows)['Sable|||m³'], closeTo(1.08, 1e-8));
    });

    test('rejette les dimensions négatives, pertes excessives et ouvertures impossibles', () {
      expect(() => TakeoffEngine.calculate(
        category: 'concrete', length: -1, width: 2, height: 0.2,
        count: 1, wastePercent: 5,
      ), throwsArgumentError);
      expect(() => TakeoffEngine.calculate(
        category: 'concrete', length: 1, width: 2, height: 0.2,
        count: 1, wastePercent: 120,
      ), throwsArgumentError);
      expect(() => TakeoffEngine.calculate(
        category: 'masonry', length: 2, width: 0.15, height: 2,
        count: 1, wastePercent: 5, openingAreaM2: 5,
      ), throwsArgumentError);
    });

    test('rejette une catégorie inconnue', () {
      expect(() => TakeoffEngine.calculate(
        category: 'unknown', length: 1, width: 1, height: 1,
        count: 1, wastePercent: 0,
      ), throwsArgumentError);
    });
  });
}
