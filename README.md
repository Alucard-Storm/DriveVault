# DriveVault

> Track the drive. Keep the journey.

DriveVault is a privacy-first, offline-first driving journal designed to record, analyze, and preserve your driving history.

It tracks trips, routes, distance, speed, duration, stops, and driving statistics while keeping the user's data under their control.

DriveVault is not designed as a racing or speed competition application. Its purpose is to create a long-term digital archive of personal journeys.

---

## Concept

DriveVault turns everyday driving into a searchable personal history.

For example, a user driving a 2009 Skoda Fabia can maintain a complete record of their journeys:

```text
Vehicle
Skoda Fabia
2009

Total Distance
12,842 km

Trips
428

Driving Time
247 hours

Cities Visited
17
```

Each trip becomes a permanent entry in the user's driving history.

---

## Core Features

### Trip Tracking

DriveVault records:

* GPS route
* Start and destination
* Trip distance
* Total duration
* Moving duration
* Stopped duration
* Average speed
* Maximum recorded speed
* Elevation
* GPS accuracy
* Start and end timestamps

Trips can be recorded without an active internet connection.

---

## Trip History

Every completed journey is stored in the user's personal vault.

Example:

```text
Bhopal to Indore

11 August 2026

Distance        187.4 km
Duration        3h 12m
Moving Time     2h 51m
Stopped Time    21m
Average Speed   58 km/h
Maximum Speed  112 km/h

Vehicle
Skoda Fabia 2009
```

Each trip can contain:

* Route map
* Speed graph
* Elevation graph
* Trip statistics
* Stops
* Notes
* Photos
* Vehicle used

---

## Dashboard

The main dashboard provides a quick overview of the user's driving activity.

```text
DriveVault

Good evening, Akshay

Today
42.7 km
1h 04m
2 trips

This Month
1,284 km
23h 41m
31 trips

Vehicle
Skoda Fabia
2009

Recent Trips

Bhopal to Sehore
76.1 km

Bhopal to Indore
187.4 km

Bhopal to Vidisha
58.2 km
```

---

## Driving Statistics

DriveVault maintains long-term statistics across multiple time periods.

### Daily

* Distance travelled
* Number of trips
* Driving time
* Average speed
* Maximum recorded speed

### Monthly

* Total distance
* Total driving time
* Number of trips
* Average trip distance
* Most active day
* Longest trip

### Yearly

* Total distance
* Total driving time
* Total trips
* Cities visited
* Longest journey
* Monthly distance trends

### Lifetime

* Total kilometres
* Total driving hours
* Total trips
* Cities visited
* Longest trip
* Personal driving records

---

## Personal Records

DriveVault focuses on personal milestones rather than competitive rankings.

Examples:

```text
Personal Records

Highest Recorded Speed
121 km/h

Longest Trip
387 km

Most Distance in One Day
612 km

Most Distance in One Month
2,184 km

Most Active Month
August 2026

Cities Visited
17
```

These records belong exclusively to the user.

---

## Vehicles

Users can maintain multiple vehicles.

Example:

```text
My Vehicles

Skoda Fabia
2009

Primary Vehicle

Total Distance
12,842 km

Trips
428
```

Future vehicle information may include:

* Make
* Model
* Year
* Registration nickname
* Fuel type
* Engine
* Odometer
* Purchase date
* Vehicle photos
* Fuel economy

---

## Route Visualization

Every trip contains an interactive route map.

The route can display:

* Start point
* Destination
* Complete GPS track
* Stops
* Speed samples
* Elevation
* Distance markers

Future versions may support speed visualization along the route.

For example:

```text
Route

Bhopal
   |
   | 62 km/h
   |
   | 71 km/h
   |
   | 54 km/h
   |
Indore
```

The application should avoid exposing precise home and workplace locations when sharing routes.

---

## Privacy

Driving history is highly sensitive location data.

DriveVault is designed around the principle:

> Your driving history belongs to you.

The application should provide three storage modes.

### Local Only

All trip data remains on the device.

No cloud account is required.

### Private Cloud

Trips are synchronized to the user's private cloud account.

Only authenticated devices belonging to the user can access the data.

### Community Statistics

Only anonymous aggregated information is used.

Raw GPS tracks and exact personal routes are never publicly exposed.

---

## Privacy Zones

Users can define private locations such as:

* Home
* Workplace
* Family locations
* Regular parking locations

DriveVault can automatically hide or blur the beginning and ending portions of routes around these locations.

Example:

```text
Private Area
     |
     X------------------------X
       Visible Route
                         |
                    Private Area
```

This prevents shared routes from revealing exact addresses.

---

## Data Ownership

Users should be able to export and delete their data at any time.

Supported export formats may include:

* GPX
* JSON
* CSV
* GeoJSON

The long-term goal is to avoid locking users into DriveVault.

---

## Google Maps Timeline Import

DriveVault may provide an optional historical import feature for Google Maps Timeline data.

The purpose is to allow users to migrate their existing travel history into DriveVault instead of starting with an empty database.

Conceptually:

```text
Google Maps Timeline
        |
        | Historical Import
        v
    DriveVault
        |
        v
Personal Driving Archive
```

Google Timeline data should be treated as historical information.

DriveVault's own GPS tracking system remains the authoritative source for detailed driving telemetry.

---

## Offline First

Driving should not depend on an internet connection.

The application records GPS information locally and synchronizes data later when connectivity becomes available.

```text
GPS
 |
 v
Trip Tracking Engine
 |
 +-- Distance
 +-- Speed
 +-- Duration
 +-- Route
 +-- Stops
 +-- Elevation
 |
 v
Encrypted Local Database
 |
 | Internet Available
 v
Optional Cloud Synchronization
```

This is particularly important when travelling through areas with poor mobile connectivity.

---

## Battery Efficiency

Continuous GPS tracking can consume significant battery power.

DriveVault should therefore use adaptive location sampling.

Conceptually:

```text
Vehicle Stationary
        |
        v
Low-frequency updates

Vehicle Moving
        |
        v
Normal-frequency updates

High-speed / Highway
        |
        v
Higher-frequency updates
```

The tracking engine should balance:

* GPS accuracy
* Battery consumption
* Route quality
* Speed accuracy
* Background execution

---

## Driving Telemetry

Future versions may provide more detailed telemetry.

Potential metrics include:

* Acceleration
* Deceleration
* Harsh braking
* Harsh acceleration
* Cornering
* Elevation changes
* Idle time
* Speed distribution

These features should be presented as driving analysis rather than competitive scoring.

---

## OBD-II Integration

Future versions may support Bluetooth OBD-II adapters.

This would allow DriveVault to obtain information that GPS alone cannot reliably provide.

Potential data:

* Engine RPM
* Vehicle speed
* Coolant temperature
* Throttle position
* Fuel consumption
* Engine load
* Diagnostic trouble codes

The existing GPS-based system should continue working without OBD-II hardware.

---

## Architecture

```text
                       DriveVault
                           |
             +-------------+-------------+
             |                           |
       Live GPS Tracking          Historical Import
             |                   Google Timeline
             |                           |
             +-------------+-------------+
                           |
                    Trip Processing
                           |
             +-------------+-------------+
             |             |             |
          Distance       Speed        Route
             |             |             |
             +-------------+-------------+
                           |
                  Local Encrypted DB
                           |
                    Optional Sync
                           |
                     Supabase
                           |
                    PostgreSQL
```

---

## Technology Stack

| Layer            | Technology       |
| ---------------- | ---------------- |
| Application      | Flutter          |
| Language         | Dart             |
| State Management | Riverpod         |
| Local Database   | Drift / SQLite   |
| Local Encryption | SQLCipher        |
| Maps             | MapLibre         |
| Backend          | Supabase         |
| Cloud Database   | PostgreSQL       |
| Authentication   | Supabase Auth    |
| Cloud Storage    | Supabase Storage |

The final technology choices may change during development.

---

## Database Design

### profiles

```text
id
username
display_name
avatar
privacy_settings
created_at
```

### vehicles

```text
id
user_id
name
make
model
year
fuel_type
created_at
```

Example:

```text
make: Skoda
model: Fabia
year: 2009
```

### trips

```text
id
user_id
vehicle_id

started_at
ended_at

distance_m
duration_s
moving_duration_s
stopped_duration_s

average_speed
maximum_speed

start_lat
start_lng
end_lat
end_lng

start_city
end_city

created_at
```

### trip_points

```text
id
trip_id

timestamp
latitude
longitude
speed
altitude
accuracy
```

GPS points are stored separately from the main trip record to keep the database structure efficient.

---

## Security Model

All user-owned cloud data must be protected by authorization rules.

Conceptually:

```text
Authenticated User
        |
        v
Authentication
        |
        v
Row Level Security
        |
        v
Only Own Data
```

A user must never be able to access another user's:

* Trips
* GPS coordinates
* Vehicle information
* Personal statistics
* Private locations

Community statistics should be generated from aggregated data rather than exposing individual records.

---

## Application Structure

```text
drivevault/
|
+-- lib/
|   |
|   +-- core/
|   |
|   +-- features/
|   |   |
|   |   +-- dashboard/
|   |   +-- tracking/
|   |   +-- trips/
|   |   +-- analytics/
|   |   +-- vehicles/
|   |   +-- profile/
|   |   +-- settings/
|   |
|   +-- services/
|   |   |
|   |   +-- gps/
|   |   +-- location/
|   |   +-- database/
|   |   +-- sync/
|   |   +-- maps/
|   |
|   +-- shared/
|
+-- assets/
|
+-- docs/
|
+-- test/
|
+-- android/
|
+-- ios/
|
+-- pubspec.yaml
|
+-- README.md
```

---

## Roadmap

### Phase 1: Core MVP

* [x] Flutter project setup
* [x] Application architecture
* [x] Local encrypted database
* [x] GPS tracking engine
* [x] Start and stop trip
* [x] Distance calculation
* [x] Average speed
* [x] Maximum speed
* [x] Trip route
* [x] Trip history
* [x] Trip details
* [x] Basic dashboard
* [x] Skoda Fabia vehicle profile

### Phase 2: Analytics

* [x] Daily statistics
* [x] Monthly statistics
* [x] Yearly statistics
* [x] Lifetime statistics
* [x] Speed graphs
* [x] Distance graphs
* [x] Driving time analysis
* [x] Personal records
* [x] Route visualization
* [x] Elevation profile

### Phase 3: Privacy and Data

* [x] Privacy zones
* [x] GPX export
* [x] JSON export
* [x] CSV export
* [x] Complete data deletion
* [ ] Google Maps Timeline import
* [x] Local-only mode

### Phase 4: Cloud

* [ ] Supabase authentication
* [ ] Encrypted cloud synchronization
* [ ] Multi-device support
* [ ] Cloud backup
* [ ] Conflict resolution
* [ ] Account recovery

### Phase 5: Advanced Vehicle Features

* [ ] OBD-II support
* [x] Fuel tracking
* [x] Fuel economy
* [x] Odometer tracking
* [x] Vehicle maintenance records
* [x] Service reminders
* [ ] Engine telemetry

### Phase 6: Intelligent Features

* [x] Automatic trip detection
* [x] Automatic vehicle detection
* [x] Driving pattern analysis
* [x] Trip summaries
* [x] Route insights
* [ ] AI-assisted journey descriptions

---

## Design Direction

DriveVault should have a premium automotive dashboard aesthetic without looking like a racing game.

### Design Principles

* Dark interface
* Clean typography
* High information density where appropriate
* Large driving metrics
* Minimal distractions during active driving
* Strong map visualization
* Subtle animations
* Clear hierarchy
* Accessible contrast
* Privacy-focused controls

The active driving interface should prioritize safety and readability.

---

## Example User Journey

```text
Open DriveVault
       |
       v
Start Trip
       |
       v
GPS Tracking
       |
       v
Drive
       |
       v
Stop Trip
       |
       v
Trip Processing
       |
       v
Trip Summary
       |
       v
Save to Vault
       |
       v
Statistics Updated
```

---

## Long-Term Vision

DriveVault should become a long-term digital archive of a person's relationship with their vehicles and journeys.

For example, after several years:

```text
Akshay's DriveVault

Vehicles
1

Primary Vehicle
Skoda Fabia 2009

Driving History
2019 - 2026

Total Distance
12,842 km

Total Trips
428

Driving Time
247h 18m

Cities Visited
17

Longest Journey
387 km
```

The application should make it possible to look back years later and answer simple questions:

```text
How much have I driven?

Where have I been?

Which routes do I travel most?

What was my longest journey?

How has my driving changed over time?

Which vehicle did I use?
```

---

## Project Philosophy

DriveVault is built around a simple principle:

> Your journeys deserve a home.

The application should be useful without an account, functional without internet access, respectful of sensitive location data, and transparent about how user information is stored and processed.

DriveVault should never require users to give up ownership of their own driving history.

---

## License

MIT License

Copyright 2026 Akshay Sagar

---

## DriveVault

Track the drive. Keep the journey.
