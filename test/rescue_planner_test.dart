import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pawnder/models/stray_report.dart';
import 'package:pawnder/utils/rescue_planner.dart';

// Checks for the A* Rescue Run Planner: `flutter test`.
// The demo numbers come from ai/rescue_planner.py (python ai/test_planner.py),
// so both versions must give the same answer.

const double startLat = 13.7840; // BatStateU Alangilan
const double startLng = 121.0740;

const demo = [
  PlanStop(id: 'market_dog', lat: 13.7565, lng: 121.0583, urgency: Urgency.urgent),
  PlanStop(id: 'alangilan_kittens', lat: 13.7867, lng: 121.0728, urgency: Urgency.needsHelp),
  PlanStop(id: 'pallocan_dog', lat: 13.7648, lng: 121.0572, urgency: Urgency.sighted),
  PlanStop(id: 'kumintang_dog', lat: 13.7500, lng: 121.0536, urgency: Urgency.urgent),
];

/// Tries every order (n!) and returns the lowest cost.
double bruteForceCost(List<PlanStop> stops) {
  double best = double.infinity;
  void permute(List<int> order, List<int> left) {
    if (left.isEmpty) {
      final c = RescuePlanner.evaluate(startLat, startLng, stops, order).cost;
      if (c < best) best = c;
      return;
    }
    for (final k in left) {
      permute([...order, k], [...left]..remove(k));
    }
  }

  permute([], List.generate(stops.length, (i) => i));
  return best;
}

List<PlanStop> randomStops(Random rng, int n) => [
      for (int i = 0; i < n; i++)
        PlanStop(
          id: 'r$i',
          lat: 13.78 + (rng.nextDouble() - 0.5) * 0.12,
          lng: 121.06 + (rng.nextDouble() - 0.5) * 0.12,
          urgency: Urgency.values[rng.nextInt(3)],
        ),
    ];

void main() {
  test('distance matches the Python version', () {
    expect(RescuePlanner.distanceKm(13.784, 121.074, 13.7565, 121.0583),
        closeTo(3.496505192512509, 1e-9));
  });

  test('demo reports: same order and cost as ai/rescue_planner.py', () {
    final plan =
        RescuePlanner.plan(startLat: startLat, startLng: startLng, stops: demo);
    expect(plan.order, [1, 2, 0, 3]);
    expect(plan.cost, closeTo(31.90396880313992, 1e-9));
    expect(plan.totalKm, closeTo(5.101913799401037, 1e-9));
    expect(plan.nodesExpanded, 4);
  });

  test('A* always finds the best order (checked against brute force)', () {
    final rng = Random(7);
    for (int t = 0; t < 150; t++) {
      final stops = randomStops(rng, 1 + rng.nextInt(7));
      final a = RescuePlanner.plan(
          startLat: startLat, startLng: startLng, stops: stops);
      final ucs = RescuePlanner.plan(
          startLat: startLat,
          startLng: startLng,
          stops: stops,
          useHeuristic: false);
      final nn = RescuePlanner.nearestNeighbor(
          startLat: startLat, startLng: startLng, stops: stops);

      expect(a.cost, closeTo(bruteForceCost(stops), 1e-9));
      expect(ucs.cost, closeTo(a.cost, 1e-9));
      expect(a.nodesExpanded, lessThanOrEqualTo(ucs.nodesExpanded));
      expect(nn.cost, greaterThanOrEqualTo(a.cost - 1e-9));
      expect([...a.order]..sort(), List.generate(stops.length, (i) => i));
    }
  });

  test('handles 0, 1 and the maximum number of reports', () {
    expect(
        RescuePlanner.plan(startLat: startLat, startLng: startLng, stops: [])
            .order,
        isEmpty);
    expect(
        RescuePlanner.plan(
                startLat: startLat, startLng: startLng, stops: demo.sublist(0, 1))
            .order,
        [0]);
    final ten = randomStops(Random(1), RescuePlanner.maxStops);
    final plan =
        RescuePlanner.plan(startLat: startLat, startLng: startLng, stops: ten);
    expect(plan.order.length, RescuePlanner.maxStops);
    expect(
      () => RescuePlanner.plan(
          startLat: startLat,
          startLng: startLng,
          stops: randomStops(Random(2), RescuePlanner.maxStops + 1)),
      throwsArgumentError,
    );
  });

  test('an Urgent report pulls ahead of a closer Sighted one', () {
    // Sighted dog 1 km east, Urgent dog 1.5 km west: going west first
    // costs less waiting overall, even though east is closer.
    const stops = [
      PlanStop(id: 'sighted', lat: 13.78, lng: 121.0693, urgency: Urgency.sighted),
      PlanStop(id: 'urgent', lat: 13.78, lng: 121.0461, urgency: Urgency.urgent),
    ];
    final plan =
        RescuePlanner.plan(startLat: 13.78, startLng: 121.06, stops: stops);
    expect(plan.order, [1, 0]);
    final nn = RescuePlanner.nearestNeighbor(
        startLat: 13.78, startLng: 121.06, stops: stops);
    expect(nn.order, [0, 1]);
  });
}
