import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'providers/schedule_provider.dart';
import '../domain/models/scheduled_event.dart';

class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(scheduleProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('日程提醒'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(scheduleProvider.notifier).refresh(),
          ),
        ],
      ),
      body: asyncState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
                const SizedBox(height: 16),
                Text('读取失败', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  err.toString(),
                  style: const TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => ref.read(scheduleProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('重试'),
                ),
              ],
            ),
          ),
        ),
        data: (events) => _EventList(events: events),
      ),
    );
  }
}

class _EventList extends StatelessWidget {
  final List<ScheduledEvent> events;

  const _EventList({required this.events});

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_available, size: 48, color: Colors.grey),
            SizedBox(height: 16),
            Text('今明两天没有需要提醒的日程', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final tomorrow =
        DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 1)));

    final todayEvents = events.where((e) => e.eventDate == today).toList();
    final tomorrowEvents = events.where((e) => e.eventDate == tomorrow).toList();

    return RefreshIndicator(
      onRefresh: () async {
        // Accessed via Consumer in parent — use a workaround via GlobalKey
        // or simply let the AppBar refresh button handle it.
      },
      child: ListView(
        children: [
          if (todayEvents.isNotEmpty) ...[
            _SectionHeader(label: '今天  ${DateFormat('M月d日').format(DateTime.now())}'),
            ...todayEvents.map((e) => _EventTile(event: e)),
          ],
          if (tomorrowEvents.isNotEmpty) ...[
            _SectionHeader(
              label:
                  '明天  ${DateFormat('M月d日').format(DateTime.now().add(const Duration(days: 1)))}',
            ),
            ...tomorrowEvents.map((e) => _EventTile(event: e)),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  final ScheduledEvent event;

  const _EventTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final reminderDt = event.reminderDateTime;
    final reminderLabel = (reminderDt != null && event.remindEarlyMinutes != null)
        ? '${reminderDt.hour.toString().padLeft(2, '0')}:${reminderDt.minute.toString().padLeft(2, '0')}'
        : null;

    return ListTile(
      leading: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TimeChip(startTime: event.startTime),
          if (reminderLabel != null) ...[
            const SizedBox(height: 3),
            _ReminderTimeLabel(label: reminderLabel),
          ],
        ],
      ),
      title: Text(event.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: event.description != null && event.description!.isNotEmpty
          ? Text(
              event.description!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      onTap: () => _showDetail(context, event),
    );
  }

  void _showDetail(BuildContext context, ScheduledEvent event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EventDetailSheet(event: event),
    );
  }
}

class _ReminderTimeLabel extends StatelessWidget {
  final String label;

  const _ReminderTimeLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.notifications_active, size: 10, color: Theme.of(context).colorScheme.tertiary),
        const SizedBox(width: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Theme.of(context).colorScheme.tertiary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _TimeChip extends StatelessWidget {
  final String? startTime;

  const _TimeChip({this.startTime});

  @override
  Widget build(BuildContext context) {
    final label = startTime ?? '--:--';
    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _EventDetailSheet extends StatelessWidget {
  final ScheduledEvent event;

  const _EventDetailSheet({required this.event});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.85,
      builder: (_, controller) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: ListView(
          controller: controller,
          children: [
            // drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // time + remind badge row
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (event.startTime != null)
                  Chip(
                    label: Text(event.startTime!),
                    avatar: const Icon(Icons.access_time, size: 16),
                    visualDensity: VisualDensity.compact,
                  ),
                if (event.isRemind && event.remindEarlyMinutes != null) ...[
                  Builder(builder: (context) {
                    final reminderDt = event.reminderDateTime!;
                    final reminderLabel =
                        '${reminderDt.hour.toString().padLeft(2, '0')}:${reminderDt.minute.toString().padLeft(2, '0')} 提醒（提前${event.remindEarlyMinutes! < 60 ? '${event.remindEarlyMinutes}分钟' : '${event.remindEarlyMinutes! ~/ 60}小时${event.remindEarlyMinutes! % 60 == 0 ? '' : '${event.remindEarlyMinutes! % 60}分钟'}'}）';
                    return Chip(
                      label: Text(reminderLabel),
                      avatar: const Icon(Icons.notifications_active, size: 16),
                      visualDensity: VisualDensity.compact,
                      backgroundColor:
                          Theme.of(context).colorScheme.tertiaryContainer,
                    );
                  }),
                ] else if (event.isRemind) ...[
                  Chip(
                    label: const Text('提醒'),
                    avatar: const Icon(Icons.notifications_active, size: 16),
                    visualDensity: VisualDensity.compact,
                    backgroundColor:
                        Theme.of(context).colorScheme.tertiaryContainer,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            // name
            Text(event.name, style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            // description
            if (event.description != null && event.description!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(event.description!, style: textTheme.bodyLarge),
            ],
            // notes
            if (event.notes != null && event.notes!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Text('备注', style: textTheme.labelMedium?.copyWith(color: Colors.grey)),
              const SizedBox(height: 6),
              Text(event.notes!, style: textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}
