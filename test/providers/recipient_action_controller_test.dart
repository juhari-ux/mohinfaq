import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mohinfaq/models/recipient.dart';
import 'package:mohinfaq/providers/recipient_providers.dart';

class MockRepo extends Mock implements RecipientRepository {}

const sample = Recipient(
  id: '1',
  name: 'Ali',
  phoneNumber: '0123456789',
  address: 'Kuantan',
  latitude: 3.5,
  longitude: 103.4,
);

void main() {
  late MockRepo repo;
  late ProviderContainer container;
  late int fetchCount;

  setUpAll(() => registerFallbackValue(sample));

  setUp(() {
    repo = MockRepo();
    fetchCount = 0;
    when(() => repo.fetchAll()).thenAnswer((_) async {
      fetchCount++;
      return [sample];
    });
    container = ProviderContainer(overrides: [
      recipientRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(container.dispose);
  });

  Future<void> primeList() async {
    // Simpan langganan supaya provider hidup dan invalidate mencetuskan fetch semula.
    container.listen(recipientListProvider, (_, __) {});
    await container.read(recipientListProvider.future);
    expect(fetchCount, 1);
  }

  Future<void> expectRefetched() async {
    await container.read(recipientListProvider.future);
    expect(fetchCount, 2);
  }

  test('add berjaya: pulang Recipient, state AsyncData, senarai di-invalidate',
      () async {
    await primeList();
    when(() => repo.insert(
          name: any(named: 'name'),
          phoneNumber: any(named: 'phoneNumber'),
          address: any(named: 'address'),
          latitude: any(named: 'latitude'),
          longitude: any(named: 'longitude'),
        )).thenAnswer((_) async => sample);

    final r =
        await container.read(recipientActionControllerProvider.notifier).add(
              name: 'Ali',
              phoneNumber: '0123456789',
              address: 'Kuantan',
              latitude: 3.5,
              longitude: 103.4,
            );

    expect(r, sample);
    expect(container.read(recipientActionControllerProvider),
        isA<AsyncData<void>>());
    await expectRefetched();
  });

  test('add lontar: pulang null, state AsyncError, senarai tidak di-invalidate',
      () async {
    await primeList();
    when(() => repo.insert(
          name: any(named: 'name'),
          phoneNumber: any(named: 'phoneNumber'),
          address: any(named: 'address'),
          latitude: any(named: 'latitude'),
          longitude: any(named: 'longitude'),
        )).thenThrow(Exception('gagal'));

    final r =
        await container.read(recipientActionControllerProvider.notifier).add(
              name: 'Ali',
              phoneNumber: '0',
              address: 'x',
              latitude: 1,
              longitude: 2,
            );

    expect(r, isNull);
    expect(container.read(recipientActionControllerProvider).hasError, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(fetchCount, 1);
  });

  test('update berjaya dan lontar', () async {
    await primeList();
    when(() => repo.update(any())).thenAnswer((_) async => sample);
    final ctrl = container.read(recipientActionControllerProvider.notifier);

    expect(await ctrl.update(sample), sample);
    await expectRefetched();

    when(() => repo.update(any())).thenThrow(Exception('gagal'));
    expect(await ctrl.update(sample), isNull);
    expect(container.read(recipientActionControllerProvider).hasError, isTrue);
  });

  test('delete berjaya -> true; lontar -> false + AsyncError', () async {
    await primeList();
    when(() => repo.delete(any())).thenAnswer((_) async {});
    final ctrl = container.read(recipientActionControllerProvider.notifier);

    expect(await ctrl.delete('1'), isTrue);
    expect(container.read(recipientActionControllerProvider),
        isA<AsyncData<void>>());
    await expectRefetched();

    when(() => repo.delete(any())).thenThrow(StateError('0 baris'));
    expect(await ctrl.delete('1'), isFalse);
    expect(container.read(recipientActionControllerProvider).hasError, isTrue);
  });
}
