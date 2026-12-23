import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

import 'data/fake_visit_api.dart';
import 'data/visit_repository.dart';
import 'models/visit.dart';
import 'sync/sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = await VisitRepository.open();
  await repository.recoverInterrupted();
  runApp(MaterialApp(home: StorageCheck(repository)));
}

// Temporary checkpoint until step 3.
class StorageCheck extends StatefulWidget {
  const StorageCheck(this.repository, {super.key});
  final VisitRepository repository;

  @override
  State<StorageCheck> createState() => _StorageCheckState();
}

class _StorageCheckState extends State<StorageCheck> {
  final api = FakeVisitApi(failureRate: 0);
  late final sync = SyncService(widget.repository, api);
  late final StreamSubscription<List<ConnectivityResult>> subscription;
  late final AppLifecycleListener lifecycle;
  bool connected = false;

  @override
  void initState() {
    super.initState();
    subscription = Connectivity().onConnectivityChanged.listen(
      updateConnection,
    );
    lifecycle = AppLifecycleListener(onResume: checkConnection);
    checkConnection();
  }

  Future<void> checkConnection() async {
    final results = await Connectivity().checkConnectivity();
    if (mounted) updateConnection(results);
  }

  void updateConnection(List<ConnectivityResult> results) {
    setState(
      () => connected = results.any((r) => r != ConnectivityResult.none),
    );
    sync.setOnline(connected && !api.offline);
  }

  @override
  void dispose() {
    subscription.cancel();
    lifecycle.dispose();
    sync.setOnline(false);
    super.dispose();
  }

  Future<void> save() async {
    try {
      await widget.repository.save(
        Visit(shopName: 'Sample shop', outcome: Outcome.noOrder),
      );
      unawaited(sync.run());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(connected ? 'Sync check' : 'Sync check · No network'),
      ),
      body: Column(
        children: [
          SwitchListTile(
            title: const Text('Simulate offline'),
            value: api.offline,
            onChanged: (value) {
              setState(() => api.offline = value);
              sync.setOnline(connected && !value);
            },
          ),
          SwitchListTile(
            title: const Text('Fail every upload'),
            value: api.failureRate == 1,
            onChanged: (value) =>
                setState(() => api.failureRate = value ? 1 : 0),
          ),
          Wrap(
            children: [
              FilledButton(
                onPressed: save,
                child: const Text('Save sample visit'),
              ),
              TextButton(
                onPressed: () => sync.run(manual: true),
                child: const Text('Retry now'),
              ),
            ],
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: widget.repository,
              builder: (context, _) => FutureBuilder(
                future: widget.repository.today(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text('Read failed: ${snapshot.error}');
                  }
                  final visits = snapshot.data;
                  if (visits == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return ListView.builder(
                    itemCount: visits.length,
                    itemBuilder: (_, i) {
                      final v = visits[i];
                      return ListTile(
                        title: Text(
                          '${v.id.substring(0, 8)} · ${v.syncStatus.name}',
                        ),
                        subtitle: Text(
                          'Attempts: ${v.attempts}  ${v.lastError ?? ""}',
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
