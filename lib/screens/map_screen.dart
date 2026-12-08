import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../core/app_theme.dart';
import '../core/location_helper.dart';
import '../models/recipient.dart';
import '../providers/activity_providers.dart';
import '../providers/aid_status_providers.dart';
import '../providers/recipient_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/empty_state.dart';
import '../widgets/mini_map.dart';
import '../widgets/skeleton.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _controller = MapController();
  LatLng? _me;
  final ValueNotifier<MapCamera?> _camera = ValueNotifier(null);
  _AidFilter _filter = _AidFilter.all;
  bool _locating = false;

  @override
  void dispose() {
    _camera.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _syncCamera() {
    // Tangguh ke selepas frame supaya tidak mencetus rebuild semasa layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _camera.value = _controller.camera;
    });
  }

  void _zoomInto(List<Recipient> members) {
    final pts = members.map((e) => LatLng(e.latitude, e.longitude)).toList();
    final bounds = LatLngBounds.fromPoints(pts);
    final same = bounds.north == bounds.south && bounds.east == bounds.west;
    if (same) {
      _controller.move(
          bounds.center, (_controller.camera.zoom + 2).clamp(1, 19));
    } else {
      _controller.fitCamera(CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(64),
        maxZoom: _clusterOffZoom,
      ));
    }
  }

  Future<void> _goToMe() async {
    setState(() => _locating = true);
    final res = await locateUser(ref.read(locationServiceProvider));
    if (!mounted) return;
    setState(() => _locating = false);
    final pos = res.position;
    if (pos == null) {
      AppSnack.error(context, res.error ?? 'Gagal mendapatkan lokasi.');
      if (res.needsSettings) await Geolocator.openAppSettings();
      return;
    }
    final me = LatLng(pos.latitude, pos.longitude);
    setState(() => _me = me);
    _controller.move(me, 16);
  }

  void _showDetails(Recipient recipient) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => _PinSheet(
        recipient: recipient,
        onDetail: () {
          Navigator.pop(ctx);
          Navigator.pushNamed(context, AppRoutes.detail, arguments: recipient);
        },
      ),
    );
  }

  Marker _pinMarker(Recipient recipient, {bool received = false}) => Marker(
        point: LatLng(recipient.latitude, recipient.longitude),
        width: 48,
        height: 48,
        alignment: Alignment.topCenter,
        child: Semantics(
          button: true,
          label: 'Penanda ${recipient.name}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _showDetails(recipient),
            child: Icon(Icons.location_pin,
                color: received ? AppColors.gold : AppColors.navy, size: 32),
          ),
        ),
      );

  Marker _clusterMarker(MapCluster c) {
    return Marker(
      point: c.center,
      width: 48,
      height: 48,
      child: Semantics(
        button: true,
        label: 'Kelompok ${c.members.length} lokasi. Ketik untuk zum masuk',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _zoomInto(c.members),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.navy,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.gold, width: 3),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 4),
              ],
            ),
            child: Text(
              '${c.members.length}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipientAsync = ref.watch(recipientListProvider);
    final canEdit = ref.watch(canEditProvider);
    final currentActivity = ref.watch(currentActivityProvider).valueOrNull;
    final received = ref.watch(currentAidRecipientIdsProvider).valueOrNull ??
        const <String>{};
    final useFilter = canEdit && currentActivity != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Peta Lokasi Penerima')),
      body: recipientAsync.when(
        loading: () => const SkeletonList(count: 3),
        error: (e, _) => EmptyState(
          title: 'Gagal dimuatkan',
          subtitle: 'Sila semak sambungan internet dan cuba lagi.',
          onRetry: () => ref.invalidate(recipientListProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              title: 'Tiada penanda',
              subtitle: 'Tambah penerima dahulu.',
            );
          }
          final shown = !useFilter
              ? items
              : [
                  for (final e in items)
                    if (_filter == _AidFilter.all ||
                        (_filter == _AidFilter.received) ==
                            received.contains(e.id))
                      e,
                ];
          final points =
              items.map((e) => LatLng(e.latitude, e.longitude)).toList();
          final single = points.length == 1;

          return Stack(
            children: [
              FlutterMap(
                mapController: _controller,
                options: MapOptions(
                  initialCenter: points.first,
                  initialZoom: 15,
                  maxZoom: 19,
                  onMapReady: _syncCamera,
                  onPositionChanged: (_, __) => _syncCamera(),
                  initialCameraFit: single
                      ? null
                      : CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(points),
                          padding: const EdgeInsets.all(48),
                          maxZoom: 17,
                        ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: osmTileUrl,
                    userAgentPackageName: appPackageName,
                  ),
                  ValueListenableBuilder<MapCamera?>(
                    valueListenable: _camera,
                    builder: (_, camera, __) {
                      final clusters = camera == null
                          ? [
                              for (final e in shown) MapCluster([e])
                            ]
                          : clusterRecipients(shown, camera);
                      return MarkerLayer(
                        markers: [
                          for (final c in clusters)
                            if (c.members.length == 1)
                              _pinMarker(c.members.first,
                                  received: useFilter &&
                                      received.contains(c.members.first.id))
                            else
                              _clusterMarker(c),
                          if (_me != null)
                            Marker(
                              point: _me!,
                              width: 22,
                              height: 22,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.blue,
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: Colors.white, width: 3),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  RichAttributionWidget(
                    alignment: AttributionAlignment.bottomLeft,
                    attributions: [
                      TextSourceAttribution(
                        '© OpenStreetMap contributors',
                        onTap: () => launchUrl(
                          Uri.parse('https://www.openstreetmap.org/copyright'),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (useFilter)
                Positioned(
                  top: AppSpace.sm,
                  left: 0,
                  right: 0,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: Row(
                      children: [
                        for (final f in _AidFilter.values) ...[
                          ChoiceChip(
                            label: Text(f.label),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                            backgroundColor:
                                Theme.of(context).colorScheme.surface,
                          ),
                          const SizedBox(width: AppSpace.sm),
                        ],
                      ],
                    ),
                  ),
                ),
              Positioned(
                right: AppSpace.lg,
                bottom: 56,
                child: FloatingActionButton(
                  heroTag: 'my-location',
                  tooltip: 'Lokasi saya',
                  onPressed: _locating ? null : _goToMe,
                  child: _locating
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

enum _AidFilter {
  all('Semua'),
  received('Sudah terima'),
  notReceived('Belum terima');

  const _AidFilter(this.label);
  final String label;
}

/// Zum paling tinggi di mana kelompok masih dibentuk; di atasnya semua pin
/// dipaparkan sendiri.
const _clusterOffZoom = 18.0;

/// Kumpulan rekod yang berdekatan pada zum semasa.
class MapCluster {
  MapCluster(this.members);
  final List<Recipient> members;

  LatLng get center {
    var lat = 0.0, lng = 0.0;
    for (final m in members) {
      lat += m.latitude;
      lng += m.longitude;
    }
    return LatLng(lat / members.length, lng / members.length);
  }
}

/// Pengelompokan ikut jarak dalam ruang piksel pada zum kamera semasa.
/// Mana-mana dua kumpulan yang pusatnya lebih rapat daripada [minDistance]
/// digabungkan, jadi bulatan kelompok (48 px) dan pin tidak bertindih.
List<MapCluster> clusterRecipients(List<Recipient> items, MapCamera camera,
    {double minDistance = 72}) {
  if (camera.zoom >= _clusterOffZoom) {
    return [
      for (final e in items) MapCluster([e])
    ];
  }
  final groups = <_PixelGroup>[];
  for (final e in items) {
    final p = camera.projectAtZoom(LatLng(e.latitude, e.longitude));
    final hit =
        groups.where((g) => (g.center - p).distance < minDistance).firstOrNull;
    if (hit == null) {
      groups.add(_PixelGroup(p, e));
    } else {
      hit.add(p, e);
    }
  }
  // Gabung semula sehingga stabil: pusat kumpulan beralih bila ahli ditambah,
  // jadi dua kumpulan boleh menjadi terlalu rapat selepas pusingan pertama.
  var merged = true;
  while (merged) {
    merged = false;
    for (var i = 0; i < groups.length && !merged; i++) {
      for (var j = i + 1; j < groups.length; j++) {
        if ((groups[i].center - groups[j].center).distance < minDistance) {
          groups[i].absorb(groups.removeAt(j));
          merged = true;
          break;
        }
      }
    }
  }
  return [for (final g in groups) MapCluster(g.members)];
}

class _PixelGroup {
  _PixelGroup(Offset p, Recipient e)
      : _sum = p,
        members = [e];
  Offset _sum;
  final List<Recipient> members;

  Offset get center => _sum / members.length.toDouble();

  void add(Offset p, Recipient e) {
    _sum += p;
    members.add(e);
  }

  void absorb(_PixelGroup other) {
    _sum += other._sum;
    members.addAll(other.members);
  }
}

class _PinSheet extends StatelessWidget {
  const _PinSheet({required this.recipient, required this.onDetail});
  final Recipient recipient;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding:
            const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(recipient.name,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpace.sm),
            if (recipient.phoneNumber.isNotEmpty)
              Row(children: [
                const Icon(Icons.phone_outlined, size: 18),
                const SizedBox(width: AppSpace.sm),
                Flexible(child: Text(recipient.phoneNumber)),
              ]),
            if (recipient.address.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.home_outlined, size: 18),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(recipient.address,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ]),
            ],
            const SizedBox(height: AppSpace.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onDetail,
                icon: const Icon(Icons.info_outline),
                label: const Text('Butiran'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
