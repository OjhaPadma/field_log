import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../data/fake_visit_api.dart';
import '../data/visit_repository.dart';
import '../models/visit.dart';
import '../sync/sync_service.dart';
import 'log_visit_screen.dart';
import 'visit_card.dart';

class VisitsScreen extends StatefulWidget {
  const VisitsScreen(this.repository, {super.key});
  final VisitRepository repository;

  @override
  State<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends State<VisitsScreen> {
  final api = FakeVisitApi();
  late final sync = SyncService(widget.repository, api);
  late final StreamSubscription<List<ConnectivityResult>> subscription;
  late final AppLifecycleListener lifecycle;
  late Future<List<Visit>> visits;
  Timer? midnight;
  bool connected = false;
  bool get online => connected && !api.offline;

  @override
  void initState() {
    super.initState();
    widget.repository.addListener(reload);
    subscription = Connectivity().onConnectivityChanged.listen(
      updateConnection,
    );
    lifecycle = AppLifecycleListener(onResume: resume);
    resume();
  }

  void reload() {
    final query = widget.repository.today();
    setState(() {
      visits = query;
    });
  }

  Future<void> resume() async {
    reload();
    midnight?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    midnight = Timer(tomorrow.difference(now), resume);
    final results = await Connectivity().checkConnectivity();
    if (mounted) updateConnection(results);
  }

  void updateConnection(List<ConnectivityResult> results) {
    setState(
      () => connected = results.any((r) => r != ConnectivityResult.none),
    );
    sync.setOnline(online);
  }

  @override
  void dispose() {
    widget.repository.removeListener(reload);
    midnight?.cancel();
    subscription.cancel();
    lifecycle.dispose();
    sync.setOnline(false);
    super.dispose();
  }

  Future<void> save(Visit visit) async {
    await widget.repository.save(visit);
    unawaited(sync.run());
  }

  Future<void> logVisit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => LogVisitScreen(onSave: save)),
    );
    if (mounted && saved == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Visit saved on this device')),
      );
    }
  }

  Future<void> refresh() async {
    reload();
    await sync.run(manual: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text("Today's visits"),
      actions: [
        PopupMenuButton<double>(
          tooltip: 'Simulated failure rate',
          initialValue: api.failureRate,
          onSelected: (rate) => setState(() => api.failureRate = rate),
          itemBuilder: (_) => [
            for (final rate in [0.0, 0.2, 1.0])
              CheckedPopupMenuItem(
                value: rate,
                checked: api.failureRate == rate,
                child: Text('${(rate * 100).round()}% upload failures'),
              ),
          ],
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: logVisit,
      icon: const Icon(Icons.add),
      label: const Text('Log visit'),
      backgroundColor: const Color(0xff006859),
      foregroundColor: Colors.white,
    ),
    body: SafeArea(
      child: Column(
        children: [
          SwitchListTile(
            title: const Text('Simulate offline'),
            subtitle: online
                ? null
                : const Text('Saved visits will sync when online.'),
            value: api.offline,
            onChanged: (value) {
              setState(() => api.offline = value);
              sync.setOnline(online);
            },
          ),
          Expanded(
            child: FutureBuilder(
              future: visits,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: reload,
                      child: const Text('Could not load visits. Retry'),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return visitList(snapshot.requireData);
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget visitList(List<Visit> rows) {
    final count = rows.where((v) => v.syncStatus == SyncStatus.synced).length;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
        itemCount: rows.isEmpty ? 2 : rows.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count of ${rows.length} synced',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: rows.isEmpty ? 0 : count / rows.length,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ],
              ),
            );
          }
          if (rows.isEmpty) {
            return Column(
              children: [
                const SizedBox(height: 64),
                Icon(
                  Icons.storefront_outlined,
                  size: 56,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'No visits today',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text('Tap Log visit to record your first stop.'),
              ],
            );
          }
          return VisitCard(rows[index - 1], retry: online ? refresh : null);
        },
      ),
    );
  }
}
