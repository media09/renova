import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:renova/features/authentication/authentication_page.dart';
import 'package:renova/features/authentication/authentication_repository.dart';
import 'package:renova/features/calculators/concrete_volume.dart';
import 'package:renova/features/calculators/calculator_engine.dart';
import 'package:renova/features/calculators/calculator_toolkit_page.dart';
import 'package:renova/features/projects/data/workspace_repository.dart';
import 'package:renova/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
    'explique la configuration Supabase manquante sans simuler une connexion',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: AuthenticationPage()));
      expect(find.text('Connexion à configurer'), findsOneWidget);
      expect(find.text('Se connecter'), findsNothing);
      await tester.tap(find.text('Calculer un volume de béton'));
      await tester.pumpAndSettle();
      expect(find.text('Volume de béton'), findsOneWidget);
    },
  );

  test('traduit les erreurs de connexion en français', () {
    expect(
      authenticationErrorInFrench(
        const AuthException('Invalid login credentials'),
      ),
      'Adresse e-mail ou mot de passe incorrect.',
    );
    expect(
      authenticationErrorInFrench(Exception('private details')),
      'Une erreur est survenue. Réessayez dans quelques instants.',
    );
  });

  testWidgets('convertit des unités métriques depuis la boîte à outils', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CalculatorToolkitPage())),
    );
    final conversion = find.text('Conversion d’unités').first;
    await tester.ensureVisible(conversion);
    await tester.tap(conversion);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Convertir'));
    await tester.pumpAndSettle();
    expect(find.text('0,1 cm'), findsNothing);
    expect(find.text('0.10 cm'), findsOneWidget);
  });

  testWidgets('affiche le tableau de bord RENOVA en français', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RenovaHomePage()));
    expect(
      find.text('Construire mieux.\nGérer intelligemment.'),
      findsOneWidget,
    );
    expect(find.text('Calculatrices BTP'), findsWidgets);
    expect(find.text('Gestion'), findsOneWidget);
    expect(find.text('Flutter Demo'), findsNothing);
  });

  testWidgets('permet de calculer le volume depuis le tableau de bord', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RenovaHomePage()));
    await tester.tap(find.text('Ouvrir les calculatrices'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volume de béton').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('length')), '3');
    await tester.enterText(find.byKey(const ValueKey('width')), '2');
    await tester.enterText(find.byKey(const ValueKey('thickness')), '0,15');
    await tester.tap(find.text('Calculer le volume'));
    await tester.pumpAndSettle();
    expect(find.text('0.900 m³'), findsOneWidget);
  });

  group('ConcreteVolume', () {
    test('calcule un volume en mètres', () {
      final result = ConcreteVolume.calculate(
        length: 3,
        width: 2,
        thickness: 0.15,
        unit: LengthUnit.meters,
      );
      expect(result.cubicMeters, closeTo(0.9, 1e-12));
      expect(result.cubicMetersInLiters, closeTo(900, 1e-9));
    });

    test('convertit les centimètres et millimètres en mètres cubes', () {
      expect(
        ConcreteVolume.calculate(
          length: 300,
          width: 200,
          thickness: 15,
          unit: LengthUnit.centimeters,
        ).cubicMeters,
        closeTo(0.9, 1e-9),
      );
      expect(
        ConcreteVolume.calculate(
          length: 3000,
          width: 2000,
          thickness: 150,
          unit: LengthUnit.millimeters,
        ).cubicMeters,
        closeTo(0.9, 1e-9),
      );
    });

    test('rejette les dimensions nulles, négatives ou non finies', () {
      expect(
        () => ConcreteVolume.calculate(
          length: 0,
          width: 2,
          thickness: 1,
          unit: LengthUnit.meters,
        ),
        throwsArgumentError,
      );
      expect(
        () => ConcreteVolume.calculate(
          length: -1,
          width: 2,
          thickness: 1,
          unit: LengthUnit.meters,
        ),
        throwsArgumentError,
      );
      expect(
        () => ConcreteVolume.calculate(
          length: double.infinity,
          width: 2,
          thickness: 1,
          unit: LengthUnit.meters,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CalculatorEngine', () {
    test('chaque calculatrice BTP possède une formule exécutable', () {
      for (final definition in CalculatorCatalog.definitions) {
        final inputs = {
          for (final input in definition.inputs) input.key: input.initialValue,
        };
        expect(
          definition.calculate(inputs).metrics,
          isNotEmpty,
          reason: definition.title,
        );
      }
    });

    test('estime un mélange béton et une marge matière ajustable', () {
      final definition = CalculatorCatalog.definitions.firstWhere(
        (item) => item.kind == CalculatorKind.concreteMaterials,
      );
      final inputs = {
        for (final input in definition.inputs) input.key: input.initialValue,
      };
      inputs['volume'] = 1;
      final result = definition.calculate(inputs);
      expect(
        result.metrics.firstWhere((item) => item.label == 'Ciment').value,
        8,
      );
      expect(
        result.metrics.firstWhere((item) => item.label == 'Sable').value,
        closeTo(0.5133, 0.001),
      );
      final wastage = CalculatorCatalog.definitions
          .firstWhere((item) => item.kind == CalculatorKind.wastage)
          .calculate({'quantity': 100, 'wastePercent': 5});
      expect(wastage.metrics.last.value, 105);
    });

    test('refuse un pourcentage hors plage et une quantité négative', () {
      expect(
        () => CalculatorEngine.calculate(CalculatorKind.wastage, {
          'quantity': 10,
          'wastePercent': 150,
        }),
        throwsArgumentError,
      );
      expect(
        () => CalculatorEngine.calculate(CalculatorKind.tiling, {
          'area': -2,
          'tileLength': .6,
          'tileWidth': .6,
          'wastePercent': 5,
        }),
        throwsArgumentError,
      );
    });
  });

  test('lit les tâches de chantier avec leur priorité et leur attribution', () {
    final task = SiteTaskSummary.fromJson({
      'id': 'task-1',
      'title': 'Couler la dalle',
      'status': 'in_progress',
      'priority': 'urgent',
      'description': 'Vérifier le coffrage avant le coulage.',
      'starts_on': '2026-12-04',
      'due_on': '2026-12-06',
      'assigned_to': 'user-1',
    });
    expect(task.id, 'task-1');
    expect(task.status, 'in_progress');
    expect(task.priority, 'urgent');
    expect(task.assignedTo, 'user-1');
    expect(task.startsOn, '2026-12-04');
    expect(task.dueOn, '2026-12-06');
  });
}
