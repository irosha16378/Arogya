import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/sensor_data.dart';
import '../providers/ble_provider.dart';
import '../services/ble_service.dart';
import '../theme/app_theme.dart';
import '../widgets/mq135_sensor_card.dart';
import '../widgets/mq3_sensor_card.dart';
import '../widgets/signal_badge.dart';
import '../widgets/tds_gauge_card.dart';
import 'splash_scan_screen.dart';

/// Screen 2: Real-Time Dashboard (Main Screen)
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  void _showDisconnectDialog(BuildContext context, BleProvider ble) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Disconnect Device?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Are you sure you want to disconnect from ${ble.connectedDeviceName}?',
          style: GoogleFonts.plusJakartaSans(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ble.disconnect();
              if (context.mounted) {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const SplashScanScreen()),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.statusDanger,
            ),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
  }

  void _showRawLogsModal(BuildContext context, BleProvider ble) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.65,
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.terminal_rounded, color: AppTheme.primaryLight),
                    const SizedBox(width: 8),
                    Text(
                      'Live BLE Telemetry Feed',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const Divider(color: Colors.white12),
            Expanded(
              child: ble.packetLogs.isEmpty
                  ? Center(
                      child: Text(
                        'Awaiting incoming BLE packets from ESP32...',
                        style: GoogleFonts.firaCode(color: Colors.white54),
                      ),
                    )
                  : ListView.builder(
                      itemCount: ble.packetLogs.length,
                      reverse: true,
                      itemBuilder: (context, index) {
                        final log =
                            ble.packetLogs[ble.packetLogs.length - 1 - index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2.5),
                          child: Text(
                            log,
                            style: GoogleFonts.firaCode(
                              color: const Color(0xFF38BDF8),
                              fontSize: 12,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BleProvider>(
      builder: (context, ble, child) {
        final data = ble.currentData;
        final isConnected = ble.status == BleConnectionStatus.connected;
        final history = ble.history;

        final tdsHistory = history.map((e) => e.tds).toList();
        final mq3History = history.map((e) => e.mq3).toList();
        final mq135History = history.map((e) => e.mq135).toList();

        return Scaffold(
          backgroundColor: AppTheme.backgroundLight,
          appBar: _buildAppBar(context, ble, isConnected),
          body: SafeArea(
            child: Column(
              children: [
                // Reconnection / Offline Banner
                if (!isConnected)
                  _buildDisconnectionBanner(context, ble),

                // Main Scrollable Telemetry Cards
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      if (!ble.isSimulatorMode && ble.connectedDevice != null) {
                        await ble.connect(ble.connectedDevice!);
                      }
                    },
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      children: [
                        // Composite Health Overview Banner
                        _buildCompositeHealthCard(data, isConnected),

                        const SizedBox(height: 18),

                        // Sensor Card 1: TDS (Total Dissolved Solids)
                        TdsGaugeCard(
                          data: data,
                          history: tdsHistory,
                        ),

                        const SizedBox(height: 18),

                        // Sensor Card 2: MQ-3 (Alcohol / Purity Sensor)
                        Mq3SensorCard(
                          data: data,
                          history: mq3History,
                        ),

                        const SizedBox(height: 18),

                        // Sensor Card 3: MQ-135 (Air / Gas Quality Sensor)
                        Mq135SensorCard(
                          data: data,
                          history: mq135History,
                        ),

                        const SizedBox(height: 20),

                        // Raw Telemetry String preview bar
                        _buildRawPacketCard(context, ble, data),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    BleProvider ble,
    bool isConnected,
  ) {
    return AppBar(
      titleSpacing: 16,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.water_drop_rounded,
              color: AppTheme.primaryBlue,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Connected (${ble.connectedDeviceName})',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Text(
                  isConnected ? 'Live Telemetry Active' : 'Disconnected',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isConnected ? AppTheme.statusSafe : AppTheme.statusDanger,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        // Signal / Battery Badge
        SignalBadge(
          isConnected: isConnected,
          isDemo: ble.isSimulatorMode,
        ),
        const SizedBox(width: 8),

        // Disconnect or Options menu
        IconButton(
          icon: const Icon(Icons.power_settings_new_rounded),
          color: AppTheme.statusDanger,
          tooltip: 'Disconnect',
          onPressed: () => _showDisconnectDialog(context, ble),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildDisconnectionBanner(BuildContext context, BleProvider ble) {
    return Container(
      width: double.infinity,
      color: AppTheme.statusDangerBg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppTheme.statusDanger,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Arogya device disconnected.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.statusDanger,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const SplashScanScreen()),
              );
            },
            child: Text(
              'Reconnect',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                color: AppTheme.statusDanger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompositeHealthCard(SensorData data, bool isConnected) {
    final isSafe = data.isOverallSafe;
    final statusColor = isSafe ? AppTheme.statusSafe : AppTheme.statusWarning;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            statusColor.withValues(alpha: 0.12),
            AppTheme.surfaceWhite,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.25),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isSafe ? Icons.verified_user_rounded : Icons.shield_rounded,
              color: statusColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSafe
                      ? 'Water & Air Quality: Safe'
                      : 'Attention: Environmental Variance Detected',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isSafe
                      ? 'Parameters within safe WHO drinking and atmospheric bounds.'
                      : 'Review individual sensor cards below for parameter alerts.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRawPacketCard(
    BuildContext context,
    BleProvider ble,
    SensorData data,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Icon(
            Icons.receipt_long_rounded,
            size: 18,
            color: AppTheme.primaryBlue,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Latest Raw Packet:',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                  ),
                ),
                Text(
                  data.rawString,
                  style: GoogleFonts.firaCode(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _showRawLogsModal(context, ble),
            child: const Text('Logs'),
          ),
        ],
      ),
    );
  }
}
