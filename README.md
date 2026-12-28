# Futsal Booking

A portfolio-ready futsal booking app with a Flutter client, Go/Gin REST API,
SQLite database, JWT authentication, and an on-device SQLite booking cache.
MySQL is not required.

## Features

- Player and venue-owner registration and login
- Search courts by venue name or area
- Discover mapped futsal venues around Bhaktapur and open their map listings
- Save favourite courts locally and sort bookable courts by price
- Owners configure court opening hours, evening pricing, and Saturday surcharges
- Players browse dates and book available hourly slots
- Slot prices are snapshotted when booked, so later rate changes do not change history
- Owners approve booking requests; players and owners can cancel bookings
- Owners see today's schedule, pending requests, and approved booking value this month
- In-app notifications alert owners to new requests and players to booking decisions
- Database unique slot constraint prevents double-booking
- Booking list is cached locally and remains readable while the API is offline
- Responsive Material 3 UI with pitch-inspired visuals, validation, loading,
  empty, and retry states

## Project structure

```text
app/
  lib/
    core/
      network/       # API client, session, and error helpers
      storage/       # On-device SQLite booking cache
    features/
      auth/          # Sign-in and registration
      bookings/      # Booking model, repository, and screen
      courts/        # Court model, repository, search, and slot picker
      home/          # App shell and navigation
    app.dart
    main.dart
  test/
    app_test.dart
  android/             # Android app target
  ios/                 # iOS app target
  windows/             # Windows desktop app target
  pubspec.yaml
backend/
  main.go            # Gin API, GORM models, and SQLite setup
  futsal.db          # Created automatically on first API startup
  go.mod
```

## Start the API

Install Go, then run these commands in PowerShell:

```powershell
cd C:\futsal-booking\backend
go mod tidy
$env:DB_PATH = 'futsal.db'
$env:JWT_SECRET = 'replace-with-a-random-secret-of-at-least-16-characters'
go run .
```

`DB_PATH` is optional; the default database file is `futsal.db` in the backend
folder. GORM creates the tables and booking-slot unique index automatically.
Keep the API running; it listens on port `8080`.

## Run the Flutter app

Install Flutter. For Windows desktop, also install Visual Studio with the
**Desktop development with C++** workload. Then, in a second PowerShell window:

```powershell
cd C:\futsal-booking\app
flutter pub get
flutter run -d windows
```

Windows uses `http://127.0.0.1:8080` for the local API. The Android emulator
uses `http://10.0.2.2:8080`. For a physical Android device, use your computer's
LAN IP:

```powershell
flutter run --dart-define=API=http://YOUR_PC_IP:8080
```

Use HTTPS for production and for iOS devices. Flutter Web is not currently
supported.

## Nearby Bhaktapur listings and image credits

The nearby directory currently includes Khwopa Futsal, Healthy Futsal Pvt. Ltd.,
and Bhaktapur Futsal, based on their mapped names and locations in
[OpenStreetMap](https://www.openstreetmap.org/copyright). Listings can be
incomplete or outdated; use the map links to check current photos and details.
These places are informational and are not bookable in the app unless their
owners create a Futsal Booking listing.

The court photograph is illustrative and is not a photograph of any listed
Bhaktapur venue: “Futsal court” by [Kai Hendry](https://www.flickr.com/photos/16105436@N00/8169315128),
licensed under [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/).
Venue-specific photos are opened through the map listing.
