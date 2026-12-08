import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../models/recipient.dart';
import '../providers/aid_status_providers.dart';
import '../providers/recipient_providers.dart';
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

  void _newRecipient() =>
      Navigator.pushReplacementNamed(context, AppRoutes.recipientNew);

  void _pick(Recipient r) => Navigator.pushReplacementNamed(
        context,
        AppRoutes.aid,
        arguments: AidFormArgs(r),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(recipientListProvider);
    final received =
        ref.watch(currentAidRecipientIdsProvider).valueOrNull ?? const {};
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Cari Penerima')),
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
                  final list = _filter(all);
                  if (list.isEmpty) {
                    return EmptyState(
                      title:
                          all.isEmpty ? 'Belum ada penerima' : 'Tiada padanan',
                      subtitle: all.isEmpty
                          ? 'Mulakan dengan menambah penerima baru.'
                          : 'Tiada penerima sepadan dengan "${_ctrl.text.trim()}". Anda boleh menambah penerima baru.',
                    );
                  }
                  return ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
                    itemCount: list.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpace.sm),
                    itemBuilder: (_, i) => RecipientCard(
                      recipient: list[i],
                      receivedCurrent: received.contains(list[i].id),
                      onTap: () => _pick(list[i]),
                    ),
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
                    onPressed: _newRecipient,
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
