import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/sensor_data.dart';

/// Connection state abstraction for UI consumption
enum BleConnectionStatus {
  disconnected,
  scanning,
  connecting,
  connected,
  disconnecting,
  error,
}

/// Production BLE Manager for the Arogya ESP32 Environmental & Water Quality Device
class BleService {
  // Singleton pattern for centralized BLE hardware management
  static final BleService _instance = BleService._internal();
  factory BleService() => _instance;
  BleService._internal();

  // Streams & Controllers
  final _sensorDataController = StreamController<SensorData>.broadcast();
  Stream<SensorData> get sensorDataStream => _sensorDataController.stream;

  final _connectionStatusController =
      StreamController<BleConnectionStatus>.broadcast();
  Stream<BleConnectionStatus> get connectionStatusStream =>
      _connectionStatusController.stream;

  final _rawPacketLogsController = StreamController<String>.broadcast();
  Stream<String> get rawPacketLogsStream => _rawPacketLogsController.stream;

  // Active State
  BleConnectionStatus _currentStatus = BleConnectionStatus.disconnected;
  BleConnectionStatus get currentStatus => _currentStatus;

  BluetoothDevice? _connectedDevice;
  BluetoothDevice? get connectedDevice => _connectedDevice;

  BluetoothCharacteristic? _notifyCharacteristic;
  StreamSubscription<List<int>>? _charSubscription;
  StreamSubscription<BluetoothConnectionState>? _deviceStateSubscription;
  StreamSubscription<List<ScanResult>>? _scanSubscription;

  SensorData _latestData = SensorData.empty();
  SensorData get latestData => _latestData;

  // Buffer to handle fragmented BLE packets
  final StringBuffer _packetBuffer = StringBuffer();

  // Simulation mode for testing without hardware
  bool _isSimulatorMode = false;
  bool get isSimulatorMode => _isSimulatorMode;
  Timer? _simulatorTimer;
  double _simTds = 125.0;
  double _simMq3 = 140.0;
  double _simMq135 = 390.0;

  // ================= PERMISSION & ADAPTER STATE =================

  /// Requests all necessary Bluetooth and Location permissions gracefully across Android & iOS
  Future<bool> checkAndRequestPermissions() async {
    try {
      if (Platform.isAndroid) {
        // Android 12+ requires BLUETOOTH_SCAN and BLUETOOTH_CONNECT
        final scanStatus = await Permission.bluetoothScan.request();
        final connectStatus = await Permission.bluetoothConnect.request();
        final locationStatus = await Permission.locationWhenInUse.request();

        return (scanStatus.isGranted || scanStatus.isLimited) &&
            (connectStatus.isGranted || connectStatus.isLimited) &&
            (locationStatus.isGranted || locationStatus.isLimited);
      } else if (Platform.isIOS) {
        final bluetoothStatus = await Permission.bluetooth.request();
        return bluetoothStatus.isGranted || bluetoothStatus.isLimited;
      }
      return true;
    } catch (e) {
      debugPrint('[BLE] Permission request error: $e');
      return false;
    }
  }

  /// Checks if Bluetooth adapter is turned ON
  Future<bool> isBluetoothEnabled() async {
    try {
      final state = await FlutterBluePlus.adapterState.first;
      return state == BluetoothAdapterState.on;
    } catch (_) {
      return false;
    }
  }

  /// Prompts user to turn on Bluetooth on Android
  Future<void> requestTurnOnBluetooth() async {
    try {
      if (Platform.isAndroid) {
        await FlutterBluePlus.turnOn();
      }
    } catch (e) {
      debugPrint('[BLE] Turn on bluetooth error: $e');
    }
  }

  // ================= SCANNING =================

  /// Starts scanning for BLE devices.
  /// Automatically captures matching devices and all advertising peripherals.
  Future<void> startScan({Duration timeout = const Duration(seconds: 15)}) async {
    // If simulator mode is active, don't scan real hardware
    if (_isSimulatorMode) return;

    final permitted = await checkAndRequestPermissions();
    if (!permitted) {
      _setStatus(BleConnectionStatus.error);
      throw Exception('Bluetooth / Location permissions were denied');
    }

    final isEnabled = await isBluetoothEnabled();
    if (!isEnabled) {
      _setStatus(BleConnectionStatus.error);
      throw Exception('Bluetooth adapter is turned off. Please enable Bluetooth.');
    }

    try {
      _setStatus(BleConnectionStatus.scanning);

      // Stop any existing scan first
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }

      await FlutterBluePlus.startScan(
        timeout: timeout,
        androidUsesFineLocation: false,
      );

      // Listen to scan timeout completion
      FlutterBluePlus.isScanning.listen((isScanning) {
        if (!isScanning && _currentStatus == BleConnectionStatus.scanning) {
          _setStatus(BleConnectionStatus.disconnected);
        }
      });
    } catch (e) {
      _setStatus(BleConnectionStatus.error);
      debugPrint('[BLE] Start scan error: $e');
      rethrow;
    }
  }

  /// Stops an active BLE scan
  Future<void> stopScan() async {
    try {
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }
      if (_currentStatus == BleConnectionStatus.scanning) {
        _setStatus(BleConnectionStatus.disconnected);
      }
    } catch (e) {
      debugPrint('[BLE] Stop scan error: $e');
    }
  }

  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  // ================= CONNECT & DISCOVER =================

  /// Connects to the selected Bluetooth device
  Future<void> connectToDevice(BluetoothDevice device) async {
    // Stop simulator mode if running
    stopSimulator();

    _setStatus(BleConnectionStatus.connecting);
    await stopScan();

    try {
      _connectedDevice = device;

      // Monitor connection state changes (e.g. spontaneous disconnects)
      _deviceStateSubscription?.cancel();
      _deviceStateSubscription = device.connectionState.listen((state) {
        debugPrint('[BLE] Device connection state: $state');
        if (state == BluetoothConnectionState.connected) {
          _setStatus(BleConnectionStatus.connected);
        } else if (state == BluetoothConnectionState.disconnected) {
          _cleanupConnection();
          _setStatus(BleConnectionStatus.disconnected);
        }
      });

      // Initiate connection
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 15),
        autoConnect: false,
      );

      // Request higher MTU for efficient packet streaming (Android only)
      if (Platform.isAndroid) {
        try {
          await device.requestMtu(512);
        } catch (_) {}
      }

      // Discover GATT services & find sensor notification characteristic
      await _discoverAndSubscribe(device);
    } catch (e) {
      debugPrint('[BLE] Connection failure: $e');
      _cleanupConnection();
      _setStatus(BleConnectionStatus.error);
      rethrow;
    }
  }

  /// Discovers GATT services and sets up real-time stream listener on the notify characteristic
  Future<void> _discoverAndSubscribe(BluetoothDevice device) async {
    final services = await device.discoverServices();
    BluetoothCharacteristic? targetChar;

    // Search for notifying characteristics
    for (final service in services) {
      for (final char in service.characteristics) {
        if (char.properties.notify || char.properties.indicate) {
          targetChar = char;
          break;
        }
      }
      if (targetChar != null) break;
    }

    if (targetChar == null) {
      // Fallback: Check if any characteristic supports read
      for (final service in services) {
        for (final char in service.characteristics) {
          if (char.properties.read) {
            targetChar = char;
            break;
          }
        }
        if (targetChar != null) break;
      }
    }

    if (targetChar == null) {
      debugPrint('[BLE] Warning: No readable or notifying characteristic found.');
      return;
    }

    _notifyCharacteristic = targetChar;

    // Enable notifications
    if (targetChar.properties.notify || targetChar.properties.indicate) {
      await targetChar.setNotifyValue(true);
    }

    _charSubscription?.cancel();
    _charSubscription = targetChar.onValueReceived.listen((bytes) {
      _processIncomingBytes(bytes);
    }, onError: (err) {
      debugPrint('[BLE] Characteristic stream error: $err');
    });

    _setStatus(BleConnectionStatus.connected);
  }

  /// Disconnects from current device
  Future<void> disconnect() async {
    _setStatus(BleConnectionStatus.disconnecting);
    try {
      if (_connectedDevice != null) {
        await _connectedDevice!.disconnect();
      }
    } catch (e) {
      debugPrint('[BLE] Disconnect error: $e');
    } finally {
      _cleanupConnection();
      _setStatus(BleConnectionStatus.disconnected);
    }
  }

  void _cleanupConnection() {
    _charSubscription?.cancel();
    _charSubscription = null;
    _deviceStateSubscription?.cancel();
    _deviceStateSubscription = null;
    _notifyCharacteristic = null;
    _connectedDevice = null;
    _packetBuffer.clear();
  }

  // ================= DATA PROCESSING =================

  /// Handles incoming raw byte chunks from the BLE characteristic.
  /// Buffers until delimiter or processes clean telemetry lines.
  void _processIncomingBytes(List<int> bytes) {
    if (bytes.isEmpty) return;

    try {
      final decodedString = utf8.decode(bytes, allowMalformed: true);
      _rawPacketLogsController.add(decodedString.trim());

      _packetBuffer.write(decodedString);
      final currentBuffer = _packetBuffer.toString();

      // Check if buffer contains a newline or complete telemetry string
      if (currentBuffer.contains('\n') || currentBuffer.contains('MQ135:')) {
        final lines = currentBuffer.split('\n');

        // Process all complete lines except the last one if it's incomplete
        for (int i = 0; i < lines.length - 1; i++) {
          final line = lines[i].trim();
          if (line.isNotEmpty && line.contains(':')) {
            _parseAndEmitSensorData(line);
          }
        }

        final lastLine = lines.last;
        if (lastLine.contains('TDS:') && lastLine.contains('MQ135:')) {
          _parseAndEmitSensorData(lastLine.trim());
          _packetBuffer.clear();
        } else {
          // Keep trailing chunk in buffer
          _packetBuffer.clear();
          _packetBuffer.write(lastLine);
        }
      } else if (currentBuffer.contains('TDS:') && currentBuffer.contains(',')) {
        // Fallback for streaming without explicit newlines
        _parseAndEmitSensorData(currentBuffer);
      }
    } catch (e) {
      debugPrint('[BLE] Error parsing packet bytes: $e');
    }
  }

  void _parseAndEmitSensorData(String payload) {
    try {
      final parsed = SensorData.fromString(payload, previous: _latestData);
      _latestData = parsed;
      _sensorDataController.add(parsed);
    } catch (e) {
      debugPrint('[BLE] Failed to parse sensor payload: $payload, error: $e');
    }
  }

  void _setStatus(BleConnectionStatus status) {
    _currentStatus = status;
    _connectionStatusController.add(status);
  }

  // ================= SIMULATOR / DEMO MODE =================
  /// Starts simulation mode with realistic dynamic water & gas telemetry
  void startSimulator() {
    _isSimulatorMode = true;
    _cleanupConnection();
    _setStatus(BleConnectionStatus.connected);

    final rng = Random();
    _simTds = 135.0;
    _simMq3 = 145.0;
    _simMq135 = 410.0;

    _simulatorTimer?.cancel();
    _simulatorTimer = Timer.periodic(const Duration(milliseconds: 1000), (timer) {
      // Add realistic smooth fluctuations
      _simTds += (rng.nextDouble() - 0.48) * 4.5;
      _simMq3 += (rng.nextDouble() - 0.50) * 8.0;
      _simMq135 += (rng.nextDouble() - 0.49) * 6.0;

      // Clamp to reasonable ranges
      _simTds = _simTds.clamp(40.0, 480.0);
      _simMq3 = _simMq3.clamp(20.0, 600.0);
      _simMq135 = _simMq135.clamp(200.0, 950.0);

      final simulatedString =
          'TDS:${_simTds.toStringAsFixed(1)},MQ3:${_simMq3.toStringAsFixed(0)},MQ135:${_simMq135.toStringAsFixed(0)}';

      _rawPacketLogsController.add(simulatedString);
      _parseAndEmitSensorData(simulatedString);
    });
  }

  void stopSimulator() {
    _isSimulatorMode = false;
    _simulatorTimer?.cancel();
    _simulatorTimer = null;
    if (_connectedDevice == null) {
      _setStatus(BleConnectionStatus.disconnected);
    }
  }

  void dispose() {
    _simulatorTimer?.cancel();
    _cleanupConnection();
    _scanSubscription?.cancel();
    _sensorDataController.close();
    _connectionStatusController.close();
    _rawPacketLogsController.close();
  }
}
