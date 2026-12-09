import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../core/friendly_error.dart';
import '../models/recipient.dart';
import '../models/aid_record.dart';
import '../providers/activity_providers.dart';
import '../providers/aid_providers.dart';
import '../providers/aid_status_providers.dart';
import '../providers/recipient_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/empty_state.dart';
import '../widgets/recipient_card.dart';
import '../widgets/skeleton.dart';

/// Langkah pertama Tambah: cari penerima sedia ada atau cipta yang baru.
class RecipientSearchScreen extends ConsumerStatefulWidget {
  const RecipientSearchScreen({super.key});

  @override
  ConsumerState<RecipientSearchScreen> createState() =>
      _RecipientSearchScreenState();
}

class _RecipientSearchScreenState extends ConsumerState<RecipientSearchScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<Recipient> _filter(List<Recipient> all) {
    final q = _ctrl.text.trim().toLowerCase();
    if (q.isEmpty) return all;
    final qDigits = q.replaceAll(RegExp(r'[\s\-]'), '');
    return all.where((r) {
      if (r.name.toLowerCase().contains(q)) return true;
      final phone = r.phoneNumber.replaceAll(RegExp(r'[\s\-]'), '');
      return qDigits.isNotEmpty && phone.contains(qDigits);
    }).toList();
  }

  bool _opening = false;

  /// Penerima baru: borang pulang [Recipient] (atau null jika dibatal).
  Future<void> _newRecipient() async {
    final text = _ctrl.text.trim();
    final r = await Navigator.of(context).pushNamed<Recipient>(
        AppRoutes.recipientNew,
        arguments: text.isEmpty ? null : text);
    if (r != null && mounted) await _open(r);
  }

  /// Satu pintu masuk: sudah terima -> mod ubah, jika tidak -> mod baru.
  Future<void> _open(Recipient r) async {
    if (_opening) return;
    final received =
        ref.read(currentAidRecipientIdsProvider).valueOrNull ?? const {};
    AidRecord? existing;
    if (received.contains(r.id)) {
      setState(() => _opening = true);
      try {
        final activity = await ref.read(currentActivityProvider.future);
        final history =
            await ref.read(aidRepositoryProvider).forRecipient(r.id);
        existing =
            history.where((x) => x.activityId == activity?.id).firstOrNull;
      } catch (e) {
        if (mounted) {
          setState(() => _opening = false);
          AppSnack.error(
              context, 'Gagal memuatkan sumbangan. ${friendlyError(e)}');
        }
        return;
      }
      if (!mounted) return;
      setState(() => _opening = false);
    }
    await Navigator.of(context)
        .pushNamed(AppRoutes.aid, arguments: AidFormArgs(r, record: existing));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(recipientListProvider);
    final received =
        ref.watch(currentAidRecipientIdsProvider).valueOrNull ?? const {};
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pilih penerima')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
              child: TextField(
                controller: _ctrl,
                // Teks BM: jangan biar autocorrect iOS/Android menukar perkataan.
                autocorrect: false,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nama atau telefon...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _ctrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Kosongkan carian',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _ctrl.clear();
                            setState(() {});
                          },
                        ),
                ),
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => const SkeletonList(count: 4),
                error: (e, _) => EmptyState(
                  title: 'Gagal dimuatkan',
                  subtitle: 'Sila semak sambungan internet dan cuba lagi.',
                  onRetry: () => ref.invalidate(recipientListProvider),
                ),
                data: (all) {
                  var list = _filter(all);
                  if (_ctrl.text.trim().isEmpty) {
                    // Yang belum terima dahulu; yang sudah terima di bawah.
                    list = [
                      ...list.where((r) => !received.contains(r.id)),
                      ...list.where((r) => received.contains(r.id)),
                    ];
                  }
                  if (list.isEmpty) {
                    final q = _ctrl.text.trim();
                    return EmptyState(
                      title:
                          all.isEmpty ? 'Belum ada penerima' : 'Tiada padanan',
                      subtitle: all.isEmpty
                          ? 'Mulakan dengan menambah penerima baru.'
                          : 'Tiada penerima sepadan dengan "$q".',
                      action: q.isEmpty
                          ? null
                          : FilledButton.tonal(
                              onPressed: _newRecipient,
                              child: Text("Tambah '$q' sebagai penerima baru",
                                  textAlign: TextAlign.center),
                            ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                        child: Text('${list.length} penerima',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                      ),
                      Expanded(
                        child: ListView.separated(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(AppSpace.lg,
                              AppSpace.sm, AppSpace.lg, AppSpace.lg),
                          itemCount: list.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpace.sm),
                          itemBuilder: (_, i) => RecipientCard(
                            recipient: list[i],
                            receivedCurrent: received.contains(list[i].id),
                            editHint: true,
                            onTap: () => _open(list[i]),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Material(
              elevation: 6,
              color: theme.colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _opening ? null : _newRecipient,
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Penerima baru'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
