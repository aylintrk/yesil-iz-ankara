// Konum ve fotoğraf yardımcıları (birden çok ekran kullanır).
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

Future<Position> getCurrentPosition() async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) throw Exception('Konum servisleri kapalı. Telefon ayarlarından GPS’i açın.');
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
  if (permission == LocationPermission.denied) throw Exception('Konum izni verilmedi.');
  if (permission == LocationPermission.deniedForever) throw Exception('Konum izni kalıcı olarak reddedilmiş. Uygulama ayarlarından izin verin.');
  return Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
}

Future<String?> pickAndStorePhoto(ImageSource source) async {
  final picker = ImagePicker();
  final file = await picker.pickImage(source: source, imageQuality: 82, maxWidth: 1800);
  if (file == null) return null;
  final directory = await getApplicationDocumentsDirectory();
  final extension = file.path.contains('.') ? file.path.split('.').last : 'jpg';
  final destination = '${directory.path}/yesil_iz_${DateTime.now().microsecondsSinceEpoch}.$extension';
  final copied = await File(file.path).copy(destination);
  return copied.path;
}
