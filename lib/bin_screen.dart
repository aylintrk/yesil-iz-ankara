// QR ile acilan kutu sayfasi
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'community.dart';
import 'device.dart';
import 'qr.dart';
import 'recycling.dart';

const Color _green = Color(0xFF21865B);

/// "Atik biraktim" icin kutuya en fazla bu kadar yakin olunmali
const double dropMaxMeters = 50;

class BinInfo {
  BinInfo({required this.id, required this.name, required this.kind, this.lat, this.lon});
  final String id;
  String name;
  String kind;
  double? lat;
  double? lon;
  bool get located => lat != null && lon != null;
}

class BinScreen extends StatefulWidget {
  const BinScreen({super.key, required this.bin, this.canRegister = false});
  final BinInfo bin;

  /// kutu kayitli degilse "konumumla kaydet" gosterilsin mi
  final bool canRegister;

  @override
  State<BinScreen> createState() => _BinScreenState();
}

class _BinScreenState extends State<BinScreen> {
  bool _busy = false;
  late bool _canRegister = widget.canRegister;

  BinInfo get b => widget.bin;
  bool get _online => Community.instance.ready;

  void _snack(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _run(Future<void> Function() f) async {
    if (!_online) {
      _snack('İnternet / bulut bağlantısı yok.');
      return;
    }
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      _snack('İşlem yapılamadı: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _register() => _run(() async {
        final p = await getCurrentPosition();
        await Community.instance.addBin(id: b.id, name: b.name, kind: b.kind, lat: p.latitude, lon: p.longitude);
        setState(() {
          b.lat = p.latitude;
          b.lon = p.longitude;
          _canRegister = false;
        });
        _snack('Kutu bu konumla kaydedildi.');
      });

  Future<void> _report(String status, String text) => _run(() async {
        await Community.instance.addBinReport(b.id, status);
        _snack(text);
      });

  Future<void> _drop() => _run(() async {
        if (!b.located) {
          _snack('Önce kutunun konumu kaydedilmeli.');
          return;
        }
        final p = await getCurrentPosition();
        final d = metersBetween(LatLng(p.latitude, p.longitude), LatLng(b.lat!, b.lon!));
        if (d > dropMaxMeters) {
          _snack('Kutuya ${formatDistance(d)} uzaktasın. Puan için ${dropMaxMeters.round()} m içinde olmalısın.');
          return;
        }
        final ok = await Community.instance.addGreenAction(target: b.id, kind: 'drop');
        _snack(ok ? 'Teşekkürler! +$greenPointsPerAction yeşil puan 🌱' : 'Bu kutu için bugünkü puanını zaten aldın.');
      });

  @override
  Widget build(BuildContext context) {
    final k = binKindOf(b.kind);
    return Scaffold(
      appBar: AppBar(title: Text(b.name, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          CircleAvatar(radius: 26, backgroundColor: _green.withValues(alpha: .12), child: Icon(k.icon, color: _green, size: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(k.label, style: const TextStyle(color: Colors.black54)),
            ]),
          ),
        ]),
        if (_canRegister) ...[
          const SizedBox(height: 12),
          Card(
            color: Colors.amber.withValues(alpha: .15),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Bu kutu henüz haritada kayıtlı değil.', style: TextStyle(fontWeight: FontWeight.w700)),
                const Text('Kutunun yanındaysan konumunla kaydedebilirsin; sonra herkes haritada görür.'),
                const SizedBox(height: 8),
                FilledButton.icon(onPressed: _busy ? null : _register, icon: const Icon(Icons.add_location_alt_outlined), label: const Text('Konumumla kaydet')),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 14),
        _InfoCard(icon: Icons.check_circle, color: _green, title: 'Bu kutuya atılır', text: k.yes),
        _InfoCard(icon: Icons.cancel, color: Colors.red.shade700, title: 'Atılmaz', text: k.no),
        const SizedBox(height: 10),
        const Text('Kutunun durumu (son 24 saat)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 6),
        if (!_online)
          const Text('Durumu görmek için internet gerekli.', style: TextStyle(color: Colors.black54))
        else
          StreamBuilder<List<BinReport>>(
            stream: Community.instance.recentBinReports(),
            builder: (context, snap) {
              if (!snap.hasData) return const LinearProgressIndicator();
              final s = binStatus(snap.data!.where((r) => r.binId == b.id).toList());
              return BinStatusLine(status: s);
            },
          ),
        const SizedBox(height: 14),
        const Text('Bir sorun mu var?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _ReportChip(icon: Icons.delete_sweep_outlined, label: 'Doldu', onTap: _busy ? null : () => _report('full', 'Teşekkürler, "doldu" bildirildi.')),
          _ReportChip(icon: Icons.broken_image_outlined, label: 'Kırık', onTap: _busy ? null : () => _report('broken', 'Teşekkürler, "kırık" bildirildi.')),
          _ReportChip(icon: Icons.do_not_disturb_on_outlined, label: 'Yanlış atık var', onTap: _busy ? null : () => _report('wrong', 'Teşekkürler, bildirildi.')),
          _ReportChip(icon: Icons.check, label: 'Boşaltıldı / sorun yok', onTap: _busy ? null : () => _report('ok', 'Durum güncellendi.')),
        ]),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _busy ? null : _drop,
          icon: const Icon(Icons.eco),
          label: const Padding(padding: EdgeInsets.all(12), child: Text('Atığımı bu kutuya bıraktım (+$greenPointsPerAction puan)')),
        ),
        const SizedBox(height: 6),
        Text('Puan için kutuya ${dropMaxMeters.round()} m yakın olmalısın; her kutu için günde bir kez.',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    );
  }
}

class BinStatusLine extends StatelessWidget {
  const BinStatusLine({super.key, required this.status});
  final BinStatus status;

  @override
  Widget build(BuildContext context) {
    final s = status;
    final color = [const Color(0xFF2E7D32), const Color(0xFFF9A825), const Color(0xFFC62828)][s.level];
    final parts = [
      if (s.full > 0) '${s.full} kişi "doldu" dedi',
      if (s.broken > 0) '${s.broken} kişi "kırık" dedi',
      if (s.wrong > 0) '${s.wrong} kişi "yanlış atık" dedi',
    ];
    return Row(children: [
      Icon(Icons.circle, color: color, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(parts.isEmpty ? 'Sorun bildirilmedi' : parts.join(' · '))),
    ]);
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.color, required this.title, required this.text});
  final IconData icon;
  final Color color;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon, color: color),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(text),
        ),
      );
}

class _ReportChip extends StatelessWidget {
  const _ReportChip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: onTap);
}

/// QR etiketleri: kayitli kutular ve mekanlar + demo kutu ekleme
class QrLabelsScreen extends StatelessWidget {
  const QrLabelsScreen({super.key, required this.bins, required this.places, required this.onAddBin});
  final List<Bin> bins;
  final List<Place> places;
  final Future<void> Function(BuildContext context) onAddBin;

  @override
  Widget build(BuildContext context) {
    void open(QrTarget t, String title, String sub) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => QrLabelScreen(target: t, title: title, subtitle: sub)));
    return Scaffold(
      appBar: AppBar(title: const Text('QR etiketleri')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => onAddBin(context),
        icon: const Icon(Icons.add),
        label: const Text('Demo kutu ekle'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
        const Text('Kutular', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        if (bins.isEmpty) const Text('Henüz kutu yok. "Demo kutu ekle" ile ekleyebilirsin.', style: TextStyle(color: Colors.black54)),
        for (final x in bins)
          ListTile(
            leading: Icon(binKindOf(x.kind).icon, color: _green),
            title: Text(x.name),
            subtitle: Text(binKindOf(x.kind).label),
            trailing: const Icon(Icons.qr_code_2),
            onTap: () => open(QrTarget(type: 'kutu', id: x.id, name: x.name, kind: x.kind), x.name, binKindOf(x.kind).label),
          ),
        const SizedBox(height: 16),
        const Text('Mekânlar', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        if (places.isEmpty) const Text('Henüz paylaşılan mekân yok.', style: TextStyle(color: Colors.black54)),
        for (final p in places)
          ListTile(
            leading: const Icon(Icons.storefront_outlined, color: _green),
            title: Text(p.name),
            subtitle: const Text('Değerlendirmek için okut'),
            trailing: const Icon(Icons.qr_code_2),
            onTap: () => open(QrTarget(type: 'mekan', id: p.id, name: p.name), p.name, 'Bu mekânı Yeşil İz\'de değerlendir'),
          ),
      ]),
    );
  }
}
