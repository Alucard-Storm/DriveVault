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

/// How long sustained movement must last before `TripDetectionEngine`
/// treats it as a real trip start, not a false start (e.g. picking the
/// phone up while parked).
const Duration kTripStartMinDuration = Duration(seconds: 45);

/// How long a stop must last before `TripDetectionEngine` ends a trip —
/// long enough that an ordinary traffic light or stop sign doesn't
/// fragment one drive into several trips.
const Duration kTripEndMinDuration = Duration(minutes: 4);

/// Straight-line displacement required from where sustained movement began
/// before `TripDetectionEngine` confirms a trip start. Guards against
/// parked-GPS drift sustaining a nonzero implied speed with no real
/// movement.
const double kTripStartMinDisplacementM = 100.0;

/// Looser than `kMaxAcceptableAccuracyM` (25m) — automatic detection uses
/// medium-accuracy background fixes to save battery, and medium-accuracy
/// fixes commonly exceed 25m. Detection only needs to resolve a 100m-scale
/// displacement over 45+ seconds, which tolerates more noise than
/// `TripRecordingEngine`'s meter-level distance accumulation needs.
const double kAutoDetectMaxAcceptableAccuracyM = 50.0;

/// After a recording trip returns to idle — whether the stop was detected
/// automatically or the user pressed Stop manually while still moving —
/// how long the idle watcher waits before re-arming. Long enough that a
/// manual stop mid-drive doesn't get reopened as a new "trip" ~45s later.
const Duration kAutoDetectRearmCooldown = Duration(minutes: 2);
