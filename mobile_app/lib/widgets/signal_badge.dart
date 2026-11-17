import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Top bar badge showing BLE RSSI / Signal quality and device battery/power status
class SignalBadge extends StatelessWidget {
  final int? rssi;
  final bool isConnected;
  final bool isDemo;

  const SignalBadge({
    super.key,
    this.rssi,
    required this.isConnected,
    this.isDemo = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isConnected) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Offline',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    final effectiveRssi = isDemo ? -54 : (rssi ?? -65);
    final signalInfo = _calculateSignal(effectiveRssi);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.statusSafeBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.statusSafe.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Live pulse dot
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.statusSafe,
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            signalInfo.icon,
            size: 15,
            color: AppTheme.statusSafe,
          ),
          const SizedBox(width: 4),
          Text(
            isDemo ? 'DEMO' : '${effectiveRssi}dBm',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.statusSafe,
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.battery_charging_full_rounded,
            size: 16,
            color: AppTheme.statusSafe,
          ),
        ],
      ),
    );
  }

  _SignalInfo _calculateSignal(int rssi) {
    if (rssi >= -60) {
      return _SignalInfo(Icons.network_wifi_rounded, 'Strong');
    } else if (rssi >= -75) {
      return _SignalInfo(Icons.network_wifi_3_bar_rounded, 'Good');
    } else {
      return _SignalInfo(Icons.network_wifi_1_bar_rounded, 'Weak');
    }
  }
}

class _SignalInfo {
  final IconData icon;
  final String label;
  _SignalInfo(this.icon, this.label);
}
