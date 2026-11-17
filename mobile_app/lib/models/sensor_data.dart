import 'package:flutter/material.dart';

/// Represents parsed real-time telemetry from the Arogya ESP32 inspection device.
///
/// Typical raw packet format received from BLE:
/// `"TDS:125.50,MQ3:200,MQ135:450"`
class SensorData {
  final double tds; // Total Dissolved Solids in ppm
  final double mq3; // Alcohol / Purity sensor (analog / ppm index)
  final double mq135; // Air / Gas quality sensor (ppm / AQI index)
  final DateTime timestamp;
  final String rawString;

  const SensorData({
    required this.tds,
    required this.mq3,
    required this.mq135,
    required this.timestamp,
    required this.rawString,
  });

  /// Factory constructor to create an initial or idle data state
  factory SensorData.empty() {
    return SensorData(
      tds: 0.0,
      mq3: 0.0,
      mq135: 0.0,
      timestamp: DateTime.now(),
      rawString: 'No data received yet',
    );
  }

  /// Parses comma-separated key:value strings such as:
  /// `"TDS:125.50,MQ3:200,MQ135:450"`
  ///
  /// Resilient to trailing whitespace, newlines, and out-of-order keys.
  factory SensorData.fromString(String raw, {SensorData? previous}) {
    final cleaned = raw.replaceAll(RegExp(r'[\r\n]'), '').trim();
    double parsedTds = previous?.tds ?? 0.0;
    double parsedMq3 = previous?.mq3 ?? 0.0;
    double parsedMq135 = previous?.mq135 ?? 0.0;

    final parts = cleaned.split(',');
    for (final part in parts) {
      final keyValue = part.split(':');
      if (keyValue.length == 2) {
        final key = keyValue[0].trim().toUpperCase();
        final value = double.tryParse(keyValue[1].trim());
        if (value != null) {
          switch (key) {
            case 'TDS':
              parsedTds = value;
              break;
            case 'MQ3':
            case 'MQ-3':
              parsedMq3 = value;
              break;
            case 'MQ135':
            case 'MQ-135':
              parsedMq135 = value;
              break;
          }
        }
      }
    }

    return SensorData(
      tds: parsedTds,
      mq3: parsedMq3,
      mq135: parsedMq135,
      timestamp: DateTime.now(),
      rawString: cleaned,
    );
  }

  // ================= TDS STATUS HELPERS =================
  /// TDS Health Status description
  String get tdsStatusLabel {
    if (tds <= 0) return 'Measuring...';
    if (tds < 150) return 'Ideal Drinking Water';
    if (tds < 300) return 'Good & Safe Water';
    if (tds < 600) return 'Fair / High Minerals';
    if (tds < 900) return 'Poor / Brackish';
    return 'Critical / Not Potable';
  }

  Color get tdsStatusColor {
    if (tds <= 0) return Colors.grey;
    if (tds < 300) return const Color(0xFF10B981); // Emerald Green (Safe)
    if (tds < 600) return const Color(0xFFF59E0B); // Amber Yellow (Warning)
    return const Color(0xFFEF4444); // Crimson Red (Hazard)
  }

  bool get isTdsSafe => tds > 0 && tds < 300;

  // ================= MQ-3 (PURITY / ALCOHOL) HELPERS =================
  String get mq3StatusLabel {
    if (mq3 <= 0) return 'Analyzing...';
    if (mq3 < 200) return 'Pure / Safe';
    if (mq3 < 450) return 'Trace Vapors Detected';
    return 'High Alcohol / VOC Alert';
  }

  Color get mq3StatusColor {
    if (mq3 <= 0) return Colors.grey;
    if (mq3 < 200) return const Color(0xFF10B981); // Safe
    if (mq3 < 450) return const Color(0xFFF59E0B); // Warning
    return const Color(0xFFEF4444); // Danger
  }

  bool get isMq3Safe => mq3 > 0 && mq3 < 200;

  // ================= MQ-135 (AIR QUALITY) HELPERS =================
  String get mq135StatusLabel {
    if (mq135 <= 0) return 'Sampling...';
    if (mq135 < 350) return 'Excellent Air Quality';
    if (mq135 < 600) return 'Good / Normal';
    if (mq135 < 850) return 'Moderate Pollution';
    return 'Hazardous Air Quality';
  }

  Color get mq135StatusColor {
    if (mq135 <= 0) return Colors.grey;
    if (mq135 < 600) return const Color(0xFF10B981); // Safe
    if (mq135 < 850) return const Color(0xFFF59E0B); // Warning
    return const Color(0xFFEF4444); // Danger
  }

  bool get isMq135Safe => mq135 > 0 && mq135 < 600;

  /// Overall composite health index
  bool get isOverallSafe => isTdsSafe && isMq3Safe && isMq135Safe;

  SensorData copyWith({
    double? tds,
    double? mq3,
    double? mq135,
    DateTime? timestamp,
    String? rawString,
  }) {
    return SensorData(
      tds: tds ?? this.tds,
      mq3: mq3 ?? this.mq3,
      mq135: mq135 ?? this.mq135,
      timestamp: timestamp ?? this.timestamp,
      rawString: rawString ?? this.rawString,
    );
  }
}
