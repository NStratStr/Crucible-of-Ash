import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/delves/delve_models.dart';
import 'package:ashen_crucible/features/delves/delve_service.dart';
import 'package:ashen_crucible/shared/data/starter_brigades.dart';

void main() {
  group('DelveService & DelveModels progression tests', () {
    test('EliteAffix and DelveBoon pools include new delve modifiers', () {
      expect(EliteAffix.allAffixes.any((a) => a.id == 'ashen_frenzy'), isTrue);
      expect(EliteAffix.allAffixes.any((a) => a.id == 'plague_bearer'), isTrue);
      expect(DelveBoon.pool.any((b) => b.id == 'sanguine_chalice'), isTrue);
      expect(DelveBoon.pool.any((b) => b.id == 'ember_catalyst'), isTrue);
    });

    test('DelveService tracks bestFloorCleared and totalExtractions across runs', () {
      final service = DelveService();
      final squad = StarterBrigades.createSculptorStarterSquad();

      expect(service.bestFloorCleared, equals(0));
      expect(service.totalExtractions, equals(0));

      service.startNewRun(squad);
      service.descendNextFloor();
      expect(service.currentFloor, equals(2));
      expect(service.bestFloorCleared, equals(1));

      service.extractRun();
      expect(service.bestFloorCleared, equals(2));
      expect(service.totalExtractions, equals(1));
    });
  });
}
