# MohInfaq (Flutter)

Production-ready starter app:
- Supabase (CRUD) on `public.infaq_locations`
- Riverpod state management
- Google Maps markers + bottom sheet details
- Geolocator for current location

## 1) Setup

```bash
flutter pub get
flutter run
```

## 2) Supabase Config

Already configured in:
- `lib/core/app_constants.dart`

Table: `public.infaq_locations`

Expected columns (edit mapping if different):
- id (uuid, PK)
- name (text)
- phone_number (text)
- address (text)
- latitude (double)
- longitude (double)
- created_at (timestamptz)
- updated_at (timestamptz)

## 3) Google Maps API Key

### Android
Add in `android/app/src/main/AndroidManifest.xml` inside `<application>`:

```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="YOUR_GOOGLE_MAPS_API_KEY" />
```

### iOS
Add to `ios/Runner/Info.plist`:

```xml
<key>GMSApiKey</key>
<string>YOUR_GOOGLE_MAPS_API_KEY</string>
```

## 4) Location permissions

### Android
In `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

### iOS
In `ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>This app needs location to tag infaq address coordinates.</string>
```

## Notes
- Marker long-press isn't reliably supported; bottom sheet is shown on marker tap.

##
- Nak Quesillo!
