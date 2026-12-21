import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yesil_iz_ankara/community.dart';
import 'package:yesil_iz_ankara/eco_screens.dart';
import 'package:yesil_iz_ankara/place_screen.dart';
import 'package:yesil_iz_ankara/location_picker.dart';
import 'package:yesil_iz_ankara/main.dart';
import 'package:yesil_iz_ankara/recycling.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Ana ekran açılıyor, 3 buton ve sekmeler var', (t) async {
    await t.pumpWidget(const YesilIzApp());
    // Gömülü nokta dosyası gerçek I/O ile okunur; yükleme bitene kadar bekle.
    for (var i = 0; i < 50 && find.text('Nereye\natarım?').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Nereye\natarım?'), findsOneWidget);
    expect(find.text('Sorun\nbildir'), findsOneWidget);
    await t.tap(find.text('Kayıtlar'));
    await t.pump();
    expect(find.text('Henüz kayıt yok'), findsOneWidget);
    await t.tap(find.text('İstatistik'));
    await t.pump();
    expect(find.text('Sorun bildirimi'), findsOneWidget);
  });

  testWidgets('Nereye atarım: en yakın noktaları sıralıyor', (t) async {
    final pts = [
      RecyclePoint(id: 'a', name: 'Uzak cam', kind: 'recycling', lat: 39.95, lon: 32.90, materials: ['glass']),
      RecyclePoint(id: 'b', name: 'Yakın cam', kind: 'recycling', lat: 39.926, lon: 32.867, materials: ['glass']),
      RecyclePoint(id: 'c', name: 'Sadece kâğıt', kind: 'recycling', lat: 39.9256, lon: 32.8664, materials: ['paper']),
    ];
    await t.pumpWidget(MaterialApp(home: WasteGuideScreen(points: pts, position: const LatLng(39.9255, 32.8663))));
    await t.tap(find.text('Cam'));
    await t.pump();
    final near = t.getTopLeft(find.text('Yakın cam'));
    final far = t.getTopLeft(find.text('Uzak cam'));
    expect(near.dy < far.dy, isTrue);
    expect(find.text('Sadece kâğıt'), findsNothing);
  });

  testWidgets('Sorun bildir ekranı açılıyor', (t) async {
    await t.pumpWidget(const MaterialApp(home: ReportScreen(initialLocation: LatLng(39.92, 32.86))));
    expect(find.text('Taşmış / dolu kutu'), findsOneWidget);
    await t.tap(find.text('Taşmış / dolu kutu'));
    await t.pump();
  });

  test('OSM verisi doğru çevriliyor', () {
    final p = RecyclePoint.fromOsm({
      'type': 'node', 'id': 1, 'lat': 39.9, 'lon': 32.8,
      'tags': {'amenity': 'recycling', 'recycling:glass': 'yes', 'recycling:batteries': 'yes'},
    })!;
    expect(p.materialLabels, containsAll(['Cam', 'Pil']));
    expect(p.accepts(wasteTypes.firstWhere((w) => w.id == 'paper')), isFalse);
  });

  test('DOA türü sadece depozito makinelerini kabul eder', () {
    final doa = wasteTypes.firstWhere((w) => w.id == 'doa');
    final dim = RecyclePoint(id: 'x', name: 'DİM', kind: 'bottle_return', lat: 39.9, lon: 32.8);
    final kumbara = RecyclePoint(id: 'y', name: 'Kumbara', kind: 'recycling', lat: 39.9, lon: 32.8, materials: ['plastic']);
    expect(dim.accepts(doa), isTrue);
    expect(kumbara.accepts(doa), isFalse);
  });

  testWidgets('Nereye atarım ekranında resmî haritalar kartı var', (t) async {
    await t.pumpWidget(const MaterialApp(home: WasteGuideScreen(points: [], position: LatLng(39.92, 32.86))));
    await t.scrollUntilVisible(find.text('Resmî haritalar'), 200);
    expect(find.text('DOA – Nereye İade Ederim?'), findsOneWidget);
  });

  testWidgets('Haritadan konum seçme: seçilen konum geri döner', (t) async {
    LatLng? result;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await pickLocationOnMap(context, initial: const LatLng(39.93, 32.85)),
          child: const Text('aç'),
        ),
      ),
    ));
    await t.tap(find.text('aç'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Bu konumu seç'), findsOneWidget);
    await t.tap(find.text('Bu konumu seç'));
    await t.pump(const Duration(milliseconds: 500));
    expect(result, isNotNull);
    expect(result!.latitude, closeTo(39.93, 0.001));
  });

  testWidgets('Sorun bildir ekranında Haritadan seç butonu var', (t) async {
    await t.pumpWidget(const MaterialApp(home: ReportScreen(initialLocation: LatLng(39.92, 32.86))));
    await t.scrollUntilVisible(find.text('Haritadan seç'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Haritadan seç'), findsOneWidget);
  });

  test('Hızlı kontrol puanı: "?" cevaplar puana katılmaz', () {
    expect(quickScore({'own_cup': true, 'no_plastic': false, 'free_water': null}), 50);
    expect(quickScore({'own_cup': null}), isNull);
  });

  Review rv(String uid, double s, {Map<String, bool?> q = const {}}) =>
      Review(placeId: 'p', uid: uid, authorName: uid, score: s, mode: 'quick', quick: q);

  test('Yeşil Yıldız: 90+ ortalama ve en az 3 değerlendirme', () {
    expect(summarize([rv('a', 95), rv('b', 92)]).star, isFalse); // 2 kişi yetmez
    expect(summarize([rv('a', 95), rv('b', 92), rv('c', 90)]).star, isTrue);
    expect(summarize([rv('a', 95), rv('b', 92), rv('c', 60)]).star, isFalse); // ortalama 82
  });

  test('Hızlı kontrol rozeti: en az 2 evet ve evetler hayırlardan fazla', () {
    final s = summarize([
      rv('a', 100, q: {'own_cup': true}),
      rv('b', 100, q: {'own_cup': true}),
      rv('c', 0, q: {'own_cup': false, 'free_water': true}),
    ]);
    expect(s.badges, contains('☕ Kendi bardağın'));
    expect(s.badges.any((b) => b.contains('Su doldurma')), isFalse); // tek evet yetmez
  });

  testWidgets('Hızlı kontrol ekranı cevapları döndürür', (t) async {
    Map<String, bool?>? out;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => out = await Navigator.of(context).push<Map<String, bool?>>(
            MaterialPageRoute(builder: (_) => const QuickCheckScreen(placeName: 'Test Kafe')),
          ),
          child: const Text('aç'),
        ),
      ),
    ));
    await t.tap(find.text('aç'));
    await t.pumpAndSettle();
    await t.tap(find.text('Evet').first);
    await t.pump();
    // liste uzun: puan satırı ekranın altında, görünür olana kadar kaydır
    await t.scrollUntilVisible(find.text('Hızlı puan: 100/100'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Hızlı puan: 100/100'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Devam'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Devam'));
    await t.pumpAndSettle();
    expect(out?['own_cup'], isTrue);
  });
}
