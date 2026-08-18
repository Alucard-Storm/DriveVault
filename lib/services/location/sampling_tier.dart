import '../../core/constants/tracking_constants.dart';

enum SamplingTier { stationary, moving, highway }

enum LocationAccuracyLevel { medium, high }

/// Plugin-agnostic description of how often/precisely to sample GPS while
/// in a given [SamplingTier]. [GeolocatorGpsService] maps this onto the
/// concrete Android/iOS location settings.
class SamplingProfile {
  const SamplingProfile({
    required this.tier,
    required this.distanceFilterM,
    required this.interval,
    required this.accuracy,
  });

  final SamplingTier tier;
  final int distanceFilterM;
  final Duration interval;
  final LocationAccuracyLevel accuracy;
}

/// Classifies a speed (m/s) into the tier it belongs to.
SamplingTier tierForSpeed(double speedMps) {
  if (speedMps < kMovingSpeedThresholdMps) return SamplingTier.stationary;
  if (speedMps < kHighwaySpeedThresholdMps) return SamplingTier.moving;
  return SamplingTier.highway;
}

/// The sampling profile to use for a given tier.
SamplingProfile profileForTier(SamplingTier tier) {
  switch (tier) {
    case SamplingTier.stationary:
      return const SamplingProfile(
        tier: SamplingTier.stationary,
        distanceFilterM: 15,
        interval: Duration(seconds: 15),
        accuracy: LocationAccuracyLevel.medium,
      );
    case SamplingTier.moving:
      return const SamplingProfile(
        tier: SamplingTier.moving,
        distanceFilterM: 8,
        interval: Duration(seconds: 3),
        accuracy: LocationAccuracyLevel.high,
      );
    case SamplingTier.highway:
      return const SamplingProfile(
        tier: SamplingTier.highway,
        distanceFilterM: 15,
        interval: Duration(seconds: 2),
        accuracy: LocationAccuracyLevel.high,
      );
  }
}
