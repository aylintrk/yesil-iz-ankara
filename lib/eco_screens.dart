// "Nereye atarım?", "Sorun bildir" ekranları ve geri dönüşüm noktası detay penceresi.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'device.dart';
import 'location_picker.dart';
import 'recycling.dart';
import 'reports.dart';

const Color _green = Color(0xFF21865B);

/// Resmî bir bağlantıyı telefonun tarayıcısında açar.
Future<void> openOfficialLink(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Bağlantı açılamadı: $url')));
  }
}

/// Resmî haritalar kartı (DOA, belediye kent rehberi)
class OfficialLinksCard extends StatelessWidget {
  const OfficialLinksCard({super.key});

  @override
  Widget build(BuildContext context) => Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: Text('Resmî haritalar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text('En güncel ve eksiksiz liste kurumların kendi sayfalarındadır.', style: TextStyle(fontSize: 12, color: Colors.black54)),
          ),
          for (final l in officialLinks)
            ListTile(
              leading: Icon(l.icon, color: _green),
              title: Text(l.title),
              subtitle: Text(l.subtitle),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => openOfficialLink(context, l.url),
            ),
        ]),
      );
}

// ---------------------------------------------------------------- Nereye atarım?
/// Kullanıcı atık türünü seçer; en yakın uygun noktalar listelenir.
/// Bir noktaya dokunulursa o nokta geri döndürülür (harita oraya gider).
class WasteGuideScreen extends StatefulWidget {
  const WasteGuideScreen({super.key, required this.points, this.position});
  final List<RecyclePoint> points;
  final LatLng? position;

  @override
  State<WasteGuideScreen> createState() => _WasteGuideScreenState();
}

class _WasteGuideScreenState extends State<WasteGuideScreen> {
  WasteType? _selected;
  LatLng? _position;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _position = widget.position;
    if (_position == null) _locate();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final p = await getCurrentPosition();
      if (mounted) setState(() => _position = LatLng(p.latitude, p.longitude));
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
      appBar: AppBar(title: const Text('Bunu nereye atarım?')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Ne atacaksın?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in wasteTypes)
            ChoiceChip(
              avatar: Icon(t.icon, size: 18),
              label: Text(t.label),
              selected: _selected?.id == t.id,
              onSelected: (_) => setState(() => _selected = t),
            ),
        ]),
        const SizedBox(height: 16),
        if (_selected == null)
          const Text('Bir atık türü seç; nasıl ayrıştırılacağını ve sana en yakın uygun noktaları gösterelim.',
              style: TextStyle(color: Colors.black54))
        else ...[
          Card(
            color: _green.withValues(alpha: .08),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(_selected!.icon, color: _green),
                const SizedBox(width: 10),
                Expanded(child: Text(_selected!.advice)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            const Expanded(child: Text('Sana en yakın noktalar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            if (_locating) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            if (!_locating && _position == null) TextButton.icon(onPressed: _locate, icon: const Icon(Icons.my_location), label: const Text('Konumu al')),
          ]),
          const SizedBox(height: 6),
          ..._nearestList(),
        ],
        const SizedBox(height: 20),
        const OfficialLinksCard(),
      ]),
    );
  }

  List<Widget> _nearestList() {
    if (widget.points.isEmpty) {
      return const [
        Text('Haritada henüz geri dönüşüm noktası yok. Ana ekrandaki katman düğmesinden "Noktaları indir"e bas.',
            style: TextStyle(color: Colors.black54)),
      ];
    }
    if (_position == null) {
      return const [Text('Mesafeyi hesaplamak için konum gerekli.', style: TextStyle(color: Colors.black54))];
    }
    final type = _selected!;
    final sure = <(RecyclePoint, double)>[];
    final maybe = <(RecyclePoint, double)>[];
    for (final p in widget.points) {
      final a = p.accepts(type);
      if (a == false) continue;
      final d = metersBetween(_position!, p.point);
      (a == true ? sure : maybe).add((p, d));
    }
    sure.sort((x, y) => x.$2.compareTo(y.$2));
    maybe.sort((x, y) => x.$2.compareTo(y.$2));
    final out = <Widget>[];
    for (final e in sure.take(5)) {
      out.add(_tile(e.$1, e.$2, true));
    }
    if (sure.length < 3) {
      if (maybe.isNotEmpty) {
        out.add(const Padding(
          padding: EdgeInsets.only(top: 10, bottom: 4),
          child: Text('Kabul ettiği atık türü haritada belirtilmemiş noktalar:', style: TextStyle(fontSize: 12, color: Colors.black54)),
        ));
      }
      for (final e in maybe.take(5 - sure.length)) {
        out.add(_tile(e.$1, e.$2, false));
      }
    }
    if (out.isEmpty) {
      out.add(const Text('Bu tür için yakında kayıtlı nokta bulunamadı.', style: TextStyle(color: Colors.black54)));
    }
    return out;
  }

  Widget _tile(RecyclePoint p, double meters, bool sure) => Card(
        child: ListTile(
          leading: CircleAvatar(backgroundColor: p.color, child: Icon(p.icon, color: Colors.white, size: 20)),
          title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${p.kindLabel}${sure ? '' : ' · tür bilgisi yok'}'),
          trailing: Text(formatDistance(meters), style: const TextStyle(fontWeight: FontWeight.w800)),
          onTap: () => Navigator.pop(context, p),
        ),
      );
}

// ---------------------------------------------------------------- Sorun bildir
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.initialLocation, this.initialNote = ''});
  final LatLng? initialLocation;
  final String initialNote;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  String? _category;
  late final TextEditingController _note = TextEditingController(text: widget.initialNote);
  String? _photoPath;
  LatLng? _location;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _location = widget.initialLocation;
    if (_location == null) _locate();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final p = await getCurrentPosition();
      if (mounted) setState(() => _location = LatLng(p.latitude, p.longitude));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _photo(ImageSource source) async {
    try {
      final path = await pickAndStorePhoto(source);
      if (path != null && mounted) setState(() => _photoPath = path);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fotoğraf alınamadı. İzinleri kontrol et.')));
      }
    }
  }

  void _send() {
    if (_category == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bir sorun türü seç.')));
      return;
    }
    if (_location == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Konum gerekli: GPS’i aç veya haritaya uzun basarak bildir.')));
      return;
    }
    Navigator.pop(
      context,
      Report(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        category: _category!,
        lat: _location!.latitude,
        lon: _location!.longitude,
        createdAt: DateTime.now(),
        note: _note.text.trim(),
        photoPath: _photoPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sorun bildir')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Ne oldu?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in reportCategories.entries)
            ChoiceChip(
              avatar: Icon(e.value, size: 18),
              label: Text(e.key),
              selected: _category == e.key,
              onSelected: (_) => setState(() => _category = e.key),
            ),
        ]),
        const SizedBox(height: 18),
        if (_photoPath != null && File(_photoPath!).existsSync())
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(File(_photoPath!), height: 170, fit: BoxFit.cover)),
          ),
        Row(children: [
          Expanded(child: FilledButton.tonalIcon(onPressed: () => _photo(ImageSource.camera), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Fotoğraf çek'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: () => _photo(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: const Text('Galeriden'))),
        ]),
        const SizedBox(height: 14),
        TextField(controller: _note, maxLines: 2, maxLength: 300, decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)', border: OutlineInputBorder())),
        Row(children: [
          Icon(Icons.place_outlined, color: _location == null ? Colors.red : _green),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _locating
                  ? 'Konum alınıyor…'
                  : _location == null
                      ? 'Konum yok'
                      : '${_location!.latitude.toStringAsFixed(5)}, ${_location!.longitude.toStringAsFixed(5)}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ]),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _locating ? null : _locate, icon: const Icon(Icons.my_location), label: const Text('GPS konumum'))),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final p = await pickLocationOnMap(context, initial: _location);
                if (p != null && mounted) setState(() => _location = p);
              },
              icon: const Icon(Icons.map_outlined),
              label: const Text('Haritadan seç'),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _send, icon: const Icon(Icons.send), label: const Padding(padding: EdgeInsets.all(12), child: Text('Bildirimi kaydet'))),
        const SizedBox(height: 8),
        const Text('Bu sürümde bildirimler yalnızca bu telefonda saklanır; belediyeye otomatik gönderilmez.',
            style: TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Nokta detayı
/// Geri dönüşüm noktasına dokununca açılan alt pencere.
/// "Sorun bildir" seçilirse true döner.
Future<bool?> showPointSheet(BuildContext context, RecyclePoint p, {LatLng? position}) {
  final labels = p.materialLabels;
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(backgroundColor: p.color, child: Icon(p.icon, color: Colors.white)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(p.kindLabel, style: const TextStyle(color: Colors.black54)),
            ]),
          ),
          if (position != null) Text(formatDistance(metersBetween(position, p.point)), style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 14),
        const Text('Kabul ettiği atıklar', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (p.kind == 'centre')
          const Text('Atık getirme merkezi: çoğu atık türü kabul edilir.')
        else if (p.kind == 'bottle_return')
          const Text('Depozitolu içecek ambalajları (pet, cam, metal kutu).')
        else if (labels.isEmpty)
          const Text('Haritada belirtilmemiş.', style: TextStyle(color: Colors.black54))
        else
          Wrap(spacing: 6, runSpacing: 6, children: [for (final l in labels) Chip(label: Text(l), visualDensity: VisualDensity.compact)]),
        if (p.note.isNotEmpty) ...[const SizedBox(height: 10), Text(p.note, style: const TextStyle(fontSize: 13))],
        const SizedBox(height: 10),
        const Text('Kaynak: OpenStreetMap katkıcıları (gönüllü verisi, eksik olabilir).', style: TextStyle(fontSize: 11, color: Colors.black45)),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.report_problem_outlined),
            label: const Text('Bu noktayla ilgili sorun bildir'),
          ),
        ),
      ]),
    ),
  );
}

// ---------------------------------------------------------------- Bildirim kartı
class ReportCard extends StatelessWidget {
  const ReportCard({super.key, required this.report, required this.onToggleResolved, required this.onDelete});
  final Report report;
  final VoidCallback onToggleResolved;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = report.photoPath != null && File(report.photoPath!).existsSync();
    final d = report.createdAt;
    final date = '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(10),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: hasPhoto
              ? Image.file(File(report.photoPath!), width: 58, height: 58, fit: BoxFit.cover)
              : Container(
                  width: 58,
                  height: 58,
                  color: Colors.red.withValues(alpha: .08),
                  child: Icon(reportCategories[report.category] ?? Icons.report, color: Colors.red.shade700),
                ),
        ),
        title: Text(report.category, style: TextStyle(fontWeight: FontWeight.w700, decoration: report.resolved ? TextDecoration.lineThrough : null)),
        subtitle: Text([date, if (report.note.isNotEmpty) report.note].join('\n'), maxLines: 3),
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'resolve') {
              onToggleResolved();
            } else {
              onDelete();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'resolve', child: Text(report.resolved ? 'Çözülmedi olarak işaretle' : 'Çözüldü olarak işaretle')),
            const PopupMenuItem(value: 'delete', child: Text('Sil')),
          ],
        ),
      ),
    );
  }
}
