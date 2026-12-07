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

    test('calcule pavage, escalier, clôture et baies', () {
      final paving = TakeoffEngine.calculate(
        category: 'paving', length: 10, width: 4, height: 0.2,
        count: 1, wastePercent: 5,
      );
      expect(paving.quantity, 40);
      expect(paving.materials[1].quantity, closeTo(1.2, 1e-8));
      expect(paving.materials[2].quantity, closeTo(8, 1e-8));

      final stairs = TakeoffEngine.calculate(
        category: 'staircase', length: 3, width: 1.2, height: 2.4,
        count: 1, wastePercent: 5,
      );
      expect(stairs.quantity, closeTo(4.32, 1e-8));

      final fence = TakeoffEngine.calculate(
        category: 'fence', length: 20, width: 0.2, height: 2,
        count: 1, wastePercent: 5, openingAreaM2: 4,
      );
      expect(fence.quantity, 36);
      expect(fence.materials.first.quantity, 450);

      final openings = TakeoffEngine.calculate(
        category: 'doors_windows', length: 1.2, width: 1.5, height: 1,
        count: 4, wastePercent: 0,
      );
      expect(openings.quantity, closeTo(7.2, 1e-8));
    });

    test('calcule le poids théorique des barres avec diamètre connu', () {
      final r = TakeoffEngine.calculate(
        category: 'reinforcement', length: 12, width: 1, height: 1,
        count: 20, wastePercent: 5, barDiameterMm: 12,
      );
      expect(r.quantity, closeTo(20 * 12 * 144 / 162, 1e-8));
      expect(r.materials.single.quantityWithWaste, closeTo(r.quantity * 1.05, 1e-8));
      expect(r.assumptions, contains('plan de ferraillage'));
    });

    test('calcule les longueurs de réseaux et volumes techniques', () {
      final electrical = TakeoffEngine.calculate(
        category: 'electrical', length: 25, width: 1, height: 1,
        count: 3, wastePercent: 10,
      );
      expect(electrical.quantity, 75);
      expect(electrical.materials.first.quantityWithWaste, 82.5);

      final plumbing = TakeoffEngine.calculate(
        category: 'plumbing', length: 12, width: 1, height: 1,
        count: 2, wastePercent: 5,
      );
      expect(plumbing.quantity, 24);

      final drainage = TakeoffEngine.calculate(
        category: 'drainage', length: 15, width: 0.4, height: 0.6,
        count: 1, wastePercent: 0,
      );
      expect(drainage.quantity, closeTo(3.6, 1e-8));
      expect(drainage.materials.first.quantity, 15);

      final gutters = TakeoffEngine.calculate(
        category: 'gutters', length: 18, width: 1, height: 1,
        count: 2, wastePercent: 5,
      );
      expect(gutters.quantity, 36);

      final tank = TakeoffEngine.calculate(
        category: 'septic_tank', length: 3, width: 2, height: 2,
        count: 1, wastePercent: 0,
      );
      expect(tank.quantity, 12);
      final pool = TakeoffEngine.calculate(
        category: 'pool', length: 8, width: 4, height: 1.5,
        count: 1, wastePercent: 0,
      );
      expect(pool.quantity, 48);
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
