// Vatandaş sorun bildirimleri (taşmış kutu, kirlilik vb.). Şimdilik telefonda saklanır.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Map<String, IconData> reportCategories = {
  'Taşmış / dolu kutu': Icons.delete_sweep_outlined,
  'Kırık / hasarlı kutu': Icons.broken_image_outlined,
  'Kumbaraya yanlış atık': Icons.do_not_disturb_on_outlined,
  'Kumbara eksik / yok': Icons.add_location_alt_outlined,
  'Çevre kirliliği': Icons.warning_amber_outlined,
  'Yeşil alan sorunu': Icons.park_outlined,
  'Diğer': Icons.more_horiz,
};

class Report {
  Report({
    required this.id,
    required this.category,
    required this.lat,
    required this.lon,
    required this.createdAt,
    this.note = '',
    this.photoPath,
    this.resolved = false,
  });

  final String id;
  final String category;
  final double lat;
  final double lon;
  final DateTime createdAt;
  final String note;
  final String? photoPath;
  final bool resolved;

  Report copyWith({bool? resolved}) => Report(
        id: id,
        category: category,
        lat: lat,
        lon: lon,
        createdAt: createdAt,
        note: note,
        photoPath: photoPath,
        resolved: resolved ?? this.resolved,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'lat': lat,
        'lon': lon,
        'createdAt': createdAt.toIso8601String(),
        'note': note,
        'photoPath': photoPath,
        'resolved': resolved,
      };

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        id: j['id'] as String,
        category: j['category'] as String,
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
        createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
        note: (j['note'] as String?) ?? '',
        photoPath: j['photoPath'] as String?,
        resolved: (j['resolved'] as bool?) ?? false,
      );
}

class ReportStore {
  static const _key = 'yesil_iz_reports_v1';

  static Future<List<Report>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => Report.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<Report> reports) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(reports.map((r) => r.toJson()).toList()));
  }
}
