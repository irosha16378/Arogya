import 'dart:async';

import 'package:flutter/material.dart';

import '../services/mock_data_service.dart';

class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key, required this.dataService});

  final MockDataService dataService;

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulse;
  Timer? _scanTimer;
  bool _isScanning = false;
  bool _showDevice = false;
  bool _isConnecting = false;
  bool _autoReconnect = true;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _pulse = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _scan() {
    _scanTimer?.cancel();
    setState(() {
      _isScanning = true;
      _showDevice = false;
    });
    _pulseController.repeat(reverse: true);

    _scanTimer = Timer(const Duration(milliseconds: 1350), () {
      if (!mounted) return;
      _pulseController.stop();
      setState(() {
        _isScanning = false;
        _showDevice = true;
      });
    });
  }

  Future<void> _connect() async {
    setState(() => _isConnecting = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          children: [
            const SizedBox(height: 18),
            Center(
              child: ScaleTransition(
                scale: _pulse,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFE0F2FE),
                    border: Border.all(color: const Color(0xFFBAE6FD)),
                  ),
                  child: const Icon(
                    Icons.bluetooth_searching_rounded,
                    size: 40,
                    color: Color(0xFF0284C7),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Connect your Arogya device',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Turn on your ESP32 inspection unit and scan for a nearby device.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF475569),
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _isScanning ? null : _scan,
              icon: _isScanning
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.bluetooth_searching_rounded),
              label: Text(_isScanning ? 'Scanning...' : 'Scan for Devices'),
            ),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              child: _showDevice
                  ? _DeviceCard(
                      isConnecting: _isConnecting,
                      onConnect: _connect,
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _autoReconnect,
                onChanged: (value) => setState(() => _autoReconnect = value),
                secondary: const Icon(
                  Icons.autorenew_rounded,
                  color: Color(0xFF0284C7),
                ),
                title: const Text(
                  'Auto-Reconnect',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'Reconnect automatically when the device is nearby.',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 28),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
                SizedBox(width: 6),
                Text(
                  'Mock connection for frontend preview',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.isConnecting, required this.onConnect});

  final bool isConnecting;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('arogya-device'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF99F6E4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981).withValues(alpha: 0.10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: const Color(0xFFD1FAE5),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.bluetooth_connected_rounded,
              color: Color(0xFF059669),
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Arogya (ESP32)',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.signal_cellular_alt_rounded,
                      size: 15,
                      color: Color(0xFF64748B),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Strong signal',
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                    ),
                    SizedBox(width: 12),
                    Icon(
                      Icons.battery_full_rounded,
                      size: 17,
                      color: Color(0xFF059669),
                    ),
                    SizedBox(width: 4),
                    Text(
                      '86%',
                      style: TextStyle(
                        color: Color(0xFF059669),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: isConnecting ? null : onConnect,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              minimumSize: const Size(88, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: isConnecting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Connect'),
          ),
        ],
      ),
    );
  }
}
