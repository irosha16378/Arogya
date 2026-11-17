import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/sensor_data.dart';
import '../services/ble_service.dart';

/// Provider bridging BLE hardware events with the Flutter UI
class BleProvider extends ChangeNotifier {
  final BleService _bleService = BleService();

  BleConnectionStatus _status = BleConnectionStatus.disconnected;
  BleConnectionStatus get status => _status;

  SensorData _currentData = SensorData.empty();
  SensorData get currentData => _currentData;

  final List<SensorData> _history = [];
  List<SensorData> get history => List.unmodifiable(_history);

  final List<ScanResult> _devices = [];
  List<ScanResult> get devices => List.unmodifiable(_devices);

  final List<String> _packetLogs = [];
  List<String> get packetLogs => List.unmodifiable(_packetLogs);

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  BluetoothDevice? get connectedDevice => _bleService.connectedDevice;
  bool get isSimulatorMode => _bleService.isSimulatorMode;

  String get connectedDeviceName {
    if (isSimulatorMode) return 'Arogya Demo Unit';
    if (connectedDevice != null) {
      if (connectedDevice!.platformName.isNotEmpty) {
        return connectedDevice!.platformName;
      }
      return connectedDevice!.remoteId.str;
    }
    return 'Disconnected';
  }

  // Stream Subscriptions
  StreamSubscription<BleConnectionStatus>? _statusSub;
  StreamSubscription<SensorData>? _dataSub;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<bool>? _isScanningSub;
  StreamSubscription<String>? _logSub;

  BleProvider() {
    _initListeners();
  }

  void _initListeners() {
    // 1. Connection status stream
    _statusSub = _bleService.connectionStatusStream.listen((newStatus) {
      _status = newStatus;
      if (newStatus == BleConnectionStatus.connected) {
        _errorMessage = null;
      }
      notifyListeners();
    });

    // 2. Real-time sensor telemetry
    _dataSub = _bleService.sensorDataStream.listen((data) {
      _currentData = data;
      _history.add(data);
      // Keep last 40 telemetry points for smooth real-time sparkline graph
      if (_history.length > 40) {
        _history.removeAt(0);
      }
      notifyListeners();
    });

    // 3. BLE Scan results
    _scanSub = _bleService.scanResults.listen((results) {
      _devices.clear();
      _devices.addAll(results);
      // Sort: Arogya devices first, then by signal strength (RSSI)
      _devices.sort((a, b) {
        final aName = a.device.platformName.toLowerCase();
        final bName = b.device.platformName.toLowerCase();
        final aIsArogya = aName.contains('arogya');
        final bIsArogya = bName.contains('arogya');
        if (aIsArogya && !bIsArogya) return -1;
        if (!aIsArogya && bIsArogya) return 1;
        return b.rssi.compareTo(a.rssi);
      });
      notifyListeners();
    });

    // 4. Scanning flag
    _isScanningSub = FlutterBluePlus.isScanning.listen((scanning) {
      _isScanning = scanning;
      notifyListeners();
    });

    // 5. Raw packet logs
    _logSub = _bleService.rawPacketLogsStream.listen((log) {
      _packetLogs.add('[${DateTime.now().toIso8601String().substring(11, 19)}] $log');
      if (_packetLogs.length > 100) {
        _packetLogs.removeAt(0);
      }
      notifyListeners();
    });
  }

  /// Start BLE scanning
  Future<void> startScan() async {
    _errorMessage = null;
    try {
      await _bleService.startScan();
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
    }
  }

  /// Stop BLE scanning
  Future<void> stopScan() async {
    await _bleService.stopScan();
  }

  /// Connect to chosen device
  Future<void> connect(BluetoothDevice device) async {
    _errorMessage = null;
    notifyListeners();
    try {
      await _bleService.connectToDevice(device);
    } catch (e) {
      _errorMessage = 'Failed to connect: $e';
      notifyListeners();
    }
  }

  /// Disconnect from current device
  Future<void> disconnect() async {
    await _bleService.disconnect();
    _currentData = SensorData.empty();
    _history.clear();
    notifyListeners();
  }

  /// Toggle Demo / Simulator Mode
  void toggleSimulator() {
    if (_bleService.isSimulatorMode) {
      _bleService.stopSimulator();
      _status = BleConnectionStatus.disconnected;
    } else {
      _bleService.startSimulator();
      _status = BleConnectionStatus.connected;
    }
    notifyListeners();
  }

  /// Enable Bluetooth adapter
  Future<void> enableBluetooth() async {
    await _bleService.requestTurnOnBluetooth();
  }

  void clearLogs() {
    _packetLogs.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _dataSub?.cancel();
    _scanSub?.cancel();
    _isScanningSub?.cancel();
    _logSub?.cancel();
    _bleService.dispose();
    super.dispose();
  }
}
