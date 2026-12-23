import '../models/visit.dart';

abstract interface class VisitApi {
  Future<void> upload(Visit visit);
}
