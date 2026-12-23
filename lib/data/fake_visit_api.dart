import 'dart:math';

import '../models/visit.dart';
import 'visit_api.dart';

class FakeVisitApi implements VisitApi {
  FakeVisitApi({this.failureRate = 0.2});

  double failureRate;
  bool offline = false;
  final _random = Random();
  final _accepted = <String>{};

  @override
  Future<void> upload(Visit visit) async {
    await Future<void>.delayed(
      Duration(milliseconds: 1000 + _random.nextInt(2001)),
    );
    if (offline) throw Exception('Simulated offline');
    if (_accepted.contains(visit.id)) return;
    if (_random.nextDouble() < failureRate) {
      throw Exception('Simulated failure');
    }
    _accepted.add(visit.id);
  }
}
