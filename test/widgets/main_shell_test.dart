import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/core/app_router.dart';
import 'package:mohinfaq/core/app_theme.dart';
import 'package:mohinfaq/models/activity.dart';
import 'package:mohinfaq/models/aid_record.dart';
import 'package:mohinfaq/models/recipient.dart';
import 'package:mohinfaq/providers/activity_providers.dart';
import 'package:mohinfaq/providers/aid_providers.dart';
import 'package:mohinfaq/providers/aid_status_providers.dart';
import 'package:mohinfaq/providers/auth_providers.dart';
import 'package:mohinfaq/providers/navigation_providers.dart';
import 'package:mohinfaq/providers/package_providers.dart';
import 'package:mohinfaq/providers/recipient_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Peranan semasa untuk ujian: null = belum login.
final _roleProvider = StateProvider<String?>((ref) => null);

const _recipient = Recipient(
  id: '1',
  name: 'Ahmad bin Abdullah yang namanya sangat panjang sekali',
  phoneNumber: '0123456789',
  address: 'Kampung Contoh, Pekan',
  latitude: 3.5,
  longitude: 103.4,
);

final _activity = Activity(
  id: 'a1',
  name: 'Bantuan Ramadan 2027 peringkat daerah',
  startsOn: DateTime(2027, 3, 1),
  endsOn: DateTime(2027, 4, 1),
  isCurrent: true,
);

List<Override> _overrides({
  List<Recipient> recipients = const [],
  List<Activity> activities = const [],
  List<ActivityContribution> recent = const [],
}) =>
    [
      isLoggedInProvider
          .overrideWith((ref) => ref.watch(_roleProvider) != null),
      authSessionProvider.overrideWith((ref) => Stream<Session?>.value(null)),
      userProfileProvider.overrideWith((ref) async {
        final role = ref.watch(_roleProvider);
        return role == null ? null : UserProfile(role: role, fullName: 'Uji');
      }),
      recipientListProvider.overrideWith((ref) async => recipients),
      activityListProvider.overrideWith((ref) async => activities),
      aidCountsProvider.overrideWith((ref) async => const {'1': 2}),
      currentAidRecipientIdsProvider
          .overrideWith((ref) async => const <String>{'1'}),
      aidRecipientIdsProvider
          .overrideWith((ref, id) async => const <String>{'1'}),
      activityRecentAidProvider.overrideWith((ref, id) async => recent),
      packagesProvider.overrideWith((ref, id) async => const []),
      aidItemsProvider.overrideWith((ref) async => const []),
      stockSummaryProvider.overrideWith((ref, id) async => const []),
      packageCountsProvider.overrideWith((ref, id) async => const []),
    ];

Future<ProviderContainer> _pump(
  WidgetTester tester,
  String? role, {
  List<Override>? overrides,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: overrides ?? _overrides());
  addTearDown(container.dispose);
  container.read(_roleProvider.notifier).state = role;
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      onGenerateRoute: AppRouter.onGenerateRoute,
    ),
  ));
  // Biar FutureProvider (profil, senarai) selesai tanpa pumpAndSettle,
  // kerana skeleton beranimasi tanpa henti.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return container;
}

List<String> _tabLabels(WidgetTester tester) {
  final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
  return [for (final d in bar.destinations) (d as NavigationDestination).label];
}

void main() {
  testWidgets('anon nampak 2 tab: Penerima dan Laporan', (tester) async {
    await _pump(tester, null);
    expect(_tabLabels(tester), ['Penerima', 'Laporan']);
    // Tab awal anon ialah Penerima.
    expect(find.text('Log masuk untuk merekod'), findsOneWidget);
  });

  testWidgets('pending nampak 2 tab dan banner menunggu kelulusan',
      (tester) async {
    await _pump(tester, 'pending');
    expect(_tabLabels(tester), ['Penerima', 'Laporan']);
    expect(find.text('Akaun menunggu kelulusan admin'), findsOneWidget);
  });

  testWidgets('editor nampak 3 tab dan mula di Sumbangan', (tester) async {
    await _pump(tester, 'editor');
    expect(_tabLabels(tester), ['Sumbangan', 'Penerima', 'Laporan']);
    expect(find.text('Tiada aktiviti semasa'),
        findsNWidgets(2)); // kad + sebab butang
    // Tiada aktiviti semasa: butang Beri sumbangan dilumpuhkan.
    final btn = tester.widget<FilledButton>(find.ancestor(
        of: find.text('Beri sumbangan'), matching: find.byType(FilledButton)));
    expect(btn.onPressed, isNull);
  });

  testWidgets('admin nampak 5 tab', (tester) async {
    await _pump(tester, 'admin');
    expect(_tabLabels(tester),
        ['Sumbangan', 'Penerima', 'Pakej', 'Aktiviti', 'Laporan']);
  });

  testWidgets('tab Pakej, Aktiviti dan Laporan boleh dibuka oleh admin',
      (tester) async {
    await _pump(tester, 'admin',
        overrides: _overrides(activities: [_activity]));
    for (final label in ['Pakej', 'Aktiviti', 'Laporan', 'Penerima']) {
      await tester.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text(label)));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull, reason: label);
    }
  });

  testWidgets('log keluar semasa di tab admin: bar dibina semula tanpa ralat',
      (tester) async {
    final c = await _pump(tester, 'admin');
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Aktiviti')));
    await tester.pump(const Duration(milliseconds: 100));
    c.read(_roleProvider.notifier).state = null;
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(_tabLabels(tester), ['Penerima', 'Laporan']);
  });

  testWidgets('permintaan tukar tab memilih Pakej untuk admin', (tester) async {
    final c = await _pump(tester, 'admin');
    c.read(tabRequestProvider.notifier).state = AppTab.pakej;
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
        find.text('Cipta aktiviti dalam tab Aktiviti dahulu.'), findsOneWidget);
    expect(c.read(tabRequestProvider), isNull);
  });

  test('tabsForRole ikut peranan', () {
    expect(tabsForRole(canEdit: false, isAdmin: false),
        [AppTab.penerima, AppTab.laporan]);
    expect(tabsForRole(canEdit: true, isAdmin: false),
        [AppTab.sumbangan, AppTab.penerima, AppTab.laporan]);
    expect(tabsForRole(canEdit: true, isAdmin: true), AppTab.values);
  });

  testWidgets('muat 360x640 teks x1.3: Sumbangan, Penerima, admin 5 tab',
      (tester) async {
    final recent = [
      ActivityContribution(
        record: AidRecord(
          id: 'r1',
          activityId: 'a1',
          recipientId: '1',
          aidType: 'tunai',
          amountRm: 150,
          givenAt: DateTime.now().subtract(const Duration(hours: 3)),
        ),
        recipientName: _recipient.name,
      ),
    ];
    await _pump(tester, 'admin',
        textScale: 1.3,
        overrides: _overrides(
            recipients: [_recipient], activities: [_activity], recent: recent));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Tunai RM150.00'), findsOneWidget);

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Penerima')));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Ahmad bin Abdullah'), findsOneWidget);

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Pakej')));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
  });
}
