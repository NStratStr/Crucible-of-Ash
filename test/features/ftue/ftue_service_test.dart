import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/ftue/ftue_service.dart';
import 'package:ashen_crucible/features/ftue/ftue_stage.dart';

void main() {
  group('FtueService & Onboarding Stage Tests', () {
    test('Default initial stage is awakening', () {
      final service = FtueService();
      expect(service.currentStage, equals(FtueStage.awakening));
      expect(service.isCompleted, isFalse);
      expect(service.isGuideBannerVisible, isTrue);
    });

    test('Advances through all 5 GDD Section 8 screens sequentially', () {
      final service = FtueService();

      expect(service.currentStage, equals(FtueStage.awakening));
      expect(service.currentStage.stepNumber, equals(1));

      // Screen 1: Awakening -> Screen 2: Encounter 1 (Stage 1-1)
      service.advanceStage();
      expect(service.currentStage, equals(FtueStage.encounter1));
      expect(service.currentStage.stepNumber, equals(2));
      expect(service.currentStage.title, contains('STAGE 1-1: ASHEN OUTPOST'));

      // Screen 2: Encounter 1 -> Screen 3: Encounter 2 (Stage 1-2)
      service.advanceStage();
      expect(service.currentStage, equals(FtueStage.encounter2));
      expect(service.currentStage.stepNumber, equals(3));
      expect(service.currentStage.title, contains('STAGE 1-2: SUNKEN TRENCH'));

      // Screen 3: Encounter 2 -> Screen 4: Stage 1-3
      service.advanceStage();
      expect(service.currentStage, equals(FtueStage.crucibleFusion));
      expect(service.currentStage.stepNumber, equals(4));
      expect(service.currentStage.title, contains('STAGE 1-3: SIPHON THRESHOLD'));

      // Screen 4 -> Screen 5: Stage 1-5 Elite
      service.advanceStage();
      expect(service.currentStage, equals(FtueStage.encounter3));
      expect(service.currentStage.stepNumber, equals(5));
      expect(service.currentStage.title, contains('STAGE 1-5: ABYSSAL JUGGERNAUT'));

      // Screen 5: Gatekeeper -> Completed
      service.advanceStage();
      expect(service.currentStage, equals(FtueStage.completed));
      expect(service.isCompleted, isTrue);
    });

    test('Banner toggle and reset prologue work properly', () {
      final service = FtueService();
      expect(service.isGuideBannerVisible, isTrue);

      service.toggleGuideBanner();
      expect(service.isGuideBannerVisible, isFalse);

      service.setStage(FtueStage.encounter3);
      expect(service.currentStage, equals(FtueStage.encounter3));

      service.resetPrologue();
      expect(service.currentStage, equals(FtueStage.awakening));
      expect(service.isGuideBannerVisible, isTrue);
    });
  });
}
