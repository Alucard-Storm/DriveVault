import 'package:drivevault/services/location/sampling_tier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tierForSpeed', () {
    test('stationary boundary', () {
      expect(tierForSpeed(1.4), SamplingTier.stationary);
      expect(tierForSpeed(1.5), SamplingTier.moving);
      expect(tierForSpeed(1.6), SamplingTier.moving);
    });

    test('highway boundary', () {
      expect(tierForSpeed(21.9), SamplingTier.moving);
      expect(tierForSpeed(22.0), SamplingTier.highway);
      expect(tierForSpeed(22.1), SamplingTier.highway);
    });

    test('zero speed is stationary', () {
      expect(tierForSpeed(0), SamplingTier.stationary);
    });
  });

  group('profileForTier', () {
    test('each tier maps to a distinct profile with matching tier field', () {
      for (final tier in SamplingTier.values) {
        final profile = profileForTier(tier);
        expect(profile.tier, tier);
        expect(profile.distanceFilterM, greaterThan(0));
        expect(profile.interval, greaterThan(Duration.zero));
      }
    });
  });
}
