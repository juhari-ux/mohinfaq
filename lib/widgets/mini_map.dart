import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_spacing.dart';
import '../core/app_theme.dart';

const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const appPackageName = 'com.example.mohinfaq';

/// Peta kecil dengan satu pin. Bukan interaktif secara lalai.
class MiniMap extends StatelessWidget {
  const MiniMap({
    super.key,
    required this.latitude,
    required this.longitude,
    this.height = 160,
    this.zoom = 16,
    this.interactive = false,
  });

  final double latitude;
  final double longitude;
  final double height;
  final double zoom;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);
    return Semantics(
      label: 'Peta lokasi',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: SizedBox(
          height: height,
          child: FlutterMap(
            key: ValueKey('$latitude,$longitude'),
            options: MapOptions(
              initialCenter: point,
              initialZoom: zoom,
              interactionOptions: InteractionOptions(
                flags: interactive ? InteractiveFlag.all : InteractiveFlag.none,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: osmTileUrl,
                userAgentPackageName: appPackageName,
              ),
              MarkerLayer(markers: [
                Marker(
                  point: point,
                  width: 40,
                  height: 40,
                  alignment: Alignment.topCenter,
                  child: const Icon(Icons.location_pin,
                      color: AppColors.navy, size: 36),
                ),
              ]),
              RichAttributionWidget(
                showFlutterMapAttribution: false,
                attributions: [
                  TextSourceAttribution(
                    'OpenStreetMap contributors',
                    onTap: () => launchUrl(
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
