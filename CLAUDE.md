# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project status

DriveVault is a Flutter app in its earliest state: `lib/main.dart` and `test/widget_test.dart` are still the unmodified `flutter create` counter-app template. There is no app architecture in the code yet — `README.md` describes the intended product and design in detail and should be treated as the spec/roadmap, not as documentation of existing code. When implementing features, follow the planned `lib/` layout from the README (`core/`, `features/<name>/`, `services/<gps,location,database,sync,maps>/`, `shared/`) rather than inventing a different structure.

Planned (not yet present) stack per the README: Riverpod for state management, Drift/SQLite with SQLCipher for local encrypted storage, MapLibre for maps, Supabase (Postgres + Auth + Storage) for optional cloud sync, with Row Level Security enforcing per-user data isolation. Treat these as the intended choices, not confirmed dependencies — check `pubspec.yaml` before assuming a package is available.

Core product principles to preserve when building features:
- Offline-first: trips must record and process fully without network access; cloud sync is optional and secondary.
- Privacy-first: three distinct storage modes must stay supported — **Local Only** (on-device, no account), **Private Cloud** (synced, only the user's authenticated devices can read it), and **Community Statistics** (anonymous, aggregated only — never raw GPS tracks or individual routes).
- Privacy Zones: user-defined locations (home, workplace, family, regular parking) whose route start/end segments can be automatically hidden or blurred before a route is shared or displayed publicly.
- Personal-record framing, not competitive/racing framing — this affects UI copy and feature framing (e.g. "personal records" not "leaderboards", "driving analysis" not "scoring").
- Data ownership: users must be able to export (GPX/JSON/CSV/GeoJSON) and fully delete their data at any time; avoid designs that lock data into DriveVault-only formats.
- Adaptive GPS sampling: tracking frequency should scale with vehicle state (low-frequency when stationary, normal when moving, higher at highway speed) to balance route quality against battery consumption.
- Google Maps Timeline import (planned) is a one-time historical migration path only — DriveVault's own GPS engine remains the authoritative source for live telemetry, Timeline data is never treated as more authoritative.

### Planned database schema (README, not yet implemented)

- `profiles`: id, username, display_name, avatar, privacy_settings, created_at
- `vehicles`: id, user_id, name, make, model, year, fuel_type, created_at
- `trips`: id, user_id, vehicle_id, started_at, ended_at, distance_m, duration_s, moving_duration_s, stopped_duration_s, average_speed, maximum_speed, start_lat/lng, end_lat/lng, start_city, end_city, created_at
- `trip_points`: id, trip_id, timestamp, latitude, longitude, speed, altitude, accuracy — kept separate from `trips` so high-frequency GPS samples don't bloat the trip summary table

Cloud security model: every table above is user-owned and must be gated by Supabase Row Level Security so a user can only ever read/write their own trips, GPS coordinates, vehicles, statistics, and privacy zones. Community/aggregate statistics features must be built from aggregated queries, never by exposing other users' raw rows.

### Roadmap sequencing

The README roadmap is phased and features should generally be built in that order: **Phase 1** Core MVP (local encrypted DB, GPS tracking engine, start/stop trip, distance/speed/duration, trip history, basic dashboard) → **Phase 2** Analytics (daily/monthly/yearly/lifetime stats, graphs, personal records) → **Phase 3** Privacy & Data (privacy zones, exports, Google Timeline import, local-only mode) → **Phase 4** Cloud (Supabase auth/sync/multi-device/backup) → **Phase 5** Advanced Vehicle (OBD-II, fuel, maintenance) → **Phase 6** Intelligent features (auto trip/vehicle detection, AI-assisted summaries). Prefer completing earlier-phase functionality before starting later-phase work unless the user directs otherwise.

### Design direction

Dark, premium automotive-dashboard aesthetic (not a racing-game look): clean typography, large driving metrics, strong map visualization, subtle animations, clear hierarchy, accessible contrast, privacy-focused controls. The active-driving screen in particular should prioritize safety/readability over information density.

## Commands

Standard Flutter tooling (no custom scripts/Makefile exist):

```bash
flutter pub get                      # install dependencies
flutter analyze                      # static analysis (uses analysis_options.yaml / flutter_lints)
flutter test                         # run all tests
flutter test test/widget_test.dart   # run a single test file
flutter test --plain-name "test name"  # run a single test by name
flutter run                          # run on a connected device/emulator
flutter build apk|ios|web|linux|macos|windows  # platform build
```

`analysis_options.yaml` excludes `build/`, `android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/` from analysis and includes `package:flutter_lints/flutter.yaml` with no project-specific rule overrides yet.

## Environment

SDK constraint: `sdk: ^3.14.0-139.0.dev` (pubspec.yaml) — a pre-release Dart SDK. Confirm the local Flutter/Dart SDK matches before debugging build issues that look environment-related.
