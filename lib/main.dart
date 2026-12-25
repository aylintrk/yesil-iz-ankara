import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import 'criteria.dart';
import 'device.dart';
import 'package:app_links/app_links.dart';

import 'bin_screen.dart';
import 'community.dart';
import 'eco_screens.dart';
import 'location_picker.dart';
import 'place_screen.dart';
import 'qr.dart';
import 'recycling.dart';
import 'reports.dart';
import 'models.dart';
import 'storage.dart';

const Color brandGreen = Color(0xFF21865B);
const LatLng ankaraCenter = LatLng(39.9255, 32.8663);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Community.instance.init();
  runApp(const YesilIzApp());
}

class YesilIzApp extends StatelessWidget {
  const YesilIzApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yeşil İz Ankara',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: brandGreen),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F9F7),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F9F7),
          foregroundColor: Color(0xFF173D2B),
          centerTitle: false,
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final MapController _map = MapController();
  List<CityObject> _objects = [];
  List<Report> _reports = [];
  List<RecyclePoint> _points = [];
  DateTime? _pointsFetchedAt;
  bool _fetchingPoints = false;
  LatLng? _position;
  int _tab = 0;
  bool _loading = true;
  bool _showObjects = true;
  bool _showPoints = true;
  bool _showReports = true;

  // firebase
  List<Place> _places = [];
  Map<String, List<Review>> _reviewsByPlace = {};
  List<SharedReport> _sharedReports = [];
  List<Bin> _bins = [];
  List<BinReport> _binReports = [];
  final List<StreamSubscription<dynamic>> _subs = [];

  @override
  void initState() {
    super.initState();
    _load();
    _listenCommunity();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _listenCommunity() {
    final c = Community.instance;
    if (!c.ready) return;
    _subs.add(c.places().listen((v) => setState(() => _places = v), onError: (_) {}));
    _subs.add(c.allReviews().listen((v) {
      final m = <String, List<Review>>{};
      for (final r in v) {
        m.putIfAbsent(r.placeId, () => []).add(r);
      }
      setState(() => _reviewsByPlace = m);
    }, onError: (_) {}));
    _subs.add(c.reports().listen((v) => setState(() => _sharedReports = v), onError: (_) {}));
    _subs.add(c.bins().listen((v) => setState(() => _bins = v), onError: (_) {}));
    _subs.add(c.recentBinReports().listen((v) => setState(() => _binReports = v), onError: (_) {}));
    _listenLinks();
    if (c.nickname.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) askNickname(context);
      });
    }
  }

  Map<String, PlaceSummary> get _summaries => {for (final p in _places) p.id: summarize(_reviewsByPlace[p.id] ?? const [])};

  Future<void> _openPlace(Place p, {bool viaQr = false}) => Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => PlaceScreen(
          place: p,
          viaQr: viaQr,
          openDetailedEvaluation: (o) => Navigator.of(context).push<CityObject>(MaterialPageRoute(builder: (_) => EvaluationScreen(object: o))),
        ),
      ));

  // ---- qr

  // telefonun kendi kamerasiyla okutulan yesiliz:// linkleri uygulamayi acar
  void _listenLinks() {
    try {
      final links = AppLinks();
      links.getInitialLink().then((u) {
        final t = QrTarget.parse(u?.toString());
        if (t != null) WidgetsBinding.instance.addPostFrameCallback((_) => _handleQr(t));
      }).catchError((_) {});
      _subs.add(links.uriLinkStream.listen((u) {
        final t = QrTarget.parse(u.toString());
        if (t != null) _handleQr(t);
      }, onError: (_) {}));
    } catch (_) {}
  }

  Future<void> _scanQr() async {
    final t = await Navigator.of(context).push<QrTarget>(MaterialPageRoute(builder: (_) => const QrScanScreen()));
    if (t != null && mounted) await _handleQr(t);
  }

  Future<void> _handleQr(QrTarget t) async {
    if (!mounted) return;
    if (t.isBin) {
      BinInfo? info;
      var canRegister = false;
      for (final b in _bins) {
        if (b.id == t.id) info = BinInfo(id: b.id, name: b.name, kind: b.kind, lat: b.lat, lon: b.lon);
      }
      for (final p in _points) {
        if (info == null && p.id == t.id) info = BinInfo(id: p.id, name: p.name, kind: 'karma', lat: p.lat, lon: p.lon);
      }
      if (info == null && Community.instance.ready) {
        try {
          final b = await Community.instance.getBin(t.id);
          if (b != null) info = BinInfo(id: b.id, name: b.name, kind: b.kind, lat: b.lat, lon: b.lon);
        } catch (_) {}
      }
      if (info == null) {
        info = BinInfo(id: t.id, name: t.name.isEmpty ? 'Geri dönüşüm kutusu' : t.name, kind: t.kind.isEmpty ? 'karma' : t.kind);
        canRegister = Community.instance.ready;
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => BinScreen(bin: info!, canRegister: canRegister)));
      return;
    }
    // mekan
    Place? place;
    for (final p in _places) {
      if (p.id == t.id) place = p;
    }
    if (place == null && Community.instance.ready) {
      try {
        place = await Community.instance.getPlace(t.id);
      } catch (_) {}
    }
    if (place == null) {
      place = await _registerPlaceFromQr(t);
      if (place == null) return;
    }
    if (mounted) await _openPlace(place, viaQr: true);
  }

  /// basili qr'daki mekan henuz kayitli degilse, mekandaki kisinin konumuyla kaydeder
  Future<Place?> _registerPlaceFromQr(QrTarget t) async {
    if (!Community.instance.ready) {
      _snack('Bu mekân için internet bağlantısı gerekli.');
      return null;
    }
    final name = t.name.isEmpty ? 'Mekân' : t.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name),
        content: const Text('Bu mekân henüz haritada yok. Şu an mekândaysan konumunla kaydedelim mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (ok != true) return null;
    try {
      final pos = await getCurrentPosition();
      await Community.instance.publishPlace(id: t.id, name: name, type: 'business', lat: pos.latitude, lon: pos.longitude);
      return Place(id: t.id, name: name, type: 'business', lat: pos.latitude, lon: pos.longitude, createdBy: Community.instance.uid ?? '');
    } catch (e) {
      _snack('Kaydedilemedi: ${e.toString().replaceFirst('Exception: ', '')}');
      return null;
    }
  }

  Map<String, BinStatus> get _binStatuses {
    final byBin = <String, List<BinReport>>{};
    for (final r in _binReports) {
      byBin.putIfAbsent(r.binId, () => []).add(r);
    }
    return {for (final e in byBin.entries) e.key: binStatus(e.value)};
  }

  Future<void> _openBin(Bin b) => Navigator.of(context)
      .push<void>(MaterialPageRoute(builder: (_) => BinScreen(bin: BinInfo(id: b.id, name: b.name, kind: b.kind, lat: b.lat, lon: b.lon))));

  Future<void> _openQrLabels() => Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => QrLabelsScreen(bins: _bins, places: _places, onAddBin: _addDemoBin),
      ));

  /// demo kutu: ad + tur + haritadan konum
  Future<void> _addDemoBin(BuildContext ctx) async {
    if (!Community.instance.ready) {
      _snack('Kutu eklemek için internet bağlantısı gerekli.');
      return;
    }
    final name = TextEditingController();
    var kind = 'cam';
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dctx) => StatefulBuilder(
        builder: (dctx, setD) => AlertDialog(
          title: const Text('Demo kutu ekle'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 80, decoration: const InputDecoration(labelText: 'Kutunun adı', hintText: 'Örn. Okul bahçesi cam kumbarası')),
            DropdownButton<String>(
              value: kind,
              isExpanded: true,
              items: [for (final e in binKinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value.label))],
              onChanged: (v) => setD(() => kind = v ?? kind),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dctx, true), child: const Text('Konumu seç')),
          ],
        ),
      ),
    );
    if (ok != true || !ctx.mounted) return;
    final at = await pickLocationOnMap(ctx, initial: _position);
    if (at == null) return;
    final id = 'kutu-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final title = name.text.trim().isEmpty ? binKindOf(kind).label : name.text.trim();
    try {
      await Community.instance.addBin(id: id, name: title, kind: kind, lat: at.latitude, lon: at.longitude);
      if (!ctx.mounted) return;
      Navigator.of(ctx).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => QrLabelScreen(target: QrTarget(type: 'kutu', id: id, name: title, kind: kind), title: title, subtitle: binKindOf(kind).label),
      ));
    } catch (e) {
      _snack('Kutu eklenemedi: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _share(CityObject o, {String comment = ''}) async {
    final c = Community.instance;
    if (!c.ready) return;
    try {
      await c.publishPlace(id: o.id, name: o.name, type: o.type, lat: o.latitude, lon: o.longitude, description: o.description);
      if (o.score != null) {
        await c.saveReview(placeId: o.id, score: o.score!, mode: 'detailed', comment: comment, answers: o.answers);
      }
    } catch (e) {
      _snack('Telefona kaydedildi ama paylaşılamadı (internet?).');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _load() async {
    final values = await LocalStore.loadObjects();
    final reports = await ReportStore.load();
    final cached = await RecycleStore.loadCached();
    if (!mounted) return;
    setState(() {
      _objects = values;
      _reports = reports;
      _points = cached.points;
      _pointsFetchedAt = cached.fetchedAt;
      _loading = false;
    });
    // 7 günden eskiyse güncelle
    final old = cached.fetchedAt == null || DateTime.now().difference(cached.fetchedAt!).inDays >= 7;
    if (old) _refreshPoints(silent: cached.points.isNotEmpty);
  }

  Future<void> _refreshPoints({bool silent = false}) async {
    if (_fetchingPoints) return;
    setState(() => _fetchingPoints = true);
    try {
      final pts = await RecycleStore.refresh();
      if (!mounted) return;
      setState(() {
        _points = pts;
        _pointsFetchedAt = DateTime.now();
      });
      if (!silent) _snack('${pts.length} geri dönüşüm / atık noktası yüklendi.');
    } catch (e) {
      if (!silent) _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _fetchingPoints = false);
    }
  }

  Future<void> _saveObject(CityObject object) async {
    final index = _objects.indexWhere((item) => item.id == object.id);
    final updated = [..._objects];
    if (index >= 0) {
      updated[index] = object;
    } else {
      updated.insert(0, object);
    }
    await LocalStore.saveObjects(updated);
    if (!mounted) return;
    setState(() => _objects = updated);
  }

  Future<void> _deleteObject(String id) async {
    final updated = _objects.where((o) => o.id != id).toList();
    await LocalStore.saveObjects(updated);
    if (!mounted) return;
    setState(() => _objects = updated);
    _snack('Kayıt silindi.');
  }

  Future<void> _addFlow({LatLng? at}) async {
    final object = await Navigator.of(context).push<CityObject>(
      MaterialPageRoute(builder: (_) => AddObjectScreen(initialLocation: at)),
    );
    if (object == null || !mounted) return;
    final evaluated = await Navigator.of(context).push<CityObject>(
      MaterialPageRoute(builder: (_) => EvaluationScreen(object: object)),
    );
    final saved = evaluated ?? object;
    await _saveObject(saved);
    if (Community.instance.ready && mounted) {
      if (Community.instance.nickname.isEmpty) await askNickname(context);
      if (!mounted) return;
      final comment = saved.score == null ? '' : (await askComment(context) ?? '');
      await _share(saved, comment: comment);
      _snack('Kaydedildi ve herkesle paylaşıldı.');
    } else {
      _snack('Nesne cihazınıza kaydedildi.');
    }
  }

  Future<void> _openDetail(CityObject object) async {
    final updated = await Navigator.of(context).push<CityObject>(
      MaterialPageRoute(builder: (_) => ObjectDetailScreen(object: object, onDelete: () => _deleteObject(object.id))),
    );
    if (updated != null) await _saveObject(updated);
  }

  Future<void> _reportFlow({LatLng? at, String note = ''}) async {
    final report = await Navigator.of(context).push<Report>(
      MaterialPageRoute(builder: (_) => ReportScreen(initialLocation: at, initialNote: note)),
    );
    if (report == null) return;
    final updated = [report, ..._reports];
    await ReportStore.save(updated);
    if (!mounted) return;
    setState(() => _reports = updated);
    var shared = false;
    if (Community.instance.ready) {
      try {
        await Community.instance.addReport(
          id: report.id,
          category: report.category,
          lat: report.lat,
          lon: report.lon,
          note: report.note,
          hasPhoto: report.photoPath != null,
        );
        shared = true;
      } catch (_) {}
    }
    _snack(shared ? 'Bildirimin herkesle paylaşıldı. Teşekkürler!' : 'Bildirimin telefona kaydedildi.');
  }

  Future<void> _updateReports(List<Report> updated) async {
    await ReportStore.save(updated);
    if (!mounted) return;
    setState(() => _reports = updated);
  }

  void _toggleReport(Report r) {
    _updateReports([for (final x in _reports) x.id == r.id ? x.copyWith(resolved: !x.resolved) : x]);
    if (Community.instance.ready && _sharedReports.any((x) => x.id == r.id)) {
      Community.instance.setReportResolved(r.id, !r.resolved).catchError((_) {});
    }
  }

  void _deleteReport(Report r) {
    _updateReports(_reports.where((x) => x.id != r.id).toList());
    if (Community.instance.ready && _sharedReports.any((x) => x.id == r.id)) {
      Community.instance.deleteReport(r.id).catchError((_) {});
    }
  }

  void _showSharedReport(SharedReport r) {
    final d = r.createdAt;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(reportCategories[r.category] ?? Icons.report, color: r.resolved ? Colors.grey : Colors.red.shade700),
            const SizedBox(width: 10),
            Expanded(child: Text(r.category, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (r.resolved) const Chip(label: Text('Çözüldü')),
          ]),
          const SizedBox(height: 8),
          Text('Bildiren: ${r.authorName}${d == null ? '' : ' · ${d.day}.${d.month}.${d.year}'}', style: const TextStyle(color: Colors.black54)),
          if (r.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(r.note)),
        ]),
      ),
    );
  }

  void _showReport(Report r) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        child: ReportCard(
          report: r,
          onToggleResolved: () {
            Navigator.pop(ctx);
            _toggleReport(r);
          },
          onDelete: () {
            Navigator.pop(ctx);
            _deleteReport(r);
          },
        ),
      ),
    );
  }

  void _goTo(LatLng p, {double zoom = 17}) {
    setState(() => _tab = 0);
    _map.move(p, zoom);
  }

  Future<void> _refreshLocation() async {
    try {
      final position = await getCurrentPosition();
      if (!mounted) return;
      final p = LatLng(position.latitude, position.longitude);
      setState(() => _position = p);
      _goTo(p, zoom: 15);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _openPoint(RecyclePoint p) async {
    final report = await showPointSheet(context, p, position: _position);
    if (!mounted) return;
    if (report == true) await _reportFlow(at: p.point, note: '${p.kindLabel}: ${p.name}');
  }

  Future<void> _openGuide() async {
    final p = await Navigator.of(context).push<RecyclePoint>(
      MaterialPageRoute(builder: (_) => WasteGuideScreen(points: _points, position: _position)),
    );
    if (p != null && mounted) {
      _goTo(p.point);
      await _openPoint(p);
    }
  }

  void _onLongPress(LatLng at) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${at.latitude.toStringAsFixed(5)}, ${at.longitude.toStringAsFixed(5)}', style: const TextStyle(color: Colors.black54)),
          ListTile(
            leading: const Icon(Icons.report_problem_outlined, color: Colors.red),
            title: const Text('Buraya sorun bildir'),
            onTap: () {
              Navigator.pop(ctx);
              _reportFlow(at: at);
            },
          ),
          ListTile(
            leading: const Icon(Icons.eco_outlined, color: brandGreen),
            title: const Text('Buradaki yeri değerlendir'),
            onTap: () {
              Navigator.pop(ctx);
              _addFlow(at: at);
            },
          ),
        ]),
      ),
    );
  }

  void _openLayers() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void toggle(void Function() f) {
            setState(f);
            setSheet(() {});
          }

          final fetched = _pointsFetchedAt;
          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Harita katmanları', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              SwitchListTile(
                secondary: const Icon(Icons.recycling, color: Color(0xFF2E7D32)),
                title: Text('Geri dönüşüm noktaları (${_points.length})'),
                value: _showPoints,
                onChanged: (v) => toggle(() => _showPoints = v),
              ),
              SwitchListTile(
                secondary: Icon(Icons.report_problem_outlined, color: Colors.red.shade700),
                title: Text('Sorun bildirimleri (${_reports.length})'),
                value: _showReports,
                onChanged: (v) => toggle(() => _showReports = v),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.eco_outlined, color: brandGreen),
                title: Text('Değerlendirmeler (${_objects.length})'),
                value: _showObjects,
                onChanged: (v) => toggle(() => _showObjects = v),
              ),
              ListTile(
                leading: _fetchingPoints
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cloud_download_outlined),
                title: const Text('Geri dönüşüm noktalarını indir / güncelle'),
                subtitle: Text(fetched == null
                    ? 'Henüz indirilmedi · kaynak: OpenStreetMap'
                    : 'Son güncelleme: ${fetched.day}.${fetched.month}.${fetched.year} · kaynak: OpenStreetMap'),
                onTap: _fetchingPoints
                    ? null
                    : () async {
                        setSheet(() {});
                        await _refreshPoints();
                        setSheet(() {});
                      },
              ),
            ]),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Yeşil İz Ankara', 'Kayıtlarım', 'Şehir özeti', 'Profil'];
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titles[_tab], style: const TextStyle(fontWeight: FontWeight.w800)),
          if (_tab == 0)
            const Text('Atığını doğru yere at, sorunu bildir, yerleri değerlendir',
                style: TextStyle(fontSize: 11, color: Colors.black54)),
        ]),
        actions: [
          if (_tab == 0)
            IconButton(tooltip: 'Katmanlar', onPressed: _openLayers, icon: const Icon(Icons.layers_outlined)),
          IconButton(tooltip: 'QR okut', onPressed: _scanQr, icon: const Icon(Icons.qr_code_scanner)),
          IconButton(tooltip: 'Konumumu bul', onPressed: _refreshLocation, icon: const Icon(Icons.my_location)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tab,
              children: [
                ExploreMapPage(
                  mapController: _map,
                  objects: _showObjects ? _objects.where((o) => !_places.any((p) => p.id == o.id)).toList() : const [],
                  places: _showObjects ? _places : const [],
                  summaries: _summaries,
                  onPlaceTap: _openPlace,
                  sharedReports: _showReports
                      ? _sharedReports.where((x) => !_reports.any((r) => r.id == x.id)).toList()
                      : const [],
                  onSharedReportTap: _showSharedReport,
                  bins: _showPoints ? _bins : const [],
                  binStatuses: _binStatuses,
                  onBinTap: _openBin,
                  points: _showPoints ? _points : const [],
                  reports: _showReports ? _reports : const [],
                  position: _position,
                  fetchingPoints: _fetchingPoints,
                  onObjectTap: _openDetail,
                  onPointTap: _openPoint,
                  onReportTap: _showReport,
                  onLongPress: _onLongPress,
                  onGuide: _openGuide,
                  onReport: () => _reportFlow(at: null),
                  onEvaluate: () => _addFlow(),
                ),
                RecordsPage(
                  objects: _objects,
                  reports: _reports,
                  onTap: _openDetail,
                  onToggleReport: _toggleReport,
                  onDeleteReport: _deleteReport,
                ),
                StatisticsPage(objects: _objects, reportCount: _reports.length, pointCount: _points.length),
                ProfilePage(
                  objects: _objects,
                  onEditNickname: () async {
                    await askNickname(context);
                    if (mounted) setState(() {});
                  },
                  onOpenQrLabels: _openQrLabels,
                ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Harita'),
          NavigationDestination(icon: Icon(Icons.list_alt_outlined), selectedIcon: Icon(Icons.list_alt), label: 'Kayıtlar'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: 'İstatistik'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}

class ExploreMapPage extends StatelessWidget {
  const ExploreMapPage({
    super.key,
    required this.mapController,
    required this.objects,
    this.places = const [],
    this.summaries = const {},
    this.onPlaceTap,
    this.sharedReports = const [],
    this.onSharedReportTap,
    this.bins = const [],
    this.binStatuses = const {},
    this.onBinTap,
    required this.points,
    required this.reports,
    required this.position,
    required this.fetchingPoints,
    required this.onObjectTap,
    required this.onPointTap,
    required this.onReportTap,
    required this.onLongPress,
    required this.onGuide,
    required this.onReport,
    required this.onEvaluate,
  });

  final MapController mapController;
  final List<CityObject> objects;
  final List<Place> places;
  final Map<String, PlaceSummary> summaries;
  final ValueChanged<Place>? onPlaceTap;
  final List<SharedReport> sharedReports;
  final ValueChanged<SharedReport>? onSharedReportTap;
  final List<Bin> bins;
  final Map<String, BinStatus> binStatuses;
  final ValueChanged<Bin>? onBinTap;
  final List<RecyclePoint> points;
  final List<Report> reports;
  final LatLng? position;
  final bool fetchingPoints;
  final ValueChanged<CityObject> onObjectTap;
  final ValueChanged<RecyclePoint> onPointTap;
  final ValueChanged<Report> onReportTap;
  final ValueChanged<LatLng> onLongPress;
  final VoidCallback onGuide;
  final VoidCallback onReport;
  final VoidCallback onEvaluate;

  Widget _dot({required Color color, required IconData icon, double size = 16, double pad = 5}) => Container(
        padding: EdgeInsets.all(pad),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
        ),
        child: Icon(icon, color: Colors.white, size: size),
      );

  @override
  Widget build(BuildContext context) {
    final binMarkers = [
      for (final b in bins)
        Marker(
          point: LatLng(b.lat, b.lon),
          width: 34,
          height: 34,
          child: GestureDetector(
            onTap: () => onBinTap?.call(b),
            child: _dot(
              color: [const Color(0xFF2E7D32), const Color(0xFFF9A825), const Color(0xFFC62828)][binStatuses[b.id]?.level ?? 0],
              icon: binKindOf(b.kind).icon,
              size: 16,
            ),
          ),
        ),
    ];
    final pointMarkers = [
      for (final p in points)
        Marker(
          point: p.point,
          width: 30,
          height: 30,
          child: GestureDetector(onTap: () => onPointTap(p), child: _dot(color: p.color, icon: p.icon, size: 14, pad: 4)),
        ),
    ];
    final reportMarkers = [
      for (final r in reports)
        Marker(
          point: LatLng(r.lat, r.lon),
          width: 34,
          height: 34,
          child: GestureDetector(
            onTap: () => onReportTap(r),
            child: _dot(color: r.resolved ? Colors.grey : Colors.red.shade700, icon: r.resolved ? Icons.check : Icons.priority_high, size: 16),
          ),
        ),
    ];
    final sharedReportMarkers = [
      for (final r in sharedReports)
        Marker(
          point: LatLng(r.lat, r.lon),
          width: 30,
          height: 30,
          child: GestureDetector(
            onTap: () => onSharedReportTap?.call(r),
            child: _dot(color: r.resolved ? Colors.grey : Colors.deepOrange, icon: r.resolved ? Icons.check : Icons.priority_high, size: 14, pad: 4),
          ),
        ),
    ];
    final placeMarkers = [
      for (final p in places)
        Marker(
          point: LatLng(p.lat, p.lon),
          width: 52,
          height: 56,
          child: GestureDetector(
            onTap: () => onPlaceTap?.call(p),
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
              Column(mainAxisSize: MainAxisSize.min, children: [
                _dot(color: scoreTone(summaries[p.id]?.average), icon: typeIcon(p.type), size: 18, pad: 7),
                const Icon(Icons.arrow_drop_down, color: brandGreen, size: 18),
              ]),
              if ((summaries[p.id]?.star ?? false) || p.certified)
                Positioned(right: 0, top: -4, child: Text(p.certified ? '📜' : '🌟', style: const TextStyle(fontSize: 16))),
            ]),
          ),
        ),
    ];
    final objectMarkers = [
      for (final object in objects)
        Marker(
          point: LatLng(object.latitude, object.longitude),
          width: 48,
          height: 52,
          child: GestureDetector(
            onTap: () => onObjectTap(object),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _dot(color: scoreColor(object.score), icon: typeIcon(object.type), size: 18, pad: 7),
              const Icon(Icons.arrow_drop_down, color: brandGreen, size: 18),
            ]),
          ),
        ),
    ];

    return Stack(children: [
      FlutterMap(
        mapController: mapController,
        options: MapOptions(
          initialCenter: position ?? ankaraCenter,
          initialZoom: 12,
          onLongPress: (_, latLng) => onLongPress(latLng),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'org.yesilizankara.app',
          ),
          MarkerLayer(markers: pointMarkers),
          MarkerLayer(markers: binMarkers),
          MarkerLayer(markers: sharedReportMarkers),
          MarkerLayer(markers: reportMarkers),
          MarkerLayer(markers: objectMarkers),
          MarkerLayer(markers: placeMarkers),
          if (position != null)
            MarkerLayer(markers: [
              Marker(
                point: position!,
                width: 22,
                height: 22,
                child: Container(
                  decoration: BoxDecoration(color: Colors.blue, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                ),
              ),
            ]),
        ],
      ),
      Positioned(
        left: 12,
        top: 12,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .94), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (fetchingPoints) ...[
              const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 8),
              const Text('Noktalar yükleniyor…', style: TextStyle(fontSize: 12)),
            ] else
              Text('♻️ ${points.length}   ⚠️ ${reports.length + sharedReports.length}   🌱 ${objects.length + places.length}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          ]),
        ),
      ),
      const Positioned(
        left: 12,
        top: 52,
        child: Text('İpucu: haritaya uzun bas → orayı bildir/değerlendir', style: TextStyle(fontSize: 10, color: Colors.black54)),
      ),
      const Positioned(
        right: 6,
        bottom: 84,
        child: DecoratedBox(
          decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.all(Radius.circular(4))),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Text('© OpenStreetMap katkıcıları', style: TextStyle(fontSize: 9)),
          ),
        ),
      ),
      Positioned(
        left: 10,
        right: 10,
        bottom: 12,
        child: Row(children: [
          Expanded(child: _ActionButton(icon: Icons.recycling, label: 'Nereye\natarım?', color: const Color(0xFF2E7D32), onTap: onGuide)),
          const SizedBox(width: 8),
          Expanded(child: _ActionButton(icon: Icons.report_problem_outlined, label: 'Sorun\nbildir', color: Colors.red.shade700, onTap: onReport)),
          const SizedBox(width: 8),
          Expanded(child: _ActionButton(icon: Icons.eco_outlined, label: 'Yeri\ndeğerlendir', color: brandGreen, onTap: onEvaluate)),
        ]),
      ),
    ]);
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        elevation: 4,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 6),
              Flexible(
                child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12, height: 1.1)),
              ),
            ]),
          ),
        ),
      );
}

class RecordsPage extends StatelessWidget {
  const RecordsPage({
    super.key,
    required this.objects,
    required this.reports,
    required this.onTap,
    required this.onToggleReport,
    required this.onDeleteReport,
  });
  final List<CityObject> objects;
  final List<Report> reports;
  final ValueChanged<CityObject> onTap;
  final ValueChanged<Report> onToggleReport;
  final ValueChanged<Report> onDeleteReport;

  @override
  Widget build(BuildContext context) {
    if (objects.isEmpty && reports.isEmpty) {
      return const EmptyState(
          icon: Icons.inventory_2_outlined, title: 'Henüz kayıt yok', message: 'Haritadaki butonlarla bir sorun bildir veya bir yeri değerlendir.');
    }
    const header = TextStyle(fontSize: 16, fontWeight: FontWeight.w800);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Sorun bildirimlerim (${reports.length})', style: header),
      const SizedBox(height: 6),
      if (reports.isEmpty) const Text('Henüz bildirim yok.', style: TextStyle(color: Colors.black54)),
      for (final r in reports)
        ReportCard(report: r, onToggleResolved: () => onToggleReport(r), onDelete: () => onDeleteReport(r)),
      const SizedBox(height: 18),
      Text('Değerlendirmelerim (${objects.length})', style: header),
      const SizedBox(height: 6),
      if (objects.isEmpty) const Text('Henüz değerlendirme yok.', style: TextStyle(color: Colors.black54)),
      for (final o in objects)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: ObjectCard(object: o, onTap: () => onTap(o))),
    ]);
  }
}

class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key, required this.objects, this.reportCount = 0, this.pointCount = 0});
  final List<CityObject> objects;
  final int reportCount;
  final int pointCount;

  @override
  Widget build(BuildContext context) {
    final scored = objects.where((o) => o.score != null).toList();
    final average = scored.isEmpty ? 0.0 : scored.map((o) => o.score!).reduce((a, b) => a + b) / scored.length;
    final counts = <String, int>{};
    for (final item in objects) {
      counts[item.type] = (counts[item.type] ?? 0) + 1;
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Ankara katkı özeti', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Bu ekrandaki sayılar yalnızca bu telefona kaydedilen kayıtları gösterir.', style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: StatCard(label: 'Toplam nesne', value: '${objects.length}', icon: Icons.location_city_outlined)),
        const SizedBox(width: 10),
        Expanded(child: StatCard(label: 'Puanlanan', value: '${scored.length}', icon: Icons.fact_check_outlined)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: StatCard(label: 'Sorun bildirimi', value: '$reportCount', icon: Icons.report_problem_outlined)),
        const SizedBox(width: 10),
        Expanded(child: StatCard(label: 'Geri dönüşüm noktası', value: '$pointCount', icon: Icons.recycling)),
      ]),
      const SizedBox(height: 10),
      StatCard(label: 'Ortalama öz değerlendirme', value: scored.isEmpty ? '—' : '${average.toStringAsFixed(1)}/100', icon: Icons.eco_outlined),
      const SizedBox(height: 20),
      const Text('Nesne türlerine göre', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      const SizedBox(height: 8),
      ...objectTypeNames.entries.map((entry) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(typeIcon(entry.key), color: brandGreen),
              const SizedBox(width: 10),
              Expanded(child: Text(entry.value)),
              Text('${counts[entry.key] ?? 0}', style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
          )),
    ]);
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.objects, this.onEditNickname, this.onOpenQrLabels});
  final List<CityObject> objects;
  final VoidCallback? onEditNickname;
  final VoidCallback? onOpenQrLabels;

  @override
  Widget build(BuildContext context) {
    final answered = objects.where((o) => o.score != null).length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      CircleAvatar(radius: 38, backgroundColor: brandGreen.withValues(alpha: .12), child: const Icon(Icons.eco, size: 42, color: brandGreen)),
      const SizedBox(height: 12),
      Center(
        child: Text(Community.instance.nickname.isEmpty ? 'Yeşil İz gönüllüsü' : Community.instance.nickname,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
      ),
      Center(
        child: Text(Community.instance.ready ? 'Topluluğa bağlı · yorumların herkese görünür' : 'Çevrimdışı · veriler bu telefonda',
            style: const TextStyle(color: Colors.black54)),
      ),
      if (onEditNickname != null)
        Center(child: TextButton.icon(onPressed: onEditNickname, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Takma adı değiştir'))),
      const SizedBox(height: 20),
      if (Community.instance.ready)
        StreamBuilder<int>(
          stream: Community.instance.myGreenPoints(),
          builder: (context, snap) => StatCard(label: 'Yeşil puanın', value: '${snap.data ?? 0}', icon: Icons.eco),
        ),
      if (Community.instance.ready) const SizedBox(height: 8),
      if (onOpenQrLabels != null)
        Card(
          child: ListTile(
            leading: const Icon(Icons.qr_code_2, color: brandGreen),
            title: const Text('QR etiketleri'),
            subtitle: const Text('Kutular ve mekânlar için QR göster, demo kutu ekle'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenQrLabels,
          ),
        ),
      const SizedBox(height: 8),
      StatCard(label: 'Eklediğiniz nesneler', value: '${objects.length}', icon: Icons.add_location_alt_outlined),
      const SizedBox(height: 8),
      StatCard(label: 'Değerlendirmesi tamamlanan', value: '$answered', icon: Icons.verified_outlined),
      const SizedBox(height: 20),
      const ListTile(leading: Icon(Icons.shield_outlined), title: Text('Gizlilik'), subtitle: Text('Konum yalnızca siz istediğinizde alınır. Paylaştığınız değerlendirme, yorum ve bildirimler takma adınızla herkese görünür; fotoğraflar telefonda kalır, paylaşılmaz.')),
      const ListTile(leading: Icon(Icons.info_outline), title: Text('Prototip hakkında'), subtitle: Text('Puanlar kullanıcı öz değerlendirmesidir; resmî sertifika veya uzman onayı anlamına gelmez.')),
    ]);
  }
}

class AddObjectScreen extends StatefulWidget {
  const AddObjectScreen({super.key, this.initialLocation});
  final LatLng? initialLocation;
  @override
  State<AddObjectScreen> createState() => _AddObjectScreenState();
}

class _AddObjectScreenState extends State<AddObjectScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  String _type = 'building';
  String? _photoPath;
  bool _gettingLocation = false;

  @override
  void initState() {
    super.initState();
    final at = widget.initialLocation;
    if (at != null) {
      _lat.text = at.latitude.toStringAsFixed(6);
      _lon.text = at.longitude.toStringAsFixed(6);
    }
  }

  Future<void> _pickOnMap() async {
    final lat = double.tryParse(_lat.text.replaceAll(',', '.'));
    final lon = double.tryParse(_lon.text.replaceAll(',', '.'));
    final picked = await pickLocationOnMap(context, initial: lat != null && lon != null ? LatLng(lat, lon) : null);
    if (picked == null || !mounted) return;
    setState(() {
      _lat.text = picked.latitude.toStringAsFixed(6);
      _lon.text = picked.longitude.toStringAsFixed(6);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _lat.dispose();
    _lon.dispose();
    super.dispose();
  }

  Future<void> _getLocation() async {
    setState(() => _gettingLocation = true);
    try {
      final p = await getCurrentPosition();
      _lat.text = p.latitude.toStringAsFixed(6);
      _lon.text = p.longitude.toStringAsFixed(6);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _gettingLocation = false);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final path = await pickAndStorePhoto(source);
      if (path != null && mounted) setState(() => _photoPath = path);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fotoğraf seçilemedi. İzinleri kontrol edin.')));
    }
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    final lat = double.tryParse(_lat.text.trim());
    final lon = double.tryParse(_lon.text.trim());
    if (lat == null || lon == null || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Geçerli enlem ve boylam girin veya GPS kullanın.')));
      return;
    }
    Navigator.pop(context, CityObject(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: _name.text.trim(),
      type: _type,
      latitude: lat,
      longitude: lon,
      description: _description.text.trim(),
      photoPath: _photoPath,
      createdAt: DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yeni nesne ekle')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Neyi değerlendireceksiniz?', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _type,
            decoration: const InputDecoration(labelText: 'Nesne türü', border: OutlineInputBorder()),
            items: objectTypeNames.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (value) => setState(() => _type = value ?? 'other'),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nesnenin adı *', hintText: 'Örn. park, okul, otobüs kodu', border: OutlineInputBorder()), validator: (v) => v == null || v.trim().isEmpty ? 'Bir isim girin.' : null),
          const SizedBox(height: 12),
          TextFormField(controller: _description, maxLines: 3, decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)', border: OutlineInputBorder())),
          const SizedBox(height: 18),
          const Text('Konum', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: FilledButton.icon(onPressed: _gettingLocation ? null : _getLocation, icon: _gettingLocation ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location), label: const Text('GPS konumum'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: _pickOnMap, icon: const Icon(Icons.map_outlined), label: const Text('Haritadan seç'))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextFormField(controller: _lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Enlem', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(controller: _lon, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Boylam', border: OutlineInputBorder()))),
          ]),
          const SizedBox(height: 18),
          const Text('Fotoğraf kanıtı', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_photoPath != null && File(_photoPath!).existsSync())
            ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(File(_photoPath!), height: 160, fit: BoxFit.cover)),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => _pickPhoto(ImageSource.camera), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Kamera'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: () => _pickPhoto(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: const Text('Galeriden'))),
          ]),
          const SizedBox(height: 20),
          FilledButton(onPressed: _continue, child: const Padding(padding: EdgeInsets.all(13), child: Text('Değerlendirmeye geç'))),
          const SizedBox(height: 8),
          const Text('Konum izni yalnızca GPS konumu almak için kullanılır. İsterseniz koordinatları elle de girebilirsiniz.', style: TextStyle(color: Colors.black54, fontSize: 12)),
        ]),
      ),
    );
  }
}

class EvaluationScreen extends StatefulWidget {
  const EvaluationScreen({super.key, required this.object});
  final CityObject object;
  @override
  State<EvaluationScreen> createState() => _EvaluationScreenState();
}

class _EvaluationScreenState extends State<EvaluationScreen> {
  late final List<Criterion> _criteria;
  final Map<String, int?> _answers = {};

  @override
  void initState() {
    super.initState();
    _criteria = criteriaFor(widget.object.type);
  }

  void _finish() {
    final answered = _answers.values.where((v) => v != null).length;
    if (answered == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Puan hesaplamak için en az bir soruyu cevaplayın.')));
      return;
    }
    final result = calculateScore(widget.object.type, _answers);
    final updated = widget.object.copyWith(
      answers: Map<String, int?>.from(_answers),
      score: result.score,
      coverage: result.coverage,
    );
    Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Criterion>>{};
    for (final item in _criteria) {
      groups.putIfAbsent(item.category, () => []).add(item);
    }
    final answered = _answers.values.where((v) => v != null).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Sürdürülebilirlik değerlendirmesi')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.object.name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        Text('${objectTypeNames[widget.object.type]} · ${widget.object.latitude.toStringAsFixed(4)}, ${widget.object.longitude.toStringAsFixed(4)}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
        const SizedBox(height: 12),
        LinearProgressIndicator(value: _criteria.isEmpty ? 0 : answered / _criteria.length, minHeight: 7, borderRadius: BorderRadius.circular(10)),
        const SizedBox(height: 6),
        Text('$answered / ${_criteria.length} soru cevaplandı', style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 14),
        ...groups.entries.map((entry) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w800, color: brandGreen, fontSize: 16)),
                  const SizedBox(height: 10),
                  ...entry.value.map((criterion) => Padding(
                        padding: const EdgeInsets.only(bottom: 15),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(criterion.question, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<int>(
                            value: _answers.containsKey(criterion.id) ? (_answers[criterion.id] ?? -1) : null,
                            isExpanded: true,
                            decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8), hintText: 'Cevap seçin'),
                            items: const [
                              DropdownMenuItem(value: -1, child: Text('Bilmiyorum / Gözlemleyemedim')),
                              DropdownMenuItem(value: 0, child: Text('0 · Hiç uygulanmıyor')),
                              DropdownMenuItem(value: 1, child: Text('1 · Çok düşük düzeyde')),
                              DropdownMenuItem(value: 2, child: Text('2 · Kısmen uygulanıyor')),
                              DropdownMenuItem(value: 3, child: Text('3 · Büyük ölçüde uygulanıyor')),
                              DropdownMenuItem(value: 4, child: Text('4 · Tam ve ölçülebilir şekilde uygulanıyor')),
                            ],
                            onChanged: (value) => setState(() => _answers[criterion.id] = value == null || value == -1 ? null : value),
                          ),
                        ]),
                      )),
                ]),
              ),
            )),
        const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('Not: “Bilmiyorum” cevapları sıfır puan sayılmaz; puan hesabının dışında tutulur. Bu puan vatandaş öz değerlendirmesidir, resmî sertifika değildir.', style: TextStyle(fontSize: 12, color: Colors.black54)))),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _finish, icon: const Icon(Icons.calculate_outlined), label: const Padding(padding: EdgeInsets.all(12), child: Text('Puanı hesapla ve kaydet'))),
      ]),
    );
  }
}

class ObjectDetailScreen extends StatelessWidget {
  const ObjectDetailScreen({super.key, required this.object, this.onDelete});
  final CityObject object;
  final Future<void> Function()? onDelete;

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        content: Text('"${object.name}" ve değerlendirmesi bu telefondan silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || onDelete == null) return;
    await onDelete!();
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final result = calculateScore(object.type, object.answers);
    return Scaffold(
      appBar: AppBar(title: const Text('Nesne detayları'), actions: [
        if (onDelete != null)
          IconButton(tooltip: 'Sil', onPressed: () => _confirmDelete(context), icon: const Icon(Icons.delete_outline)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (object.photoPath != null && File(object.photoPath!).existsSync())
          ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.file(File(object.photoPath!), height: 210, fit: BoxFit.cover)),
        const SizedBox(height: 12),
        Text(object.name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
        Text('${objectTypeNames[object.type]} · ${object.latitude.toStringAsFixed(5)}, ${object.longitude.toStringAsFixed(5)}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
        if (object.description.isNotEmpty) ...[const SizedBox(height: 8), Text(object.description)],
        const SizedBox(height: 16),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(object.score == null ? 'Puan yok' : '${object.score!.toStringAsFixed(1)} / 100', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: scoreColor(object.score))),
            Text(scoreLabel(object.score), style: const TextStyle(color: Colors.black54)),
          ])),
          const Icon(Icons.eco, color: brandGreen, size: 42),
        ]))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Değerlendirme kapsamı', style: TextStyle(fontWeight: FontWeight.w700)), Text('%${object.coverage.toStringAsFixed(0)}')]),
        const SizedBox(height: 7),
        LinearProgressIndicator(value: object.coverage / 100, minHeight: 8, borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 18),
        const Text('Kategori sonuçları', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 8),
        ...result.categories.entries.map((entry) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(entry.key)), Text('${entry.value.toStringAsFixed(0)}/100', style: const TextStyle(fontWeight: FontWeight.bold))]),
                const SizedBox(height: 5),
                LinearProgressIndicator(value: entry.value / 100, minHeight: 7, borderRadius: BorderRadius.circular(8)),
              ]),
            )),
        const SizedBox(height: 8),
        const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('Doğrulama durumu: Cihazınızda kayıtlı kullanıcı öz değerlendirmesi. Bu sürümde merkezi sunucu, uzman onayı veya resmî sertifikasyon bulunmaz.', style: TextStyle(fontSize: 12, color: Colors.black54)))),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () async {
            final updated = await Navigator.of(context).push<CityObject>(MaterialPageRoute(builder: (_) => EvaluationScreen(object: object)));
            if (updated != null && context.mounted) Navigator.pop(context, updated);
          },
          icon: const Icon(Icons.edit_note),
          label: const Padding(padding: EdgeInsets.all(12), child: Text('Yeniden değerlendir')),
        ),
      ]),
    );
  }
}

class ObjectCard extends StatelessWidget {
  const ObjectCard({super.key, required this.object, required this.onTap});
  final CityObject object;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = object.photoPath != null && File(object.photoPath!).existsSync();
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(10),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: hasPhoto
              ? Image.file(File(object.photoPath!), width: 58, height: 58, fit: BoxFit.cover)
              : Container(width: 58, height: 58, color: brandGreen.withValues(alpha: .10), child: Icon(typeIcon(object.type), color: brandGreen)),
        ),
        title: Text(object.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${objectTypeNames[object.type]} · ${scoreLabel(object.score)}', maxLines: 2),
        trailing: object.score == null ? const Icon(Icons.chevron_right) : Text(object.score!.toStringAsFixed(0), style: TextStyle(fontWeight: FontWeight.w900, color: scoreColor(object.score), fontSize: 18)),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(15), child: Row(children: [Icon(icon, color: brandGreen, size: 27), const SizedBox(width: 12), Expanded(child: Text(label, style: const TextStyle(color: Colors.black54))), Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))])));
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 54, color: brandGreen), const SizedBox(height: 12), Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)), const SizedBox(height: 6), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54))])));
}

Color scoreColor(double? score) {
  if (score == null) return Colors.blueGrey;
  if (score < 40) return Colors.red.shade700;
  if (score < 60) return Colors.orange.shade800;
  if (score < 75) return Colors.blue.shade700;
  return brandGreen;
}

IconData typeIcon(String type) {
  switch (type) {
    case 'building': return Icons.apartment;
    case 'business': return Icons.storefront;
    case 'bus': return Icons.directions_bus;
    case 'park': return Icons.park;
    case 'stop': return Icons.directions_bus_filled;
    case 'institution': return Icons.account_balance;
    case 'infrastructure': return Icons.alt_route;
    default: return Icons.place;
  }
}
