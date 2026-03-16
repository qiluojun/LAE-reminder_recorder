import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/logs_provider.dart';
import '../domain/models/log_entry.dart';
import 'package:intl/intl.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(logsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: logs.isEmpty
          ? const Center(child: Text('暂无记录'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: logs.length,
              itemBuilder: (context, index) {
                final log = logs[index];
                return LogCard(log: log);
              },
            ),
    );
  }
}

class LogCard extends StatelessWidget {
  final LogEntry log;
  const LogCard({super.key, required this.log});

  @override
  Widget build(BuildContext context) {
    final timeFormat = DateFormat('yyyy-MM-dd HH:mm');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                Row(
                  children: [
                    if (log.type == 'sos') ...[
                      const Icon(Icons.warning_amber_rounded, size: 16, color: Colors.red),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      timeFormat.format(log.createdAt),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[700],
                            fontWeight: log.type == 'sos' ? FontWeight.bold : FontWeight.normal,
                          ),
                    ),
                  ],
                ),
               ],
             ),
            if (log.content.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(log.content),
            ],
            if (log.tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: log.tags.map((tag) => Text(
                  tag,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                )).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
