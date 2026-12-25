// QR icerigi, okuyucu ve etiket ekranlari
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

// ---- qr icerigi: yesiliz://kutu/<id>?ad=..&tur=..  ve  yesiliz://mekan/<id>?ad=..

class QrTarget {
  const QrTarget({required this.type, required this.id, this.name = '', this.kind = ''});
  final String type; // kutu / mekan
  final String id;
  final String name;
  final String kind;

  bool get isBin => type == 'kutu';
  bool get isPlace => type == 'mekan';

  static QrTarget? parse(String? raw) {
    if (raw == null) return null;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'yesiliz') return null;
    if (uri.host != 'kutu' && uri.host != 'mekan') return null;
    final id = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first;
    if (!RegExp(r'^[A-Za-z0-9_\-]{1,100}$').hasMatch(id)) return null;
    String q(String k) {
      final v = uri.queryParameters[k] ?? '';
      return v.length > 80 ? v.substring(0, 80) : v;
    }

    final kind = q('tur');
    return QrTarget(type: uri.host, id: id, name: q('ad'), kind: binKinds.containsKey(kind) ? kind : '');
  }

  String encode() {
    final params = <String, String>{if (name.isNotEmpty) 'ad': name, if (kind.isNotEmpty) 'tur': kind};
    return Uri(scheme: 'yesiliz', host: type, pathSegments: [id], queryParameters: params.isEmpty ? null : params).toString();
  }
}

// ---- kutu turleri

class BinKind {
  const BinKind(this.label, this.icon, this.yes, this.no);
  final String label;
  final IconData icon;
  final String yes;
  final String no;
}

const Map<String, BinKind> binKinds = {
  'cam': BinKind('Cam kumbarası', Icons.wine_bar_outlined, 'Cam şişe ve kavanozlar (kapakları ayrı)', 'Ampul, ayna, pencere camı, seramik, kırık bardak'),
  'ambalaj': BinKind('Ambalaj atığı kumbarası', Icons.local_drink_outlined, 'Pet şişe, plastik ve metal ambalaj, içecek kutusu, karton kutu', 'Yemek artığı, ıslak mendil, pil, cam'),
  'kagit': BinKind('Kâğıt kumbarası', Icons.description_outlined, 'Gazete, dergi, kâğıt, kuru karton', 'Yağlı pizza kutusu, peçete, ıslak kâğıt'),
  'pil': BinKind('Atık pil kutusu', Icons.battery_alert_outlined, 'Kullanılmış kalem ve düğme piller', 'Şişmiş veya akan pil (yetkiliye teslim edin), diğer atıklar'),
  'tekstil': BinKind('Tekstil kumbarası', Icons.checkroom_outlined, 'Temiz kıyafet, ayakkabı, çanta (poşet içinde)', 'Islak veya kirli tekstil'),
  'yag': BinKind('Atık yağ noktası', Icons.opacity, 'Soğumuş kızartma yağı (kapalı şişede)', 'Motor yağı, yağ karışmış başka atık'),
  'karma': BinKind('Geri dönüşüm kumbarası', Icons.recycling, 'Ambalaj, kâğıt, plastik ve metal geri dönüştürülebilir atıklar', 'Organik atık, ıslak mendil, pil, elektronik'),
};

BinKind binKindOf(String k) => binKinds[k] ?? binKinds['karma']!;

// ---- okuyucu

/// Okunan gecerli QR'i geri dondurur.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final MobileScannerController _c = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _done = false;
  String? _warning;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final b in capture.barcodes) {
      final t = QrTarget.parse(b.rawValue);
      if (t != null) {
        _done = true;
        Navigator.pop(context, t);
        return;
      }
    }
    setState(() => _warning = 'Bu bir Yeşil İz QR kodu değil.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR okut'), actions: [
        IconButton(tooltip: 'Fener', onPressed: () => _c.toggleTorch(), icon: const Icon(Icons.flash_on)),
      ]),
      body: Stack(children: [
        MobileScanner(
          controller: _c,
          onDetect: _onDetect,
          errorBuilder: (context, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Kamera açılamadı. Uygulamaya kamera izni verin.\n(${error.errorCode.name})', textAlign: TextAlign.center),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(18)),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 32,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
            child: Text(
              _warning ?? 'Kumbaradaki veya kafedeki Yeşil İz QR kodunu çerçeveye getir.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ]),
    );
  }
}

// ---- etiket

/// Yazdirilabilir QR etiketi
class QrLabel extends StatelessWidget {
  const QrLabel({super.key, required this.target, required this.title, required this.subtitle});
  final QrTarget target;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF21865B), width: 2)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('♻️ Yeşil İz Ankara ile okut', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF1B5E20))),
        const SizedBox(height: 8),
        QrImageView(data: target.encode(), size: 220, backgroundColor: Colors.white, errorCorrectionLevel: QrErrorCorrectLevel.M),
        const SizedBox(height: 8),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black)),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    );
  }
}

class QrLabelScreen extends StatelessWidget {
  const QrLabelScreen({super.key, required this.target, required this.title, required this.subtitle});
  final QrTarget target;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR etiketi')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        QrLabel(target: target, title: title, subtitle: subtitle),
        const SizedBox(height: 16),
        const Text(
          'Yazdırmak için ekran görüntüsü alabilirsin. Başka bir telefonla bu ekranı okutarak da deneyebilirsin.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 8),
        SelectableText(target.encode(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.black45)),
      ]),
    );
  }
}
