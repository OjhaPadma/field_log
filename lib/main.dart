import 'package:material_ui/material_ui.dart';

import 'data/visit_repository.dart';
import 'ui/visits_screen.dart';

void main() => runApp(
  MaterialApp(
    title: 'Field Log',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff006859)),
      scaffoldBackgroundColor: const Color(0xfff5f8f7),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(),
      ),
    ),
    home: const Startup(),
  ),
);

class Startup extends StatefulWidget {
  const Startup({super.key});

  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> {
  late Future<VisitRepository> ready = open();

  Future<VisitRepository> open() async {
    final repository = await VisitRepository.open();
    await repository.recoverInterrupted();
    return repository;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: ready,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () {
                final retry = open();
                setState(() {
                  ready = retry;
                });
              },
              child: const Text('Could not open visits. Retry'),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return VisitsScreen(snapshot.requireData);
    },
  );
}
