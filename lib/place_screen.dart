// Yer sayfası ve yorumlar
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'community.dart';
import 'criteria.dart';
import 'device.dart';
import 'models.dart';
import 'recycling.dart';

const Color _green = Color(0xFF21865B);

String _date(DateTime? d) => d == null
    ? 'şimdi'
    : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

Color scoreTone(double? s) {
  if (s == null) return Colors.grey;
  if (s >= 75) return const Color(0xFF2E7D32);
  if (s >= 50) return const Color(0xFFF9A825);
  return const Color(0xFFC62828);
}

Future<bool> askNickname(BuildContext context, {bool force = false}) async {
  final c = TextEditingController(text: Community.instance.nickname);
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: !force,
    builder: (ctx) => AlertDialog(
      title: const Text('Takma adın'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Yorumlarının yanında bu ad görünecek. Gerçek adını yazmak zorunda değilsin.', style: TextStyle(fontSize: 13)),
        const SizedBox(height: 12),
        TextField(controller: c, maxLength: 30, autofocus: true, decoration: const InputDecoration(hintText: 'Örn. YeşilGezgin', border: OutlineInputBorder())),
      ]),
      actions: [
        if (!force) TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await Community.instance.setNickname(c.text);
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
    return false;
  }
}

Future<String?> askComment(BuildContext context, {String initial = ''}) {
  final c = TextEditingController(text: initial);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Yorum ekle (isteğe bağlı)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 4),
        const Text('Herkes görebilir. Kişisel bilgi, telefon numarası veya hakaret içeren yorumlar bildirimle gizlenir.',
            style: TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 10),
        TextField(controller: c, maxLines: 4, maxLength: 500, decoration: const InputDecoration(hintText: 'Ne gözlemledin?', border: OutlineInputBorder())),
        FilledButton.icon(onPressed: () => Navigator.pop(ctx, c.text), icon: const Icon(Icons.send), label: const Text('Paylaş')),
      ]),
    ),
  );
}

class QuickCheckScreen extends StatefulWidget {
  const QuickCheckScreen({super.key, required this.placeName, this.initial = const {}});
  final String placeName;
  final Map<String, bool?> initial;

  @override
  State<QuickCheckScreen> createState() => _QuickCheckScreenState();
}

class _QuickCheckScreenState extends State<QuickCheckScreen> {
  late final Map<String, bool?> _a = {for (final q in quickQuestions) q.id: widget.initial[q.id]};

  @override
  Widget build(BuildContext context) {
    final s = quickScore(_a);
    return Scaffold(
      appBar: AppBar(title: const Text('Hızlı yeşil kontrol')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.placeName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const Text('Gördüklerine göre cevapla. Emin değilsen "?" seç; puana katılmaz.', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 12),
        for (final q in quickQuestions)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${q.emoji}  ${q.question}', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('Evet'), icon: Icon(Icons.check)),
                    ButtonSegment(value: 0, label: Text('Hayır'), icon: Icon(Icons.close)),
                    ButtonSegment(value: -1, label: Text('?')),
                  ],
                  selected: {_a[q.id] == null ? -1 : (_a[q.id]! ? 1 : 0)},
                  onSelectionChanged: (v) => setState(() => _a[q.id] = v.first == -1 ? null : v.first == 1),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        Text(s == null ? 'Puan için en az bir soruya Evet/Hayır de.' : 'Hızlı puan: ${s.round()}/100',
            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: s == null ? null : () => Navigator.pop(context, Map<String, bool?>.from(_a)),
          child: const Padding(padding: EdgeInsets.all(12), child: Text('Devam')),
        ),
      ]),
    );
  }
}

class PlaceScreen extends StatelessWidget {
  const PlaceScreen({super.key, required this.place, required this.openDetailedEvaluation, this.viaQr = false});
  final Place place;

  /// mekandaki qr okutularak acildiysa
  final bool viaQr;

  static const double nearMeters = 100;

  Future<double?> _distance() async {
    try {
      final p = await getCurrentPosition();
      return metersBetween(LatLng(p.latitude, p.longitude), LatLng(place.lat, place.lon));
    } catch (_) {
      return null;
    }
  }

  // qr ile acildiysa ve gercekten yakindaysa yorum "yerinde" sayilir
  Future<bool> _verifiedNow() async {
    if (!viaQr) return false;
    final d = await _distance();
    return d != null && d <= nearMeters;
  }

  Future<void> _ownCup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final d = await _distance();
      if (d == null || d > nearMeters) {
        messenger.showSnackBar(SnackBar(
            content: Text(d == null ? 'Konum alınamadı.' : 'Mekâna ${formatDistance(d)} uzaktasın, puan için mekânda olmalısın.')));
        return;
      }
      final ok = await Community.instance.addGreenAction(target: place.id, kind: 'own_cup');
      messenger.showSnackBar(SnackBar(
          content: Text(ok ? 'Harika! +$greenPointsPerAction yeşil puan ☕🌱' : 'Bu mekân için bugünkü bardak puanını zaten aldın.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('İşlem yapılamadı: ${e.toString().replaceFirst('Exception: ', '')}')));
    }
  }

  final Future<CityObject?> Function(CityObject object) openDetailedEvaluation;

  CityObject get _asObject => CityObject(
        id: place.id,
        name: place.name,
        type: place.type,
        latitude: place.lat,
        longitude: place.lon,
        description: place.description,
      );

  Future<void> _quick(BuildContext context, Review? mine) async {
    final answers = await Navigator.of(context).push<Map<String, bool?>>(
      MaterialPageRoute(builder: (_) => QuickCheckScreen(placeName: place.name, initial: mine?.quick ?? const {})),
    );
    if (answers == null || !context.mounted) return;
    final comment = await askComment(context, initial: mine?.comment ?? '');
    if (comment == null || !context.mounted) return;
    await _save(context, () async => Community.instance.saveReview(
          placeId: place.id,
          score: quickScore(answers) ?? 0,
          mode: 'quick',
          comment: comment,
          quick: answers,
          verified: await _verifiedNow(),
        ));
  }

  Future<void> _detailed(BuildContext context, Review? mine) async {
    final result = await openDetailedEvaluation(_asObject);
    if (result?.score == null || !context.mounted) return;
    final comment = await askComment(context, initial: mine?.comment ?? '');
    if (comment == null || !context.mounted) return;
    await _save(context, () async => Community.instance.saveReview(
          placeId: place.id,
          score: result!.score!,
          mode: 'detailed',
          comment: comment,
          answers: result.answers,
          verified: await _verifiedNow(),
        ));
  }

  Future<void> _save(BuildContext context, Future<void> Function() op) async {
    if (Community.instance.nickname.isEmpty) {
      final ok = await askNickname(context);
      if (!ok || !context.mounted) return;
    }
    try {
      await op();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Değerlendirmen paylaşıldı. Teşekkürler!')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Paylaşılamadı: ${e.toString().replaceFirst('Exception: ', '')}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = Community.instance.uid;
    return Scaffold(
      appBar: AppBar(title: Text(place.name, overflow: TextOverflow.ellipsis)),
      body: StreamBuilder<Map<String, int>>(
        stream: Community.instance.flagCounts(place.id).handleError((_) {}),
        builder: (context, flagSnap) => StreamBuilder<List<Review>>(
          stream: Community.instance.reviewsOf(place.id),
          builder: (context, snap) {
            if (snap.hasError) return const Center(child: Text('Yorumlar yüklenemedi. İnternet bağlantını kontrol et.'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final flags = flagSnap.data ?? const {};
            final all = [...snap.data!]..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
            final visible = all.where((r) => (flags[r.uid] ?? 0) < hideAfterFlags).toList();
            final summary = summarize(visible);
            Review? mine;
            for (final r in all) {
              if (r.uid == me) mine = r;
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(objectTypeNames[place.type] ?? 'Yer', style: const TextStyle(color: Colors.black54)),
              if (place.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(place.description)),
              const SizedBox(height: 12),
              _SummaryCard(summary: summary, certified: place.certified),
              const SizedBox(height: 12),
              if (viaQr)
                Card(
                  color: _green.withValues(alpha: .08),
                  child: const ListTile(
                    leading: Icon(Icons.qr_code_2, color: _green),
                    title: Text('QR ile açtın'),
                    subtitle: Text('Mekândaysan değerlendirmen "✓ Yerinde" olarak işaretlenir.'),
                  ),
                ),
              if (viaQr && place.type == 'business') ...[
                OutlinedButton.icon(
                  onPressed: () => _ownCup(context),
                  icon: const Text('☕'),
                  label: const Padding(padding: EdgeInsets.all(10), child: Text('Kendi bardağımı getirdim (+$greenPointsPerAction puan)')),
                ),
                const SizedBox(height: 8),
              ],
              if (place.type == 'business')
                FilledButton.icon(
                  onPressed: () => _quick(context, mine),
                  icon: const Icon(Icons.bolt),
                  label: Padding(padding: const EdgeInsets.all(10), child: Text(mine == null ? 'Hızlı yeşil kontrol (30 sn)' : 'Hızlı kontrolümü güncelle')),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _detailed(context, mine),
                icon: const Icon(Icons.fact_check_outlined),
                label: Padding(padding: const EdgeInsets.all(10), child: Text(mine == null ? 'Detaylı değerlendir' : 'Detaylı değerlendirmemi güncelle')),
              ),
              const SizedBox(height: 18),
              Text('Yorumlar (${visible.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              if (all.isEmpty) const Text('Henüz yorum yok. İlk değerlendiren sen ol!', style: TextStyle(color: Colors.black54)),
              for (final r in all)
                (flags[r.uid] ?? 0) >= hideAfterFlags
                    ? const Card(child: ListTile(leading: Icon(Icons.visibility_off_outlined), title: Text('Bu yorum bildirimler nedeniyle gizlendi.')))
                    : _ReviewCard(review: r, isMine: r.uid == me, placeId: place.id),
              const SizedBox(height: 12),
              const Text('Puanlar kullanıcıların gözlemidir; resmî sertifika değildir. 📜 rozetini yalnızca proje ekibi belge kontrolünden sonra verir.',
                  style: TextStyle(fontSize: 11, color: Colors.black45)),
            ]);
          },
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.certified});
  final PlaceSummary summary;
  final bool certified;

  @override
  Widget build(BuildContext context) {
    final avg = summary.average;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(avg == null ? '—' : avg.round().toString(), style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: scoreTone(avg))),
            const SizedBox(width: 6),
            const Text('/100', style: TextStyle(color: Colors.black54)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(scoreLabel(avg), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(summary.count == 0 ? 'Henüz değerlendirme yok' : '${summary.count} kişinin değerlendirmesi',
                    style: const TextStyle(color: Colors.black54)),
              ]),
            ),
          ]),
          if (summary.star || certified || summary.badges.isNotEmpty) const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (summary.star) const Chip(avatar: Text('🌟'), label: Text('Yeşil Yıldız'), backgroundColor: Color(0xFFFFF4C2)),
            if (certified) const Chip(avatar: Text('📜'), label: Text('Sıfır Atık Belgeli'), backgroundColor: Color(0xFFE3F2FD)),
            for (final b in summary.badges) Chip(label: Text(b), visualDensity: VisualDensity.compact),
          ]),
          if (!summary.star && summary.count > 0 && summary.count < starMinReviews)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('🌟 Yeşil Yıldız için en az $starMinReviews değerlendirme ve ${starMinScore.round()}+ ortalama gerekir.',
                  style: const TextStyle(fontSize: 11, color: Colors.black54)),
            ),
        ]),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review, required this.isMine, required this.placeId});
  final Review review;
  final bool isMine;
  final String placeId;

  Future<void> _menu(BuildContext context, String v) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (v == 'flag') {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Yorumu bildir'),
            content: const Text('Bu yorum uygunsuz mu (hakaret, kişisel bilgi, reklam, alakasız)? $hideAfterFlags kişi bildirince gizlenir.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Bildir')),
            ],
          ),
        );
        if (ok != true) return;
        await Community.instance.flagReview(review);
        messenger.showSnackBar(const SnackBar(content: Text('Bildirimin alındı.')));
      } else if (v == 'delete') {
        await Community.instance.deleteMyReview(placeId);
        messenger.showSnackBar(const SnackBar(content: Text('Yorumun silindi.')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('İşlem yapılamadı: ${e.toString().replaceFirst('Exception: ', '')}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final yes = [for (final q in quickQuestions) if (review.quick[q.id] == true) q.emoji];
    return Card(
      color: isMine ? _green.withValues(alpha: .06) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 16, backgroundColor: _green.withValues(alpha: .15), child: Text(review.authorName.isEmpty ? '?' : review.authorName.characters.first.toUpperCase())),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isMine ? '${review.authorName} (sen)' : review.authorName, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${_date(review.createdAt)} · ${review.mode == 'quick' ? 'hızlı kontrol' : 'detaylı değerlendirme'}${review.verified ? ' · ✓ Yerinde' : ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: scoreTone(review.score).withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
              child: Text('${review.score.round()}', style: TextStyle(fontWeight: FontWeight.w800, color: scoreTone(review.score))),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => _menu(context, v),
              itemBuilder: (_) => [
                if (isMine) const PopupMenuItem(value: 'delete', child: Text('Yorumumu sil')),
                if (!isMine) const PopupMenuItem(value: 'flag', child: Text('Uygunsuz olarak bildir')),
              ],
            ),
          ]),
          if (review.comment.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8, right: 10), child: Text(review.comment)),
          if (yes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(yes.join('  '), style: const TextStyle(fontSize: 18))),
        ]),
      ),
    );
  }
}
