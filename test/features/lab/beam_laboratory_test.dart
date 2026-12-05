import 'package:flutter_test/flutter_test.dart';
import 'package:renova/features/lab/beam_laboratory.dart';

void main() {
  const lab = BeamLaboratory();

  test('calculates the reactions and maximum moment for a UDL beam', () {
    final result = lab.analyse(spanM: 4, uniformLoadKnPerM: 10, elasticModulusGpa: 200, widthMm: 200, heightMm: 400);
    expect(result.leftReactionKn, closeTo(20, 1e-10));
    expect(result.rightReactionKn, closeTo(20, 1e-10));
    expect(result.maxShearKn, closeTo(20, 1e-10));
    expect(result.maxMomentKnm, closeTo(20, 1e-10));
    expect(result.secondMomentOfAreaM4, closeTo(0.0010666666667, 1e-12));
    expect(result.maxDeflectionMm, closeTo(0.15625, 1e-5));
  });

  test('rejects negative load and invalid geometry', () {
    expect(() => lab.analyse(spanM: 4, uniformLoadKnPerM: -1, elasticModulusGpa: 200, widthMm: 200, heightMm: 400), throwsArgumentError);
    expect(() => lab.analyse(spanM: 0, uniformLoadKnPerM: 1, elasticModulusGpa: 200, widthMm: 200, heightMm: 400), throwsArgumentError);
  });
}
