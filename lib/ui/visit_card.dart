import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';
import 'log_visit_screen.dart';

class VisitCard extends StatelessWidget {
  const VisitCard(this.visit, {super.key, required this.retry});
  final Visit visit;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(visit.createdAt.toLocal())
        .format(context);
    final (label, color, icon) = switch (visit.syncStatus) {
      SyncStatus.pending => (
        'Pending',
        const Color(0xff885200),
        Icons.schedule,
      ),
      SyncStatus.syncing => ('Syncing', const Color(0xff195cad), Icons.sync),
      SyncStatus.synced => (
        'Synced',
        const Color(0xff006859),
        Icons.cloud_done_outlined,
      ),
      SyncStatus.failed => (
        'Failed',
        const Color(0xffaf2929),
        Icons.error_outline,
      ),
    };
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    visit.shopName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      Icon(icon, size: 16, color: color),
                      const SizedBox(width: 4),
                      Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${visit.outcome.label}  ·  $time',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (visit.note != null) ...[
              const SizedBox(height: 12),
              Text(visit.note!),
            ],
            if (visit.syncStatus == SyncStatus.failed) ...[
              const Divider(height: 24),
              Text(
                '${visit.lastError ?? "Upload failed"} · Attempts: ${visit.attempts}',
              ),
              TextButton.icon(
                onPressed: retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry sync'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
