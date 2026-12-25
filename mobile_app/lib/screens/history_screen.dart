import 'package:flutter/material.dart';

import '../models/sensor_reading.dart';
import '../services/mock_data_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.dataService});
  final MockDataService dataService;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String query = '';
  QualityStatus? filter;

  Future<void> _delete(SensorReading reading) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete inspection?'),
        content: Text('Remove ?${reading.sampleLabel}? from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await widget.dataService.delete(reading);
    if (!mounted) return;
    if (ok) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete inspection')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.dataService.history;
    final results = all
        .where(
          (r) =>
              (filter == null || filter == r.status) &&
              r.sampleLabel.toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Test history')),
      body: SafeArea(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search samples',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                ),
              ),
              onChanged: (value) =>
                  setState(() => query = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: [
                for (final status in <QualityStatus?>[
                  null,
                  ...QualityStatus.values,
                ])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(switch (status) {
                      null => 'All',
                      QualityStatus.safe => 'Safe',
                      QualityStatus.warning => 'Warning',
                      QualityStatus.contaminated => 'Contaminated',
                    }),
                    selected: filter == status,
                    onSelected: (_) => setState(() => filter = status),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Demo inspections ? ${results.length} of ${all.length}',
              ),
            ),
            if (results.isEmpty)
              Text(
                all.isEmpty
                    ? 'Save a reading from the dashboard to get started.'
                    : 'No matching inspections. Try another name or filter.',
              ),
            for (final reading in results)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _HistoryCard(
                  reading: reading,
                  onDelete: () => _delete(reading),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.reading, required this.onDelete});
  final VoidCallback onDelete;

  final SensorReading reading;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(reading.status);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reading.sampleLabel,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatTimestamp(reading.timestamp),
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: color.withValues(alpha: 0.30)),
                ),
                child: Text(
                  reading.statusLabel,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricChip(
                label: 'TDS',
                value: '${reading.tds.toStringAsFixed(0)} ppm',
              ),
              _MetricChip(label: 'MQ-3', value: reading.mq3.toStringAsFixed(0)),
              _MetricChip(
                label: 'MQ-135',
                value: reading.mq135.toStringAsFixed(0),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.psychology_alt_rounded,
                size: 16,
                color: Color(0xFF64748B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Confidence ${reading.confidence.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete inspection',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ],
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

  String _formatTimestamp(DateTime timestamp) {
    final local = timestamp.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month}/${local.year} • $hour:$minute';
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label ',
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
