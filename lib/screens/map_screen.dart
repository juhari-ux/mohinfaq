import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../models/infaq.dart';
import '../providers/infaq_providers.dart';
import '../widgets/app_loading.dart';
import '../widgets/empty_state.dart';

class MapScreen extends ConsumerWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final infaqAsync = ref.watch(infaqListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Map View (OSM)')),
      body: infaqAsync.when(
        loading: () => const AppLoading(label: 'Loading map data...'),
        error: (e, _) => EmptyState(
          title: 'Failed to load',
          subtitle: e.toString(),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              title: 'No markers',
              subtitle: 'Add some infaq data first.',
            );
          }

          final first = items.first;

          return FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(first.latitude, first.longitude),
              initialZoom: 13,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.mohinfaq',
              ),

              /// ✅ Marker Layer with Label
              MarkerLayer(
                markers: items.map((infaq) {
                  return Marker(
                    width: 140,
                    height: 70,
                    point: LatLng(infaq.latitude, infaq.longitude),
                    child: _MarkerWithLabel(
                      infaq: infaq,
                      onTap: () => _showDetails(context, infaq),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDetails(BuildContext context, Infaq infaq) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => _InfaqBottomSheet(infaq: infaq),
    );
  }
}

class _MarkerWithLabel extends StatelessWidget {
  const _MarkerWithLabel({
    required this.infaq,
    required this.onTap,
  });

  final Infaq infaq;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          /// 🏷 Label
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 4,
                )
              ],
            ),
            child: Text(
              infaq.name,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),

          const SizedBox(height: 4),

          /// 🔴 Red Pin
          const Icon(
            Icons.location_pin,
            color: Colors.red,
            size: 40,
          ),
        ],
      ),
    );
  }
}

class _InfaqBottomSheet extends StatelessWidget {
  const _InfaqBottomSheet({required this.infaq});
  final Infaq infaq;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            infaq.name,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.phone, size: 18),
              const SizedBox(width: 8),
              Text(infaq.phoneNumber),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.home, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(infaq.address)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on, size: 18),
              const SizedBox(width: 8),
              Text(
                '(${infaq.latitude.toStringAsFixed(6)}, ${infaq.longitude.toStringAsFixed(6)})',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
