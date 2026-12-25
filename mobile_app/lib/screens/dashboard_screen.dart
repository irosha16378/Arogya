import 'dart:async';

import 'package:flutter/material.dart';

import '../models/sensor_reading.dart';
import '../services/mock_data_service.dart';
import '../widgets/sensor_gauge_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.dataService});

  final MockDataService dataService;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late SensorReading _reading;
  StreamSubscription<SensorReading>? _subscription;
  MockScenario _selectedScenario = MockScenario.safe;

  @override
  void initState() {
    super.initState();
    _selectedScenario = widget.dataService.scenario;
    _reading = widget.dataService.current;
    _subscription = widget.dataService.stream.listen((reading) {
      if (mounted) setState(() => _reading = reading);
    });
    widget.dataService.start();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    widget.dataService.stop();
    super.dispose();
  }

  void _selectScenario(MockScenario scenario) {
    setState(() => _selectedScenario = scenario);
    widget.dataService.selectScenario(scenario);
  }

  Future<void> _save() async {
    final snapshot = _reading;
    var name = snapshot.sampleLabel;
    final label = await showDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Save inspection'),
          scrollable: true,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Demo ? ${snapshot.statusLabel} ? ${snapshot.tds.round()} ppm',
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: snapshot.sampleLabel,
                autofocus: true,
                maxLength: 48,
                decoration: const InputDecoration(
                  labelText: 'Sample name',
                  border: OutlineInputBorder(),
                ),
                onChanged: (text) => refresh(() => name = text.trim()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: name.isEmpty
                  ? null
                  : () => Navigator.pop(dialog, name),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (label == null || !mounted) return;
    final saved = await widget.dataService.save(
      snapshot.copyWith(sampleLabel: label),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved ? 'Inspection saved' : 'Could not save inspection',
          ),
          action: saved
              ? SnackBarAction(
                  label: 'View',
                  onPressed: () => Navigator.pushNamed(context, '/history'),
                )
              : null,
        ),
      );
  }

  Future<void> _disconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Disconnect Arogya?'),
        content: const Text(
          'The mock dashboard will return to the connection screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.dataService.setConnected(false);
      if (!mounted) return;
      widget.dataService.stop();
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil('/connection', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(_reading.status);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 18,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Connected: Arogya',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 2),
            Row(
              children: [
                Icon(Icons.circle, color: Color(0xFF10B981), size: 8),
                SizedBox(width: 5),
                Text(
                  'Demo readings',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 11),
                ),
              ],
            ),
          ],
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Row(
              children: [
                Icon(
                  Icons.battery_full_rounded,
                  color: Color(0xFF059669),
                  size: 21,
                ),
                SizedBox(width: 3),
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
          ),
          IconButton(
            tooltip: 'Test history',
            onPressed: () => Navigator.of(context).pushNamed('/history'),
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: 'Disconnect',
            onPressed: _disconnect,
            icon: const Icon(
              Icons.power_settings_new_rounded,
              color: Color(0xFFDC2626),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                children: [
                  _PredictionHero(reading: _reading, color: statusColor),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: const Text('Save inspection'),
                  ),
                  const SizedBox(height: 12),
                  _SimulationControls(
                    selected: _selectedScenario,
                    onSelected: _selectScenario,
                  ),
                  const SizedBox(height: 18),
                  SensorGaugeCard(
                    title: 'TDS Sensor',
                    subtitle: 'Total dissolved solids',
                    value: _reading.tds.toStringAsFixed(0),
                    unit: 'ppm',
                    statusLabel: _tdsLabel(_reading.tds),
                    statusColor: _tdsColor(_reading.tds),
                    icon: Icons.water_drop_rounded,
                    progress: _reading.tds / 600,
                    style: SensorGaugeStyle.circular,
                    note: _tdsNote(_reading.tds),
                  ),
                  const SizedBox(height: 14),
                  SensorGaugeCard(
                    title: 'MQ-3 Alcohol Sensor',
                    subtitle: 'Alcohol vapor & adulteration',
                    value: _reading.mq3.toStringAsFixed(0),
                    unit: 'raw',
                    statusLabel: _mq3Label(_reading.mq3),
                    statusColor: _mq3Color(_reading.mq3),
                    icon: Icons.science_rounded,
                    progress: _reading.mq3 / 4000,
                    style: SensorGaugeStyle.linear,
                    note: _mq3Note(_reading.mq3),
                  ),
                  const SizedBox(height: 14),
                  SensorGaugeCard(
                    title: 'MQ-135 Gas / Spoilage',
                    subtitle: 'Air quality and odor indicators',
                    value: _reading.mq135.toStringAsFixed(0),
                    unit: 'reading',
                    statusLabel: _mq135Label(_reading.mq135),
                    statusColor: _mq135Color(_reading.mq135),
                    icon: Icons.air_rounded,
                    progress: _reading.mq135 / 1000,
                    style: SensorGaugeStyle.numeric,
                    note: _mq135Note(_reading.mq135),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(QualityStatus status) {
    switch (status) {
      case QualityStatus.safe:
        return const Color(0xFF10B981);
      case QualityStatus.warning:
        return const Color(0xFFF59E0B);
      case QualityStatus.contaminated:
        return const Color(0xFFDC2626);
    }
  }

  String _tdsLabel(double value) =>
      value < 300 ? 'SAFE' : (value < 600 ? 'HIGH' : 'CRITICAL');
  Color _tdsColor(double value) => value < 300
      ? const Color(0xFF10B981)
      : (value < 600 ? const Color(0xFFF59E0B) : const Color(0xFFDC2626));
  String _tdsNote(double value) => value < 300
      ? 'TDS is within the demo range.'
      : 'TDS is elevated; inspect mineral and impurity levels.';

  String _mq3Label(double value) =>
      value < 3000 ? 'NORMAL' : 'ALCOHOL DETECTED';
  Color _mq3Color(double value) =>
      value < 3000 ? const Color(0xFF10B981) : const Color(0xFFDC2626);
  String _mq3Note(double value) => value < 3000
      ? 'No significant alcohol vapor detected.'
      : 'Alcohol vapor or adulteration may be present.';

  String _mq135Label(double value) =>
      value < 600 ? 'FRESH' : 'SPOILAGE DETECTED';
  Color _mq135Color(double value) => value < 600
      ? const Color(0xFF10B981)
      : (value < 800 ? const Color(0xFFF59E0B) : const Color(0xFFDC2626));
  String _mq135Note(double value) => value < 600
      ? 'Air and odor quality appears fresh.'
      : 'Gas or spoilage indicators are elevated.';
}

class _PredictionHero extends StatelessWidget {
  const _PredictionHero({required this.reading, required this.color});

  final SensorReading reading;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.16),
            color.withValues(alpha: 0.055),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: color.withValues(alpha: 0.30), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(
                  reading.status == QualityStatus.safe
                      ? Icons.verified_rounded
                      : Icons.warning_amber_rounded,
                  color: Colors.white,
                  size: 27,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DEMO RESULT',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          reading.statusLabel,
                          key: ValueKey(reading.statusLabel),
                          style: TextStyle(
                            color: color,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${reading.confidence.toStringAsFixed(0)}%',
                  style: TextStyle(
                    color: color,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            reading.message,
            style: const TextStyle(
              color: Color(0xFF334155),
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              const Icon(
                Icons.psychology_alt_rounded,
                size: 17,
                color: Color(0xFF64748B),
              ),
              const SizedBox(width: 6),
              Text(
                'Confidence: ${reading.confidence.toStringAsFixed(0)}%',
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimulationControls extends StatelessWidget {
  const _SimulationControls({required this.selected, required this.onSelected});

  final MockScenario selected;
  final ValueChanged<MockScenario> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Simulate',
              style: TextStyle(
                color: Color(0xFF64748B),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ScenarioChip(
                    label: 'Safe',
                    icon: Icons.check_circle_outline_rounded,
                    selected: selected == MockScenario.safe,
                    color: const Color(0xFF10B981),
                    onTap: () => onSelected(MockScenario.safe),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _ScenarioChip(
                    label: 'Warning',
                    icon: Icons.warning_amber_rounded,
                    selected: selected == MockScenario.warning,
                    color: const Color(0xFFF59E0B),
                    onTap: () => onSelected(MockScenario.warning),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _ScenarioChip(
                    label: 'Alcohol',
                    icon: Icons.science_rounded,
                    selected: selected == MockScenario.alcoholDetected,
                    color: const Color(0xFFDC2626),
                    onTap: () => onSelected(MockScenario.alcoholDetected),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScenarioChip extends StatelessWidget {
  const _ScenarioChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.13)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? color : const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? color : const Color(0xFF64748B),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? color : const Color(0xFF475569),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
