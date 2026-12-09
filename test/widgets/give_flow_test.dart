import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/core/app_theme.dart';
import 'package:mohinfaq/models/activity.dart';
import 'package:mohinfaq/models/aid_record.dart';
import 'package:mohinfaq/models/recipient.dart';
import 'package:mohinfaq/providers/activity_providers.dart';
import 'package:mohinfaq/providers/aid_providers.dart';
import 'package:mohinfaq/providers/aid_status_providers.dart';
import 'package:mohinfaq/providers/auth_providers.dart';
import 'package:mohinfaq/providers/package_providers.dart';
import 'package:mohinfaq/providers/recipient_providers.dart';
import 'package:mohinfaq/screens/aid_form_screen.dart';
import 'package:mohinfaq/screens/home_tab_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _recipient = Recipient(
  id: '1',
  name: 'Ahmad bin Abdullah',
  phoneNumber: '0123456789',
  address: 'Kampung Contoh',
  latitude: 3.5,
  longitude: 103.4,
);

/// Pengawal palsu: merekod rekod yang cuba disimpan, tanpa DB.
class _SpyController extends AidActionController {
  _SpyController(super.ref);
  final saved = <AidRecord>[];

  @override
  Future<AidRecord?> save(AidRecord record) async {
    saved.add(record);
    return record.copyWith(id: '99');
  }
}

Activity _act({int? startOffset, int? endOffset}) {
  final today = malaysiaToday();
  return Activity(
    id: 'a1',
    name: 'Bantuan Ramadan',
    startsOn:
        startOffset == null ? null : today.add(Duration(days: startOffset)),
    endsOn: endOffset == null ? null : today.add(Duration(days: endOffset)),
    isCurrent: true,
  );
}

List<Override> _overrides(String role, List<Activity> activities,
        {_SpyController Function(Ref)? spy}) =>
    [
      authSessionProvider.overrideWith((ref) => Stream<Session?>.value(null)),
      isLoggedInProvider.overrideWith((ref) => true),
      userProfileProvider.overrideWith(
          (ref) async => UserProfile(role: role, fullName: 'Uji')),
      recipientListProvider.overrideWith((ref) async => const [_recipient]),
      activityListProvider.overrideWith((ref) async => activities),
      aidCountsProvider.overrideWith((ref) async => const {}),
      currentAidRecipientIdsProvider
          .overrideWith((ref) async => const <String>{}),
      aidRecipientIdsProvider.overrideWith((ref, id) async => const <String>{}),
      activityRecentAidProvider.overrideWith((ref, id) async => const []),
      packagesProvider.overrideWith((ref, id) async => const []),
      aidItemsProvider.overrideWith((ref) async => const []),
      if (spy != null) aidActionControllerProvider.overrideWith(spy),
    ];

Future<void> _pump(WidgetTester tester, Widget home, List<Override> overrides,
    {double textScale = 1.0}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

FilledButton _giveButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.ancestor(
        of: find.text('Beri sumbangan'), matching: find.byType(FilledButton)));

void main() {
  group('butang Beri sumbangan ikut status aktiviti', () {
    testWidgets('aktif bila hari ini dalam tarikh (ends_on hari ini inklusif)',
        (tester) async {
      await _pump(tester, const HomeTabScreen(),
          _overrides('editor', [_act(startOffset: -3, endOffset: 0)]));
      expect(_giveButton(tester).onPressed, isNotNull);
      expect(find.textContaining('Aktiviti belum bermula'), findsNothing);
      expect(find.textContaining('Aktiviti sudah tamat'), findsNothing);
    });

    testWidgets('tarikh kosong sentiasa aktif', (tester) async {
      await _pump(
          tester, const HomeTabScreen(), _overrides('editor', [_act()]));
      expect(_giveButton(tester).onPressed, isNotNull);
    });

    testWidgets('kelabu: belum bermula; editor tiada pautan', (tester) async {
      await _pump(tester, const HomeTabScreen(),
          _overrides('editor', [_act(startOffset: 1, endOffset: 5)]));
      expect(_giveButton(tester).onPressed, isNull);
      expect(find.textContaining('Aktiviti belum bermula. Bermula'),
          findsOneWidget);
      expect(find.text('Ubah tarikh aktiviti'), findsNothing);
      expect(find.text('Minta admin ubah tarikh aktiviti'), findsOneWidget);
    });

    testWidgets('kelabu: sudah tamat; admin nampak pautan', (tester) async {
      await _pump(tester, const HomeTabScreen(),
          _overrides('admin', [_act(startOffset: -5, endOffset: -1)]));
      expect(_giveButton(tester).onPressed, isNull);
      expect(find.textContaining('Aktiviti sudah tamat pada'), findsOneWidget);
      expect(find.text('Ubah tarikh aktiviti'), findsOneWidget);
    });

    testWidgets('kelabu: tiada aktiviti semasa', (tester) async {
      await _pump(
          tester, const HomeTabScreen(), _overrides('editor', const []));
      expect(_giveButton(tester).onPressed, isNull);
      expect(
          find.text('Minta admin tetapkan aktiviti semasa.'), findsOneWidget);
    });
  });

  group('skrin sumbangan', () {
    final overrides = _overrides('editor', [_act()], spy: _SpyController.new);

    testWidgets('simpan ditolak bila kosong (muat 360x640 teks x1.3)',
        (tester) async {
      await _pump(tester, const AidFormScreen(recipient: _recipient), overrides,
          textScale: 1.3);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(AidFormScreen)));
      await tester.tap(find.text('Simpan'));
      await tester.pump();
      expect(find.text('Pilih pakej, tambah item atau isi jumlah RM'),
          findsOneWidget);
      expect(
          (container.read(aidActionControllerProvider.notifier)
                  as _SpyController)
              .saved,
          isEmpty);
      expect(tester.takeException(), isNull);
      // Jenis bantuan sudah dibuang daripada UI.
      expect(find.text('Jenis bantuan'), findsNothing);
    });

    testWidgets('RM sahaja diterima; aidType dihantar null', (tester) async {
      await _pump(tester, const AidFormScreen(recipient: _recipient),
          _overrides('editor', [_act()], spy: _SpyController.new));
      final container =
          ProviderScope.containerOf(tester.element(find.byType(AidFormScreen)));
      await tester.tap(find.text('Butiran lain (pilihan)'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Jumlah (RM)'), '50');
      await tester.tap(find.text('Simpan'));
      await tester.pump();
      final spy = container.read(aidActionControllerProvider.notifier)
          as _SpyController;
      expect(spy.saved, hasLength(1));
      expect(spy.saved.single.aidType, isNull);
      expect(spy.saved.single.amountRm, 50);
      expect(spy.saved.single.id, isEmpty);
    });
  });
}
