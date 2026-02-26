<!-- .github/copilot-instructions.md - Guidance for AI coding agents -->
# MohInfaq — AI agent instructions

Purpose: concise, actionable guidance so an AI assistant becomes productive immediately in this Flutter+Supabase repo.

Big picture
- Single Flutter app using Riverpod for state, Supabase for backend (table: `public.infaq_locations`), Google Maps + Geolocator for map/location UX.
- App entry: [lib/main.dart](lib/main.dart) — initializes Supabase using constants in [lib/core/app_constants.dart](lib/core/app_constants.dart) and wraps the app in `ProviderScope`.
- Navigation: simple route dispatch in [lib/core/app_router.dart](lib/core/app_router.dart).

Critical files & patterns (read these first)
- Supabase connection & secrets: [lib/core/app_constants.dart](lib/core/app_constants.dart) — contains `supabaseUrl`, `supabaseAnonKey`, and `tableInfaqLocations`.
- Providers & data layer: [lib/providers/infaq_providers.dart](lib/providers/infaq_providers.dart) — defines `supabaseClientProvider`, `InfaqRepository`, `infaqListProvider`, and `InfaqActionController` (StateNotifier + AsyncValue pattern).
- Data model: [lib/models/infaq.dart](lib/models/infaq.dart) — mapping rules from Supabase row -> Dart model and `toInsertMap`/`toUpdateMap` conventions.
- UX screens: [lib/screens/](lib/screens) — list, add, edit, and map screens; routes wired in `AppRouter`.
- Location handling: [lib/core/location_service.dart](lib/core/location_service.dart) — encapsulates Geolocator usage and permission flow.
- Supabase helper (currently minimal): [lib/services/supabase_service.dart](lib/services/supabase_service.dart).

Project-specific conventions
- Riverpod usage: prefer `Provider` for simple services, `StateNotifierProvider` for action controllers. Repositories are injected via providers and consumed using `ref.watch` or `ref.read`.
- Repository methods return domain models (e.g., `Infaq`) or lists; callers invalidate `infaqListProvider` after mutations to refresh UI.
- `Infaq.fromMap()` expects Supabase column names: `id`, `name`, `phone_number`, `address`, `latitude`, `longitude`, `created_at`, `updated_at`. Keep column names aligned when changing DB schema.
- Insert vs update payloads: use `toInsertMap()` for creating records, `toUpdateMap()` includes `updated_at` timestamp.

Developer workflows (commands & environment)
- Setup and run: `flutter pub get` then `flutter run` (see [README.md](README.md)).
- Supabase: the anon key + URL are hard-coded in [lib/core/app_constants.dart](lib/core/app_constants.dart). To test against a different project, update those constants or change initialization in [lib/main.dart](lib/main.dart).
- Google Maps API key: Android/iOS config steps are in [README.md](README.md) — add keys to `AndroidManifest.xml` and `Info.plist`.
- Permissions: Location permissions handled by `geolocator`; ensure platform permission entries are present (see README).

Integration & extension notes
- Adding a DB column: update Supabase table, then update `Infaq.fromMap()` and `toInsertMap()/toUpdateMap()` in [lib/models/infaq.dart](lib/models/infaq.dart). Update any UI forms/screens under `lib/screens/`.
- Adding new providers: follow `infaq_providers.dart` pattern — expose a repository provider, a FutureProvider for read lists, and a StateNotifier for mutation flows.
- Avoid duplicating Supabase clients; use `supabaseClientProvider` to get `Supabase.instance.client`.

Debugging + testing hints
- No automated tests present. Use `flutter run` and Flutter DevTools for UI/debugging.
- For network/Supabase issues, reproduce flows via the repository methods in `infaq_providers.dart` since they centralize CRUD.

Security & operational cautions
- `supabaseAnonKey` is stored in [lib/core/app_constants.dart](lib/core/app_constants.dart). Treat as a public anon key (not a service role key), but rotate/remove secrets before publishing.
- Date parsing: `Infaq.fromMap` uses `DateTime.tryParse` on `created_at`/`updated_at` — Supabase may return timestamptz as ISO strings; keep format consistent.

If anything above is unclear or you want the instructions expanded (tests, CI, or PR guidance), tell me which area to improve.
