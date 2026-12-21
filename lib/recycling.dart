// Geri dönüşüm / atık noktaları: OpenStreetMap (Overpass) üzerinden çekilir,
// telefonda önbelleğe alınır. Veri © OpenStreetMap katkıcıları (ODbL).
// Gönüllü verisidir; resmî/eksiksiz değildir.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Atık türleri: id -> (görünen ad, ikon, OSM etiketi, nereye atılır açıklaması)
class WasteType {
  const WasteType(this.id, this.label, this.icon, this.osmKeys, this.advice);
  final String id;
  final String label;
  final IconData icon;
  final List<String> osmKeys; // recycling:<key>=yes
  final String advice;
}

const List<WasteType> wasteTypes = [
  WasteType('doa', 'DOA logolu şişe/kutu', Icons.qr_code_2, [],
      'Üzerinde DOA logosu olan pet şişe, cam şişe ve alüminyum kutular depozito iade makinesine (DİM) veya DOA iade merkezine verilir; ambalaj başına depozito bedeli DOA uygulamasındaki cüzdana yatar. Ambalajı ezme ve logoya zarar verme. Makinelerin güncel listesi için DOA\'nın "Nereye İade Ederim?" sayfasına bak.'),
  WasteType('plastic', 'Plastik', Icons.local_drink_outlined, ['plastic', 'plastic_bottles', 'plastic_packaging', 'packaging'],
      'Pet şişe, plastik ambalaj ve kapaklar. İçini boşaltıp sıkıştırarak ambalaj atığı kumbarasına at. İçecek şişeleri için depozito iade (DOA) makineleri para iadesi de verir.'),
  WasteType('glass', 'Cam', Icons.wine_bar_outlined, ['glass', 'glass_bottles'],
      'Cam şişe ve kavanozlar cam kumbarasına. Kapaklarını ayır. Kırık bardak, ayna ve ampul cam kumbarasına atılmaz.'),
  WasteType('paper', 'Kâğıt / karton', Icons.description_outlined, ['paper', 'cardboard', 'paper_packaging', 'newspaper'],
      'Kuru ve temiz kâğıt/karton ambalaj kumbarasına. Yağlı pizza kutusu ve ıslak peçete geri dönüşmez.'),
  WasteType('metal', 'Metal / kutu', Icons.inventory_2_outlined, ['cans', 'metal', 'scrap_metal', 'packaging'],
      'İçecek ve konserve kutuları ezilerek ambalaj atığı kumbarasına.'),
  WasteType('batteries', 'Pil', Icons.battery_alert_outlined, ['batteries'],
      'Atık piller asla çöpe atılmaz. Marketlerdeki, okul ve belediye binalarındaki pil toplama kutularına bırak.'),
  WasteType('electronics', 'Elektronik', Icons.devices_other_outlined, ['electrical_appliances', 'small_appliances', 'mobile_phones', 'computers'],
      'Telefon, şarj aleti, küçük ev aletleri: atık getirme merkezine veya belediyenin e-atık toplama noktalarına.'),
  WasteType('clothes', 'Tekstil', Icons.checkroom_outlined, ['clothes', 'shoes'],
      'Kullanılabilir kıyafet ve ayakkabılar tekstil kumbarasına; temiz ve poşet içinde.'),
  WasteType('oil', 'Atık yağ', Icons.opacity, ['cooking_oil'],
      'Kızartma yağını lavaboya dökme! Soğuyunca şişeye doldur, atık yağ toplama noktasına veya belediyeye teslim et.'),
];

class RecyclePoint {
  RecyclePoint({required this.id, required this.name, required this.kind, required this.lat, required this.lon, this.materials = const [], this.note = ''});

  final String id;
  final String name;
  final String kind; // 'recycling' | 'centre' | 'bottle_return' | 'disposal'
  final double lat;
  final double lon;
  final List<String> materials; // OSM recycling:* anahtarları
  final String note;

  LatLng get point => LatLng(lat, lon);

  String get kindLabel => switch (kind) {
        'centre' => 'Atık getirme merkezi',
        'bottle_return' => 'Depozito iade makinesi',
        'disposal' => 'Atık konteyneri',
        _ => 'Geri dönüşüm kumbarası',
      };

  Color get color => switch (kind) {
        'centre' => const Color(0xFF1B5E20),
        'bottle_return' => const Color(0xFF00838F),
        'disposal' => Colors.blueGrey,
        _ => const Color(0xFF2E7D32),
      };

  IconData get icon => switch (kind) {
        'centre' => Icons.factory_outlined,
        'bottle_return' => Icons.local_drink,
        'disposal' => Icons.delete_outline,
        _ => Icons.recycling,
      };

  /// Bu nokta verilen atık türünü kabul ediyor mu?
  /// null => bilinmiyor (OSM'de malzeme bilgisi girilmemiş)
  bool? accepts(WasteType type) {
    if (type.id == 'doa') return kind == 'bottle_return';
    if (kind == 'centre') return true;
    if (kind == 'bottle_return') return type.id == 'plastic' || type.id == 'glass' || type.id == 'metal';
    if (kind == 'disposal') return false;
    if (materials.isEmpty) return null;
    return type.osmKeys.any(materials.contains);
  }

  List<String> get materialLabels => [
        for (final t in wasteTypes)
          if (t.osmKeys.any(materials.contains)) t.label,
      ];

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'kind': kind, 'lat': lat, 'lon': lon, 'materials': materials, 'note': note};

  factory RecyclePoint.fromJson(Map<String, dynamic> j) => RecyclePoint(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: j['kind'] as String,
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        materials: ((j['materials'] as List?) ?? []).map((e) => e.toString()).toList(),
        note: (j['note'] as String?) ?? '',
      );

  static RecyclePoint? fromOsm(Map<String, dynamic> e) {
    final tags = Map<String, dynamic>.from((e['tags'] as Map?) ?? {});
    final center = e['center'] as Map?;
    final lat = (e['lat'] ?? center?['lat']) as num?;
    final lon = (e['lon'] ?? center?['lon']) as num?;
    if (lat == null || lon == null) return null;

    final amenity = tags['amenity'];
    String kind;
    if (amenity == 'recycling') {
      kind = tags['recycling_type'] == 'centre' ? 'centre' : 'recycling';
    } else if (amenity == 'vending_machine' && '${tags['vending']}'.contains('bottle_return')) {
      kind = 'bottle_return';
    } else if (amenity == 'waste_transfer_station') {
      kind = 'centre';
    } else if (amenity == 'waste_disposal') {
      kind = 'disposal';
    } else {
      return null;
    }
    final materials = <String>[
      for (final k in tags.keys)
        if (k.startsWith('recycling:') && tags[k] == 'yes') k.substring('recycling:'.length),
    ];
    final p = RecyclePoint(id: 'osm-${e['type']}-${e['id']}', name: '', kind: kind, lat: lat.toDouble(), lon: lon.toDouble());
    final name = (tags['name'] ?? tags['operator'] ?? tags['brand'] ?? p.kindLabel).toString();
    return RecyclePoint(
      id: p.id,
      name: name,
      kind: kind,
      lat: p.lat,
      lon: p.lon,
      materials: materials,
      note: [if (tags['operator'] != null) 'İşletici: ${tags['operator']}', if (tags['opening_hours'] != null) 'Saatler: ${tags['opening_hours']}'].join(' · '),
    );
  }
}

class RecycleStore {
  static const _key = 'yesil_iz_recycle_v1';
  // Ankara merkez ilçeleri (yaklaşık kutu: güney, batı, kuzey, doğu)
  static const _bbox = '39.80,32.60,40.05,33.05';
  static const _servers = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];
  static const _query = '''
[out:json][timeout:90];
(
  nwr["amenity"="recycling"]($_bbox);
  nwr["amenity"="waste_transfer_station"]($_bbox);
  nwr["amenity"="waste_disposal"]($_bbox);
  nwr["amenity"="vending_machine"]["vending"~"bottle_return"]($_bbox);
);
out center tags;
''';

  /// Uygulamanın içine gömülü nokta listesi (internet yokken / ilk açılışta).
  static Future<({List<RecyclePoint> points, DateTime? fetchedAt})> loadBundled() async {
    try {
      final raw = await rootBundle.loadString('assets/recycling_points.json');
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final pts = (j['points'] as List).map((e) => RecyclePoint.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      return (points: pts, fetchedAt: DateTime.tryParse('${j['fetchedAt']}'));
    } catch (_) {
      return (points: <RecyclePoint>[], fetchedAt: null);
    }
  }

  static Future<({List<RecyclePoint> points, DateTime? fetchedAt})> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return loadBundled();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final pts = (j['points'] as List).map((e) => RecyclePoint.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      return (points: pts, fetchedAt: DateTime.tryParse('${j['fetchedAt']}'));
    } catch (_) {
      return loadBundled();
    }
  }

  /// İnternetten günceller; başarısız olursa Exception fırlatır.
  static Future<List<RecyclePoint>> refresh() async {
    Object? lastError;
    for (final url in _servers) {
      try {
        // Sorgu GET parametresi olarak gönderilir (POST gövdesini bazı sunucular okuyamıyor).
        final uri = Uri.parse(url).replace(queryParameters: {'data': _query});
        final res = await http
            .get(uri, headers: {'User-Agent': 'YesilIzAnkara/0.2 (egitim projesi)'})
            .timeout(const Duration(seconds: 100));
        final body = utf8.decode(res.bodyBytes).trimLeft();
        if (res.statusCode != 200 || !body.startsWith('{')) {
          // Sunucu meşgul/hatalı: XML/HTML hata sayfası döndü → sıradaki sunucu
          lastError = 'HTTP ${res.statusCode}';
          continue;
        }
        final data = jsonDecode(body) as Map<String, dynamic>;
        if (data['remark'] != null && (data['elements'] as List? ?? []).isEmpty) {
          lastError = 'sunucu: ${data['remark']}';
          continue;
        }
        final points = <RecyclePoint>[];
        for (final e in (data['elements'] as List? ?? [])) {
          final p = RecyclePoint.fromOsm(Map<String, dynamic>.from(e as Map));
          if (p != null) points.add(p);
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode({'fetchedAt': DateTime.now().toIso8601String(), 'points': points.map((p) => p.toJson()).toList()}));
        return points;
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Geri dönüşüm noktaları indirilemedi ($lastError). İnternet bağlantını kontrol edip tekrar dene.');
  }
}

/// İki nokta arası mesafe (metre)
double metersBetween(LatLng a, LatLng b) => const Distance().as(LengthUnit.Meter, a, b);

String formatDistance(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

/// Resmî kaynaklar (uygulama dışı, tarayıcıda açılır)
class OfficialLink {
  const OfficialLink(this.title, this.subtitle, this.url, this.icon);
  final String title;
  final String subtitle;
  final String url;
  final IconData icon;
}

const List<OfficialLink> officialLinks = [
  OfficialLink('DOA – Nereye İade Ederim?', 'Depozito iade makineleri ve iade noktaları (resmî)',
      'https://doa.gov.tr/ambalaj-iadesi-nereye-yapilir', Icons.local_drink),
  OfficialLink('Çankaya Belediyesi Kent Rehberi', 'Belediyenin geri dönüşüm ve tekstil kumbaraları haritası',
      'https://cbs.cankaya.bel.tr/arcgis/home/index.html', Icons.map_outlined),
];
