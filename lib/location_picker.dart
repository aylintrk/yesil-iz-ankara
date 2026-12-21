// Haritadan konum seçme ekranı: harita kaydırılır, ortadaki iğnenin altındaki nokta seçilir.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'device.dart';

const LatLng _ankara = LatLng(39.9208, 32.8541);

/// Kullanım: final p = await pickLocationOnMap(context, initial: mevcutKonum);
Future<LatLng?> pickLocationOnMap(BuildContext context, {LatLng? initial}) =>
    Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: initial)));

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key, this.initial});
  final LatLng? initial;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final MapController _map = MapController();
  late LatLng _center = widget.initial ?? _ankara;
  bool _locating = false;

  Future<void> _goToMe() async {
    setState(() => _locating = true);
    try {
      final p = await getCurrentPosition();
      final me = LatLng(p.latitude, p.longitude);
      _map.move(me, 17);
      if (mounted) setState(() => _center = me);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Haritadan konum seç')),
      body: Stack(children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _center,
            initialZoom: widget.initial == null ? 13 : 17,
            onPositionChanged: (camera, _) => setState(() => _center = camera.center),
            onTap: (_, p) => _map.move(p, _map.camera.zoom),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'org.yesilizankara.app',
            ),
          ],
        ),
        // Ortadaki iğne: ucu tam merkezde dursun diye yukarı kaydırılır.
        const IgnorePointer(
          child: Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 44),
              child: Icon(Icons.location_on, size: 48, color: Color(0xFFC62828)),
            ),
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Material(
            elevation: 3,
            borderRadius: BorderRadius.circular(12),
            color: Colors.white,
            child: const Padding(
              padding: EdgeInsets.all(10),
              child: Text('Haritayı kaydırarak iğneyi yerin üstüne getir veya istediğin yere dokun.', style: TextStyle(fontSize: 13)),
            ),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 16,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: Alignment.centerRight,
              child: FloatingActionButton.small(
                heroTag: 'picker_me',
                onPressed: _locating ? null : _goToMe,
                child: _locating
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${_center.latitude.toStringAsFixed(5)}, ${_center.longitude.toStringAsFixed(5)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.white, blurRadius: 6)]),
            ),
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, _center),
              icon: const Icon(Icons.check),
              label: const Padding(padding: EdgeInsets.all(12), child: Text('Bu konumu seç')),
            ),
          ]),
        ),
        const Positioned(
          right: 6,
          bottom: 150,
          child: Text('© OpenStreetMap katkıcıları', style: TextStyle(fontSize: 9, backgroundColor: Colors.white70)),
        ),
      ]),
    );
  }
}
