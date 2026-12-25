import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sensor_reading.dart';

class MockDataService {
  MockDataService(this._prefs) {
    final saved = _prefs.getStringList('history');
    _history =
        saved?.map((row) => SensorReading.fromJson(jsonDecode(row))).toList() ??
        _buildInitialHistory();
  }

  final SharedPreferences _prefs;
  bool get autoReconnect => _prefs.getBool('auto') ?? true;
  bool get shouldResume =>
      autoReconnect && (_prefs.getBool('connected') ?? false);
  Future<bool> setAutoReconnect(bool value) => _prefs.setBool('auto', value);
  Future<bool> setConnected(bool value) => _prefs.setBool('connected', value);

  Future<bool> save(SensorReading reading) => _update([reading, ..._history]);
  Future<bool> delete(SensorReading reading) =>
      _update([..._history]..remove(reading));

  Future<bool> _update(List<SensorReading> entries) async {
    try {
      if (!await _prefs.setStringList(
        'history',
        entries.map((r) => jsonEncode(r.toJson())).toList(),
      )) {
        return false;
      }
      _history = entries;
      return true;
    } catch (_) {
      return false;
    }
  }

  MockScenario scenario = MockScenario.safe;
  SensorReading _baseline = _safeReading();

  final Random _random = Random();
  final StreamController<SensorReading> _controller =
      StreamController<SensorReading>.broadcast();

  Timer? _timer;
  late List<SensorReading> _history;
  SensorReading _current = _safeReading();

  Stream<SensorReading> get stream => _controller.stream;
  SensorReading get current => _current;
  List<SensorReading> get history => List.unmodifiable(_history);

  void start() {
    _timer ??= Timer.periodic(const Duration(milliseconds: 1500), (_) {
      _current = _current.copyWith(
        tds: _jitter(_baseline.tds, 2.2, 40, 900),
        mq3: _jitter(_baseline.mq3, 32, 1500, 4200),
        mq135: _jitter(_baseline.mq135, 14, 250, 1000),
        timestamp: DateTime.now(),
      );
      _controller.add(_current);
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void selectScenario(MockScenario scenario) {
    final reading = switch (scenario) {
      MockScenario.safe => _safeReading(),
      MockScenario.warning => _warningReading(),
      MockScenario.alcoholDetected => _alcoholReading(),
    };

    _current = reading;
    this.scenario = scenario;
    _baseline = reading;
    _controller.add(reading);
  }

  double _jitter(double value, double amount, double minimum, double maximum) {
    final adjusted = value + (_random.nextDouble() - 0.5) * amount;
    return adjusted.clamp(minimum, maximum).toDouble();
  }

  static SensorReading _safeReading() {
    return SensorReading(
      tds: 125,
      mq3: 2050,
      mq135: 410,
      status: QualityStatus.safe,
      confidence: 96,
      timestamp: DateTime.now(),
      sampleLabel: 'Fresh water',
      message:
          'Demo readings are within range. This simulation cannot confirm safety.',
    );
  }

  static SensorReading _warningReading() {
    return SensorReading(
      tds: 520,
      mq3: 2450,
      mq135: 690,
      status: QualityStatus.warning,
      confidence: 91,
      timestamp: DateTime.now(),
      sampleLabel: 'Mineral water',
      message: 'Elevated readings detected. Recheck the sample before use.',
    );
  }

  static SensorReading _alcoholReading() {
    return SensorReading(
      tds: 180,
      mq3: 3900,
      mq135: 780,
      status: QualityStatus.contaminated,
      confidence: 98,
      timestamp: DateTime.now(),
      sampleLabel: 'Suspicious liquid',
      message: 'Alcohol vapor or adulteration detected. Do not consume.',
    );
  }

  List<SensorReading> _buildInitialHistory() {
    final now = DateTime.now();
    return [
      _safeReading().copyWith(
        timestamp: now.subtract(const Duration(minutes: 18)),
        sampleLabel: 'Drinking water',
      ),
      _warningReading().copyWith(
        timestamp: now.subtract(const Duration(hours: 1, minutes: 5)),
        sampleLabel: 'Bottled sample',
      ),
      _alcoholReading().copyWith(
        timestamp: now.subtract(const Duration(hours: 3, minutes: 12)),
        sampleLabel: 'Unknown liquid',
      ),
    ];
  }

  void dispose() {
    stop();
    _controller.close();
  }

  // Future BLE integration:
  // Replace the timer with a BLE notification stream that parses
  // "TDS:125.50,MQ3:2050,MQ135:410" into SensorReading values.

  // Future ML API integration:
  // POST parsed sensor values to the FastAPI/Flask endpoint and map the
  // response (status, confidence, message) into SensorReading.
}
