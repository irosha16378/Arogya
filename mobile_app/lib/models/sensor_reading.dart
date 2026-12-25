enum QualityStatus { safe, warning, contaminated }

enum MockScenario { safe, warning, alcoholDetected }

class SensorReading {
  const SensorReading({
    required this.tds,
    required this.mq3,
    required this.mq135,
    required this.status,
    required this.confidence,
    required this.timestamp,
    required this.sampleLabel,
    required this.message,
  });

  final double tds;
  final double mq3;
  final double mq135;
  final QualityStatus status;
  final double confidence;
  final DateTime timestamp;
  final String sampleLabel;
  final String message;

  Map<String, dynamic> toJson() => {
    'tds': tds,
    'mq3': mq3,
    'mq135': mq135,
    'status': status.name,
    'confidence': confidence,
    'time': timestamp.toUtc().toIso8601String(),
    'label': sampleLabel,
    'message': message,
  };

  factory SensorReading.fromJson(Map<String, dynamic> data) => SensorReading(
    tds: data['tds'],
    mq3: data['mq3'],
    mq135: data['mq135'],
    status: QualityStatus.values.byName(data['status']),
    confidence: data['confidence'],
    timestamp: DateTime.parse(data['time']).toLocal(),
    sampleLabel: data['label'],
    message: data['message'],
  );

  SensorReading copyWith({
    double? tds,
    double? mq3,
    double? mq135,
    QualityStatus? status,
    double? confidence,
    DateTime? timestamp,
    String? sampleLabel,
    String? message,
  }) {
    return SensorReading(
      tds: tds ?? this.tds,
      mq3: mq3 ?? this.mq3,
      mq135: mq135 ?? this.mq135,
      status: status ?? this.status,
      confidence: confidence ?? this.confidence,
      timestamp: timestamp ?? this.timestamp,
      sampleLabel: sampleLabel ?? this.sampleLabel,
      message: message ?? this.message,
    );
  }

  String get statusLabel {
    switch (status) {
      case QualityStatus.safe:
        return 'SAFE';
      case QualityStatus.warning:
        return 'WARNING';
      case QualityStatus.contaminated:
        return 'CONTAMINATED';
    }
  }
}
