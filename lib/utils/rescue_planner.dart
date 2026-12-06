import 'dart:math' as math;

import '../models/stray_report.dart';

// =============================================================
// RESCUE RUN PLANNER (A* search)
// =============================================================
//
// A Verified Rescuer picks several open reports and gets the best order
// to visit them. Every km the rescuer travels is one more km that every
// animal not reached yet keeps waiting, and Urgent animals count more:
//
//   cost = sum over reports of weight(urgency) x km travelled before
//          reaching that report        (Urgent 3, Needs Help 2, Sighted 1)
//
// Search problem
//   State      (current stop, set of visited reports) - set kept as bits
//   Step cost  distance(current, next) x weight of ALL reports still waiting
//   Heuristic  sum over waiting reports j of weight(j) x distance(current, j)
//              (no animal can be reached sooner than the straight line from
//              here, so h never overestimates: A* returns the best order)
//
// Same algorithm as ai/rescue_planner.py (the Python version used for the
// comparison in ai/results/summary.md). Pure Dart: no Flutter, no network.

/// One report the rescuer selected.
class PlanStop {
  final String id;
  final double lat;
  final double lng;
  final Urgency urgency;

  const PlanStop({
    required this.id,
    required this.lat,
    required this.lng,
    required this.urgency,
  });

  factory PlanStop.fromReport(StrayReport r) =>
      PlanStop(id: r.id, lat: r.lat, lng: r.lng, urgency: r.urgency);

  double get weight => RescuePlanner.weightOf(urgency);
}

/// The planned run.
class RunPlan {
  /// Visit order, as indexes into the stops given to the planner.
  final List<int> order;

  /// Weighted waiting (lower is better).
  final double cost;

  /// Length of the whole route in km (straight lines).
  final double totalKm;

  /// Km travelled before reaching each stop, in visit order.
  final List<double> arrivalKm;

  /// States A* expanded (0 for the greedy method).
  final int nodesExpanded;

  const RunPlan({
    required this.order,
    required this.cost,
    required this.totalKm,
    required this.arrivalKm,
    this.nodesExpanded = 0,
  });
}

class RescuePlanner {
  /// Most reports in one run. States grow as n x 2^n, so 10 keeps the
  /// search instant on a phone (about 170 states expanded on average).
  static const int maxStops = 10;

  static double weightOf(Urgency u) {
    switch (u) {
      case Urgency.urgent:
        return 3;
      case Urgency.needsHelp:
        return 2;
      case Urgency.sighted:
        return 1;
    }
  }

  static const double _earthRadiusKm = 6371.0088;

  /// Straight-line (great-circle) distance in km.
  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    double rad(double d) => d * math.pi / 180;
    final double p1 = rad(lat1), p2 = rad(lat2);
    final double dp = p2 - p1, dl = rad(lng2 - lng1);
    final double sinLat = math.sin(dp / 2), sinLng = math.sin(dl / 2);
    final double a =
        sinLat * sinLat + math.cos(p1) * math.cos(p2) * sinLng * sinLng;
    return 2 * _earthRadiusKm * math.asin(math.min(1.0, math.sqrt(a)));
  }

  /// Node 0 = the rescuer, node i + 1 = stops[i].
  static List<List<double>> _matrix(
      double startLat, double startLng, List<PlanStop> stops) {
    final lats = [startLat, ...stops.map((s) => s.lat)];
    final lngs = [startLng, ...stops.map((s) => s.lng)];
    return [
      for (int a = 0; a < lats.length; a++)
        [
          for (int b = 0; b < lats.length; b++)
            distanceKm(lats[a], lngs[a], lats[b], lngs[b]),
        ],
    ];
  }

  /// Scores any visit order with the cost above.
  static RunPlan evaluate(
      double startLat, double startLng, List<PlanStop> stops, List<int> order,
      {int nodesExpanded = 0}) {
    final dist = _matrix(startLat, startLng, stops);
    double travelled = 0, cost = 0;
    int here = 0;
    final arrivals = <double>[];
    for (final i in order) {
      travelled += dist[here][i + 1];
      arrivals.add(travelled);
      cost += stops[i].weight * travelled;
      here = i + 1;
    }
    return RunPlan(
      order: List.unmodifiable(order),
      cost: cost,
      totalKm: travelled,
      arrivalKm: List.unmodifiable(arrivals),
      nodesExpanded: nodesExpanded,
    );
  }

  /// Best visit order by A* search.
  /// [useHeuristic] = false gives Uniform Cost Search (for comparison).
  static RunPlan plan({
    required double startLat,
    required double startLng,
    required List<PlanStop> stops,
    bool useHeuristic = true,
  }) {
    final int n = stops.length;
    if (n > maxStops) {
      throw ArgumentError('Pick at most $maxStops reports.');
    }
    if (n == 0) {
      return const RunPlan(order: [], cost: 0, totalKm: 0, arrivalKm: []);
    }

    final dist = _matrix(startLat, startLng, stops);
    final weights = [for (final s in stops) s.weight];
    final int full = (1 << n) - 1;
    final int sets = 1 << n;

    // Flat tables indexed by state = node * 2^n + visited.
    final int states = (n + 1) * sets;
    final bestG = List<double>.filled(states, double.infinity);
    final parent = List<int>.filled(states, -1);
    final closed = List<bool>.filled(states, false);

    double h(int here, int visited) {
      if (!useHeuristic) return 0;
      double sum = 0;
      for (int j = 0; j < n; j++) {
        if (visited & (1 << j) == 0) sum += weights[j] * dist[here][j + 1];
      }
      return sum;
    }

    final frontier = _MinHeap();
    int seq = 0;
    bestG[0] = 0;
    frontier.push(_Entry(h(0, 0), seq++, 0, 0, 0));
    int expanded = 0;

    while (frontier.isNotEmpty) {
      final e = frontier.pop();
      final int state = e.node * sets + e.visited;
      if (closed[state]) continue;
      closed[state] = true;

      if (e.visited == full) {
        // Goal reached: follow the parents back to the start.
        final order = <int>[];
        int s = state;
        while (parent[s] != -1) {
          order.add(s ~/ sets - 1);
          s = parent[s];
        }
        return evaluate(startLat, startLng, stops, order.reversed.toList(),
            nodesExpanded: expanded);
      }

      expanded++;
      double waiting = 0;
      for (int j = 0; j < n; j++) {
        if (e.visited & (1 << j) == 0) waiting += weights[j];
      }
      for (int j = 0; j < n; j++) {
        if (e.visited & (1 << j) != 0) continue;
        final int nextVisited = e.visited | (1 << j);
        final int next = (j + 1) * sets + nextVisited;
        if (closed[next]) continue;
        final double g2 = e.g + dist[e.node][j + 1] * waiting;
        if (g2 < bestG[next] - 1e-12) {
          bestG[next] = g2;
          parent[next] = state;
          frontier.push(
              _Entry(g2 + h(j + 1, nextVisited), seq++, g2, j + 1, nextVisited));
        }
      }
    }
    throw StateError('No route found'); // cannot happen
  }

  /// Greedy baseline: always go to the closest report not visited yet.
  static RunPlan nearestNeighbor({
    required double startLat,
    required double startLng,
    required List<PlanStop> stops,
  }) {
    final dist = _matrix(startLat, startLng, stops);
    final left = List<int>.generate(stops.length, (i) => i);
    final order = <int>[];
    int here = 0;
    while (left.isNotEmpty) {
      int best = left.first;
      for (final k in left) {
        if (dist[here][k + 1] < dist[here][best + 1]) best = k;
      }
      order.add(best);
      left.remove(best);
      here = best + 1;
    }
    return evaluate(startLat, startLng, stops, order);
  }
}

// ------------------------------------------------------------- priority queue

class _Entry {
  final double f; // g + h
  final int seq; // tie-breaker: earlier entries first
  final double g;
  final int node;
  final int visited;
  const _Entry(this.f, this.seq, this.g, this.node, this.visited);

  bool before(_Entry o) => f < o.f || (f == o.f && seq < o.seq);
}

/// Small binary min-heap (Dart core has no priority queue).
class _MinHeap {
  final List<_Entry> _a = [];

  bool get isNotEmpty => _a.isNotEmpty;

  void push(_Entry e) {
    _a.add(e);
    int i = _a.length - 1;
    while (i > 0) {
      final int p = (i - 1) >> 1;
      if (!_a[i].before(_a[p])) break;
      final t = _a[i];
      _a[i] = _a[p];
      _a[p] = t;
      i = p;
    }
  }

  _Entry pop() {
    final top = _a.first;
    final last = _a.removeLast();
    if (_a.isNotEmpty) {
      _a[0] = last;
      int i = 0;
      while (true) {
        final int l = 2 * i + 1, r = l + 1;
        int m = i;
        if (l < _a.length && _a[l].before(_a[m])) m = l;
        if (r < _a.length && _a[r].before(_a[m])) m = r;
        if (m == i) break;
        final t = _a[i];
        _a[i] = _a[m];
        _a[m] = t;
        i = m;
      }
    }
    return top;
  }
}
