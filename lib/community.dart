// Ortak (bulut) veri: takma adla giriş, herkesin görebildiği yerler, yorumlar,
// sorun bildirimleri ve uygunsuz yorum bildirimleri. Firebase Firestore kullanır.
// Firebase'e ulaşılamazsa uygulama yerel modda çalışmaya devam eder.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';

// ------------------------------------------------------------------ Kafe hızlı kontrolü
class QuickQuestion {
  const QuickQuestion(this.id, this.emoji, this.question, this.badge);
  final String id;
  final String emoji;
  final String question;
  final String badge; // çoğunluk "evet" derse mekâna verilecek rozet
}

/// Müşterinin gözüyle görebileceği, 30 saniyelik evet/hayır soruları.
const List<QuickQuestion> quickQuestions = [
  QuickQuestion('own_cup', '☕', 'Kendi bardağını/kabını getirene indirim veya kabul var mı?', 'Kendi bardağın'),
  QuickQuestion('no_plastic', '🥤', 'Pipet ve plastik çatal-bıçak istenmeden verilmiyor mu?', 'Plastiksiz servis'),
  QuickQuestion('sorting_bins', '♻️', 'Müşteri alanında ayrı geri dönüşüm kutusu var mı?', 'Geri dönüşüm kutusu'),
  QuickQuestion('free_water', '🚰', 'Ücretsiz su veya su doldurma imkânı var mı?', 'Su doldurma'),
  QuickQuestion('local_veg', '🥗', 'Yerel/mevsimlik ürün ya da vejetaryen seçenek var mı?', 'Yerel ve sebze dostu'),
  QuickQuestion('low_packaging', '🛍️', 'Paket servis az ambalajlı veya geri dönüştürülebilir mi?', 'Az ambalaj'),
];

/// Hızlı kontrol puanı: "evet" oranı × 100. "Bilmiyorum" (null) hesaba katılmaz.
double? quickScore(Map<String, bool?> answers) {
  final known = answers.values.whereType<bool>().toList();
  if (known.isEmpty) return null;
  return known.where((v) => v).length / known.length * 100;
}

// ------------------------------------------------------------------ Modeller
class Place {
  Place({
    required this.id,
    required this.name,
    required this.type,
    required this.lat,
    required this.lon,
    required this.createdBy,
    this.description = '',
    this.certified = false,
  });

  final String id;
  final String name;
  final String type;
  final double lat;
  final double lon;
  final String createdBy;
  final String description;

  /// "Sıfır Atık Belgeli": yalnızca yönetici Firebase panelinden işaretler.
  final bool certified;

  factory Place.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? {};
    return Place(
      id: d.id,
      name: (j['name'] as String?) ?? 'İsimsiz yer',
      type: (j['type'] as String?) ?? 'other',
      lat: (j['lat'] as num?)?.toDouble() ?? 0,
      lon: (j['lon'] as num?)?.toDouble() ?? 0,
      createdBy: (j['createdBy'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      certified: (j['certified'] as bool?) ?? false,
    );
  }
}

class Review {
  Review({
    required this.placeId,
    required this.uid,
    required this.authorName,
    required this.score,
    required this.mode,
    this.comment = '',
    this.quick = const {},
    this.answers = const {},
    this.createdAt,
  });

  final String placeId;
  final String uid;
  final String authorName;
  final double score; // 0–100
  final String mode; // 'quick' | 'detailed'
  final String comment;
  final Map<String, bool?> quick;
  final Map<String, int?> answers;
  final DateTime? createdAt;

  /// Yorumun benzersiz anahtarı (uygunsuz bildirimi için)
  String get key => '${placeId}_$uid';

  factory Review.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? {};
    final q = (j['quick'] as Map?) ?? {};
    final a = (j['answers'] as Map?) ?? {};
    return Review(
      placeId: d.reference.parent.parent?.id ?? '',
      uid: d.id,
      authorName: (j['authorName'] as String?) ?? 'Gönüllü',
      score: (j['score'] as num?)?.toDouble() ?? 0,
      mode: (j['mode'] as String?) ?? 'detailed',
      comment: (j['comment'] as String?) ?? '',
      quick: q.map((k, v) => MapEntry(k.toString(), v is bool ? v : null)),
      answers: a.map((k, v) => MapEntry(k.toString(), v is num ? v.toInt() : null)),
      createdAt: (j['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class SharedReport {
  SharedReport({
    required this.id,
    required this.category,
    required this.lat,
    required this.lon,
    required this.createdBy,
    required this.authorName,
    this.note = '',
    this.resolved = false,
    this.createdAt,
  });

  final String id;
  final String category;
  final double lat;
  final double lon;
  final String createdBy;
  final String authorName;
  final String note;
  final bool resolved;
  final DateTime? createdAt;

  factory SharedReport.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? {};
    return SharedReport(
      id: d.id,
      category: (j['category'] as String?) ?? 'Diğer',
      lat: (j['lat'] as num?)?.toDouble() ?? 0,
      lon: (j['lon'] as num?)?.toDouble() ?? 0,
      createdBy: (j['createdBy'] as String?) ?? '',
      authorName: (j['authorName'] as String?) ?? 'Gönüllü',
      note: (j['note'] as String?) ?? '',
      resolved: (j['resolved'] as bool?) ?? false,
      createdAt: (j['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

// ------------------------------------------------------------------ Özet ve rozetler
/// Bir yorumu kaç farklı kişi "uygunsuz" bildirirse gizlenir.
const int hideAfterFlags = 3;

/// "Yeşil Yıldız" için gereken en düşük ortalama ve değerlendirme sayısı.
const double starMinScore = 90;
const int starMinReviews = 3;

class PlaceSummary {
  PlaceSummary({required this.average, required this.count, required this.badges, required this.star});
  final double? average;
  final int count;
  final List<String> badges; // hızlı kontrol rozetleri
  final bool star; // Yeşil Yıldız
}

/// Görünen (gizlenmemiş) yorumlardan ortalama puan ve rozetleri hesaplar.
PlaceSummary summarize(List<Review> reviews) {
  if (reviews.isEmpty) return PlaceSummary(average: null, count: 0, badges: const [], star: false);
  final avg = reviews.map((r) => r.score).reduce((a, b) => a + b) / reviews.length;
  final badges = <String>[];
  for (final q in quickQuestions) {
    var yes = 0;
    var no = 0;
    for (final r in reviews) {
      final v = r.quick[q.id];
      if (v == true) yes++;
      if (v == false) no++;
    }
    if (yes >= 2 && yes > no) badges.add('${q.emoji} ${q.badge}');
  }
  return PlaceSummary(
    average: avg,
    count: reviews.length,
    badges: badges,
    star: avg >= starMinScore && reviews.length >= starMinReviews,
  );
}

// ------------------------------------------------------------------ Servis
class Community {
  Community._();
  static final Community instance = Community._();

  static const _nickKey = 'yesil_iz_nickname';

  bool ready = false; // Firebase başlatıldı mı?
  String nickname = '';

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  String? get uid => ready ? FirebaseAuth.instance.currentUser?.uid : null;

  /// Uygulama açılırken bir kez çağrılır. Hata olursa yerel modda kalınır.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    nickname = prefs.getString(_nickKey) ?? '';
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.android).timeout(const Duration(seconds: 10));
      ready = true;
      unawaited(ensureSignedIn().catchError((_) => ''));
    } catch (_) {
      ready = false;
    }
  }

  /// Takma adla (anonim) giriş. Kimlik telefonda saklanır; uygulama silinene kadar aynı kalır.
  Future<String> ensureSignedIn() async {
    if (!ready) throw Exception('Bulut bağlantısı yok.');
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser ?? (await auth.signInAnonymously().timeout(const Duration(seconds: 15))).user;
    if (user == null) throw Exception('Giriş yapılamadı.');
    return user.uid;
  }

  Future<void> setNickname(String name) async {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 30) throw Exception('Takma ad 1–30 karakter olmalı.');
    nickname = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nickKey, clean);
    if (ready) {
      final id = await ensureSignedIn();
      await _db.collection('users').doc(id).set({'name': clean, 'updatedAt': FieldValue.serverTimestamp()});
    }
  }

  String get _author => nickname.isEmpty ? 'Gönüllü' : nickname;

  // ---------------- akışlar (canlı güncellenir)
  Stream<List<Place>> places() =>
      _db.collection('places').snapshots().map((s) => s.docs.map(Place.fromDoc).toList());

  Stream<List<Review>> allReviews() =>
      _db.collectionGroup('reviews').snapshots().map((s) => s.docs.map(Review.fromDoc).toList());

  Stream<List<Review>> reviewsOf(String placeId) => _db
      .collection('places')
      .doc(placeId)
      .collection('reviews')
      .snapshots()
      .map((s) => s.docs.map(Review.fromDoc).toList());

  Stream<List<SharedReport>> reports() =>
      _db.collection('reports').snapshots().map((s) => s.docs.map(SharedReport.fromDoc).toList());

  /// placeId için uygunsuz bildirim sayıları: yorum sahibi uid -> kaç kişi bildirdi
  Stream<Map<String, int>> flagCounts(String placeId) =>
      _db.collection('flags').where('placeId', isEqualTo: placeId).snapshots().map((s) {
        final m = <String, int>{};
        for (final d in s.docs) {
          final owner = d.data()['reviewUid'] as String?;
          if (owner != null) m[owner] = (m[owner] ?? 0) + 1;
        }
        return m;
      });

  // ---------------- yazma işlemleri
  /// Yeri paylaşır (zaten varsa dokunmaz).
  Future<void> publishPlace({
    required String id,
    required String name,
    required String type,
    required double lat,
    required double lon,
    String description = '',
  }) async {
    final me = await ensureSignedIn();
    final ref = _db.collection('places').doc(id);
    final existing = await ref.get();
    if (existing.exists) return;
    await ref.set({
      'name': name.length > 80 ? name.substring(0, 80) : name,
      'type': type,
      'lat': lat,
      'lon': lon,
      'description': description.length > 300 ? description.substring(0, 300) : description,
      'createdBy': me,
      'authorName': _author,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Kullanıcının bu yerdeki yorumunu yazar (kişi başı bir yorum; yenisi eskisinin yerine geçer).
  Future<void> saveReview({
    required String placeId,
    required double score,
    required String mode,
    String comment = '',
    Map<String, bool?> quick = const {},
    Map<String, int?> answers = const {},
  }) async {
    final me = await ensureSignedIn();
    await _db.collection('places').doc(placeId).collection('reviews').doc(me).set({
      'authorName': _author,
      'score': double.parse(score.clamp(0, 100).toStringAsFixed(1)),
      'mode': mode,
      'comment': comment.trim().length > 500 ? comment.trim().substring(0, 500) : comment.trim(),
      'quick': {for (final e in quick.entries) e.key: e.value},
      'answers': {for (final e in answers.entries) e.key: e.value},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteMyReview(String placeId) async {
    final me = await ensureSignedIn();
    await _db.collection('places').doc(placeId).collection('reviews').doc(me).delete();
  }

  Future<void> flagReview(Review r) async {
    final me = await ensureSignedIn();
    await _db.collection('flags').doc('${r.key}_$me').set({
      'placeId': r.placeId,
      'reviewUid': r.uid,
      'by': me,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addReport({
    required String id,
    required String category,
    required double lat,
    required double lon,
    String note = '',
    bool hasPhoto = false,
  }) async {
    final me = await ensureSignedIn();
    await _db.collection('reports').doc(id).set({
      'category': category,
      'lat': lat,
      'lon': lon,
      'note': note.length > 300 ? note.substring(0, 300) : note,
      'hasPhoto': hasPhoto,
      'resolved': false,
      'createdBy': me,
      'authorName': _author,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setReportResolved(String id, bool resolved) async {
    await ensureSignedIn();
    await _db.collection('reports').doc(id).update({'resolved': resolved});
  }

  Future<void> deleteReport(String id) async {
    await ensureSignedIn();
    await _db.collection('reports').doc(id).delete();
  }
}
