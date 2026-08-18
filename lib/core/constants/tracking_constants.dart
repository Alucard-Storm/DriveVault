/// Speed at/above which the vehicle is considered "moving" rather than
/// stationary/stopped. Shared between sampling-tier selection and
/// moving/stopped duration classification so both agree on one boundary.
const double kMovingSpeedThresholdMps = 1.5; // ~5.4 km/h

/// Speed at/above which the vehicle is considered at highway speed.
const double kHighwaySpeedThresholdMps = 22.0; // ~79 km/h

/// GPS fixes less accurate than this (meters) are excluded from distance
/// accumulation to avoid inflating distance with jitter.
const double kMaxAcceptableAccuracyM = 25.0;

/// A jump between consecutive fixes implying a speed above this is treated
/// as a GPS glitch/outlier, not a real movement.
const double kMaxPlausibleJumpSpeedMps = 70.0;

/// A reported instantaneous speed above this is treated as an outlier and
/// excluded from the max-speed calculation.
const double kMaxPlausibleSpeedMps = 83.0; // ~300 km/h

/// Moves shorter than this (meters) between consecutive fixes are ignored,
/// since they're typically parked-GPS jitter rather than real movement.
const double kMinMeaningfulMoveM = 2.0;

/// Number of consecutive samples in a new tier required before the
/// recording stream actually switches tiers, to avoid thrashing when speed
/// hovers near a boundary.
const int kTierChangeDebounceSamples = 3;
