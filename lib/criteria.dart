import 'models.dart';

const Map<String, int> categoryWeights = {
  'Enerji ve iklim': 20,
  'Su yönetimi': 15,
  'Atık yönetimi': 15,
  'Doğa ve biyoçeşitlilik': 15,
  'Ulaşım ve hava': 10,
  'Sosyal erişilebilirlik': 10,
  'Ekonomik dayanıklılık': 5,
  'Yönetim ve şeffaflık': 10,
};

const Map<String, String> objectTypeNames = {
  'building': 'Bina',
  'business': 'İşletme',
  'bus': 'Otobüs / araç',
  'park': 'Park / yeşil alan',
  'stop': 'Toplu taşıma durağı',
  'institution': 'Kamu kurumu',
  'infrastructure': 'Şehir altyapısı',
  'other': 'Diğer',
};

const Map<String, List<Criterion>> criteriaByType = {
  'building': [
    Criterion(id: 'b1', category: 'Enerji ve iklim', question: 'Binada ısı yalıtımı bulunuyor mu?'),
    Criterion(id: 'b2', category: 'Enerji ve iklim', question: 'Enerji tasarruflu aydınlatma kullanılıyor mu?'),
    Criterion(id: 'b3', category: 'Enerji ve iklim', question: 'Yenilenebilir enerji kullanımı var mı?'),
    Criterion(id: 'b4', category: 'Su yönetimi', question: 'Su tasarruflu armatürler kullanılıyor mu?'),
    Criterion(id: 'b5', category: 'Su yönetimi', question: 'Yağmur suyu toplama veya yeniden kullanım sistemi var mı?'),
    Criterion(id: 'b6', category: 'Atık yönetimi', question: 'Atıklar kaynağında ayrıştırılıyor mu?'),
    Criterion(id: 'b7', category: 'Atık yönetimi', question: 'Geri dönüşüm noktaları erişilebilir mi?'),
    Criterion(id: 'b8', category: 'Doğa ve biyoçeşitlilik', question: 'Çevresinde bitkilendirilmiş veya yeşil alan bulunuyor mu?'),
    Criterion(id: 'b9', category: 'Doğa ve biyoçeşitlilik', question: 'Yerel bitki türleri tercih ediliyor mu?'),
    Criterion(id: 'b10', category: 'Ulaşım ve hava', question: 'Toplu taşımaya yaya erişimi kolay mı?'),
    Criterion(id: 'b11', category: 'Sosyal erişilebilirlik', question: 'Engelli bireyler binaya erişebiliyor mu?'),
    Criterion(id: 'b12', category: 'Sosyal erişilebilirlik', question: 'Gün ışığı ve yeterli havalandırma sağlanıyor mu?'),
    Criterion(id: 'b13', category: 'Ekonomik dayanıklılık', question: 'Yapı ve ekipmanlar düzenli bakım görüyor mu?'),
    Criterion(id: 'b14', category: 'Yönetim ve şeffaflık', question: 'Enerji ve su tüketimi düzenli takip ediliyor mu?'),
  ],
  'business': [
    Criterion(id: 's1', category: 'Enerji ve iklim', question: 'Enerji verimli cihaz ve aydınlatma kullanılıyor mu?'),
    Criterion(id: 's2', category: 'Enerji ve iklim', question: 'Gereksiz enerji tüketimi önleniyor mu?'),
    Criterion(id: 's3', category: 'Su yönetimi', question: 'Su tasarrufu sağlayan uygulamalar var mı?'),
    Criterion(id: 's4', category: 'Su yönetimi', question: 'Su tüketimi veya kaçakları takip ediliyor mu?'),
    Criterion(id: 's5', category: 'Atık yönetimi', question: 'Atıklar türlerine göre ayrıştırılıyor mu?'),
    Criterion(id: 's6', category: 'Atık yönetimi', question: 'Tek kullanımlık ambalaj/plastik azaltılıyor mu?'),
    Criterion(id: 's7', category: 'Atık yönetimi', question: 'Organik veya ürün atıkları azaltılıyor/değerlendiriliyor mu?'),
    Criterion(id: 's8', category: 'Doğa ve biyoçeşitlilik', question: 'İşletme çevresindeki yeşil alanı koruyor mu?'),
    Criterion(id: 's9', category: 'Ulaşım ve hava', question: 'Toplu taşıma veya bisikletle erişim destekleniyor mu?'),
    Criterion(id: 's10', category: 'Sosyal erişilebilirlik', question: 'Engelli müşteriler için erişim sağlanıyor mu?'),
    Criterion(id: 's11', category: 'Ekonomik dayanıklılık', question: 'Yerel veya sürdürülebilir tedarik tercih ediliyor mu?'),
    Criterion(id: 's12', category: 'Yönetim ve şeffaflık', question: 'Çevre hedefleri ve uygulamaları çalışanlarla paylaşılıyor mu?'),
  ],
  'bus': [
    Criterion(id: 'o1', category: 'Enerji ve iklim', question: 'Araç enerji/yakıt verimliliği için takip ediliyor mu?'),
    Criterion(id: 'o2', category: 'Enerji ve iklim', question: 'Araç türü ve enerji kaynağına ilişkin bilgi mevcut mu?'),
    Criterion(id: 'o3', category: 'Atık yönetimi', question: 'Araç bakımından çıkan atıklar uygun yönetiliyor mu?'),
    Criterion(id: 'o4', category: 'Doğa ve biyoçeşitlilik', question: 'Araç güzergâhı hassas doğal alanlara etkisini azaltacak şekilde planlanmış mı?'),
    Criterion(id: 'o5', category: 'Ulaşım ve hava', question: 'Hat, toplu taşıma ihtiyacına ve aktarma noktalarına hizmet ediyor mu?'),
    Criterion(id: 'o6', category: 'Ulaşım ve hava', question: 'Yolcu kapasitesi ve sefer planlaması verimli mi?'),
    Criterion(id: 'o7', category: 'Sosyal erişilebilirlik', question: 'Alçak taban, rampa veya erişilebilir biniş imkânı var mı?'),
    Criterion(id: 'o8', category: 'Sosyal erişilebilirlik', question: 'Görsel/işitsel yolcu bilgilendirmesi bulunuyor mu?'),
    Criterion(id: 'o9', category: 'Ekonomik dayanıklılık', question: 'Araçların düzenli bakım ve ömür yönetimi yapılıyor mu?'),
    Criterion(id: 'o10', category: 'Yönetim ve şeffaflık', question: 'Enerji tüketimi ve hizmet performansı ölçülüyor mu?'),
  ],
  'park': [
    Criterion(id: 'p1', category: 'Enerji ve iklim', question: 'Park aydınlatması enerji verimli mi?'),
    Criterion(id: 'p2', category: 'Su yönetimi', question: 'Sulama sistemi suyu verimli kullanıyor mu?'),
    Criterion(id: 'p3', category: 'Su yönetimi', question: 'Yağmur suyunun toprağa sızmasına imkân tanınıyor mu?'),
    Criterion(id: 'p4', category: 'Atık yönetimi', question: 'Atık ve geri dönüşüm kutuları bulunuyor mu?'),
    Criterion(id: 'p5', category: 'Doğa ve biyoçeşitlilik', question: 'Ağaç ve bitki çeşitliliği destekleniyor mu?'),
    Criterion(id: 'p6', category: 'Doğa ve biyoçeşitlilik', question: 'Yerel bitkiler ve canlı yaşam alanları korunuyor mu?'),
    Criterion(id: 'p7', category: 'Doğa ve biyoçeşitlilik', question: 'Beton yerine geçirgen/doğal yüzeyler kullanılıyor mu?'),
    Criterion(id: 'p8', category: 'Ulaşım ve hava', question: 'Park güvenli yaya ve bisiklet bağlantılarına sahip mi?'),
    Criterion(id: 'p9', category: 'Sosyal erişilebilirlik', question: 'Park engelli bireyler için erişilebilir mi?'),
    Criterion(id: 'p10', category: 'Sosyal erişilebilirlik', question: 'Farklı yaş grupları için güvenli kullanım sağlanıyor mu?'),
    Criterion(id: 'p11', category: 'Ekonomik dayanıklılık', question: 'Bakım ve sulama kaynakları verimli kullanılıyor mu?'),
    Criterion(id: 'p12', category: 'Yönetim ve şeffaflık', question: 'Bakım ve çevre yönetimi düzenli yapılıyor mu?'),
  ],
  'stop': [
    Criterion(id: 'd1', category: 'Enerji ve iklim', question: 'Durak aydınlatması enerji verimli mi?'),
    Criterion(id: 'd2', category: 'Atık yönetimi', question: 'Atık kutusu veya çevre temizliği uygulaması var mı?'),
    Criterion(id: 'd3', category: 'Doğa ve biyoçeşitlilik', question: 'Durak çevresindeki ağaç ve yeşil alan korunuyor mu?'),
    Criterion(id: 'd4', category: 'Ulaşım ve hava', question: 'Durak yaya yolları ve diğer ulaşım türleriyle bağlantılı mı?'),
    Criterion(id: 'd5', category: 'Ulaşım ve hava', question: 'Hat ve sefer bilgileri kolay anlaşılır mı?'),
    Criterion(id: 'd6', category: 'Sosyal erişilebilirlik', question: 'Durak tekerlekli sandalye erişimine uygun mu?'),
    Criterion(id: 'd7', category: 'Sosyal erişilebilirlik', question: 'Güneş ve yağmurdan korunma sağlıyor mu?'),
    Criterion(id: 'd8', category: 'Yönetim ve şeffaflık', question: 'Durak bakımı ve arıza bildirimi düzenli işliyor mu?'),
  ],
  'institution': [
    Criterion(id: 'k1', category: 'Enerji ve iklim', question: 'Enerji verimli aydınlatma ve cihazlar kullanılıyor mu?'),
    Criterion(id: 'k2', category: 'Enerji ve iklim', question: 'Yenilenebilir enerji veya enerji tasarrufu uygulaması var mı?'),
    Criterion(id: 'k3', category: 'Su yönetimi', question: 'Su tasarrufu ve kaçak kontrolü yapılıyor mu?'),
    Criterion(id: 'k4', category: 'Atık yönetimi', question: 'Atık ayrıştırma ve geri dönüşüm uygulanıyor mu?'),
    Criterion(id: 'k5', category: 'Doğa ve biyoçeşitlilik', question: 'Yerleşke yeşil alanları korunuyor mu?'),
    Criterion(id: 'k6', category: 'Ulaşım ve hava', question: 'Toplu taşıma ile erişim kolay mı?'),
    Criterion(id: 'k7', category: 'Sosyal erişilebilirlik', question: 'Hizmet alanları erişilebilir ve kapsayıcı mı?'),
    Criterion(id: 'k8', category: 'Ekonomik dayanıklılık', question: 'Bakım ve kaynak planlaması uzun vadeli mi?'),
    Criterion(id: 'k9', category: 'Yönetim ve şeffaflık', question: 'Çevresel performans düzenli raporlanıyor mu?'),
  ],
  'infrastructure': [
    Criterion(id: 'a1', category: 'Enerji ve iklim', question: 'Altyapı enerji verimli biçimde işletiliyor mu?'),
    Criterion(id: 'a2', category: 'Su yönetimi', question: 'Yağmur suyu ve taşkın yönetimi yeterli mi?'),
    Criterion(id: 'a3', category: 'Atık yönetimi', question: 'Bakım ve inşaat atıkları uygun yönetiliyor mu?'),
    Criterion(id: 'a4', category: 'Doğa ve biyoçeşitlilik', question: 'Doğal alanlara ve ağaçlara verilen etki azaltılmış mı?'),
    Criterion(id: 'a5', category: 'Doğa ve biyoçeşitlilik', question: 'Geçirgen yüzeyler veya yeşil altyapı kullanılıyor mu?'),
    Criterion(id: 'a6', category: 'Ulaşım ve hava', question: 'Yaya ve bisiklet güvenliği destekleniyor mu?'),
    Criterion(id: 'a7', category: 'Sosyal erişilebilirlik', question: 'Herkes için güvenli ve erişilebilir mi?'),
    Criterion(id: 'a8', category: 'Yönetim ve şeffaflık', question: 'Bakım, güvenlik ve performans izleniyor mu?'),
  ],
  'other': [
    Criterion(id: 'x1', category: 'Enerji ve iklim', question: 'Enerji tüketimini azaltan uygulamalar var mı?'),
    Criterion(id: 'x2', category: 'Su yönetimi', question: 'Su tasarrufu sağlayan uygulamalar var mı?'),
    Criterion(id: 'x3', category: 'Atık yönetimi', question: 'Atık azaltma ve ayrıştırma yapılıyor mu?'),
    Criterion(id: 'x4', category: 'Doğa ve biyoçeşitlilik', question: 'Doğaya ve canlı yaşamına etkisi azaltılıyor mu?'),
    Criterion(id: 'x5', category: 'Ulaşım ve hava', question: 'Ulaşım ve hava kirliliği etkisi azaltılıyor mu?'),
    Criterion(id: 'x6', category: 'Sosyal erişilebilirlik', question: 'Farklı kullanıcılar için erişilebilir mi?'),
    Criterion(id: 'x7', category: 'Ekonomik dayanıklılık', question: 'Uzun ömürlü ve bakımı yapılabilir mi?'),
    Criterion(id: 'x8', category: 'Yönetim ve şeffaflık', question: 'Performansı izleniyor ve geliştiriliyor mu?'),
  ],
};

List<Criterion> criteriaFor(String type) => criteriaByType[type] ?? criteriaByType['other']!;

String scoreLabel(double? score) {
  if (score == null) return 'Henüz değerlendirilmedi';
  if (score < 40) return 'Geliştirilmeli';
  if (score < 60) return 'Başlangıç';
  if (score < 75) return 'İyi';
  if (score < 90) return 'Çok iyi';
  return 'Örnek uygulama';
}

({double? score, double coverage, Map<String, double> categories}) calculateScore(
  String type,
  Map<String, int?> answers,
) {
  final criteria = criteriaFor(type);
  final categoryTotals = <String, List<int>>{};
  var answered = 0;
  for (final criterion in criteria) {
    final value = answers[criterion.id];
    if (value != null && value >= 0 && value <= 4) {
      categoryTotals.putIfAbsent(criterion.category, () => []).add(value);
      answered++;
    }
  }
  final categoryScores = <String, double>{};
  var weightedSum = 0.0;
  var weightSum = 0.0;
  for (final entry in categoryTotals.entries) {
    final average = entry.value.reduce((a, b) => a + b) / entry.value.length;
    final normalized = average / 4 * 100;
    categoryScores[entry.key] = normalized;
    final weight = categoryWeights[entry.key] ?? 0;
    weightedSum += normalized * weight;
    weightSum += weight;
  }
  return (
    score: weightSum == 0 ? null : weightedSum / weightSum,
    coverage: criteria.isEmpty ? 0 : answered / criteria.length * 100,
    categories: categoryScores,
  );
}
