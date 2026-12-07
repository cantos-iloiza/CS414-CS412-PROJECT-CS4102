"""
rescue_planner.py - A* search for Pawnder's "Plan my run" feature.

The problem
-----------
A Verified Rescuer picks several open stray reports and wants to know the
best order to visit them. Every kilometre the rescuer travels is one more
kilometre that EVERY animal not yet reached has to keep waiting, and an
Urgent animal's wait counts more than a Sighted one's.

    cost of a route = sum over reports of  weight(urgency) x km travelled
                                           before reaching that report

    weights: Urgent = 3, Needs Help = 2, Sighted = 1

(This is the "weighted minimum latency" problem. Distance stands in for
time, because the app only knows straight-line distances.)

The search
----------
State      (current stop, set of reports already visited)
Start      (rescuer's location, {})
Goal       every selected report visited
Action     drive to one report that is not visited yet
Step cost  d(current, next) x (sum of weights of all reports not yet
           visited, including next)   <- each km delays all of them
Heuristic  h = sum over unvisited j of weight(j) x d(current, j)
           Each animal j will be reached no earlier than the straight-line
           distance d(current, j) from here (triangle inequality), so h never
           overestimates (admissible) and is also consistent.

Because the step cost only depends on (current, visited), the state is
Markov and A* with a closed set returns the optimal order.

This file is the reference implementation. The app uses the same algorithm
in lib/utils/rescue_planner.dart, and both are checked against the same
test case (see test/rescue_planner_test.dart and ai/test_planner.py).

Uses only the Python standard library.
"""

from __future__ import annotations

import heapq
import itertools
import math
import time
from dataclasses import dataclass, field
from datetime import datetime

# Weight of one kilometre of waiting, by urgency (database values).
URGENCY_WEIGHT = {"urgent": 3.0, "needs_help": 2.0, "sighted": 1.0}

# Above this, the number of states (n x 2^n) gets too big for a phone.
MAX_STOPS = 10


@dataclass(frozen=True)
class Stop:
    """One stray report the rescuer selected."""
    id: str
    lat: float
    lng: float
    urgency: str  # 'urgent' | 'needs_help' | 'sighted'
    created_at: datetime | None = None

    @property
    def weight(self) -> float:
        return URGENCY_WEIGHT[self.urgency]


@dataclass
class Plan:
    """Result of one planning method."""
    method: str
    order: list[int]              # indexes into the stops list
    cost: float                   # weighted waiting (km), lower is better
    total_km: float               # length of the whole route
    arrival_km: list[float]       # km travelled before reaching each stop (route order)
    nodes_expanded: int = 0       # search effort (0 for the greedy methods)
    seconds: float = 0.0
    extra: dict = field(default_factory=dict)


# ----------------------------------------------------------------- distance

EARTH_RADIUS_KM = 6371.0088


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    """Straight-line (great-circle) distance in km."""
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = p2 - p1
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * EARTH_RADIUS_KM * math.asin(min(1.0, math.sqrt(a)))


def distance_matrix(start: tuple[float, float], stops: list[Stop]) -> list[list[float]]:
    """Node 0 = the rescuer's start, node i+1 = stops[i]."""
    pts = [start] + [(s.lat, s.lng) for s in stops]
    return [[haversine_km(a[0], a[1], b[0], b[1]) for b in pts] for a in pts]


# ----------------------------------------------------------------- scoring

def evaluate(order: list[int], stops: list[Stop], dist: list[list[float]], method: str) -> Plan:
    """Scores any visiting order with the same cost function."""
    travelled = 0.0
    cost = 0.0
    arrivals = []
    here = 0
    for i in order:
        travelled += dist[here][i + 1]
        arrivals.append(travelled)
        cost += stops[i].weight * travelled
        here = i + 1
    return Plan(method, list(order), cost, travelled, arrivals)


# ----------------------------------------------------------------- A*

def _heuristic(here: int, visited: int, stops: list[Stop], dist) -> float:
    h = 0.0
    for j, s in enumerate(stops):
        if not visited & (1 << j):
            h += s.weight * dist[here][j + 1]
    return h


def a_star(start: tuple[float, float], stops: list[Stop], use_heuristic: bool = True) -> Plan:
    """Optimal order by A*. With use_heuristic=False it is Uniform Cost
    Search (Dijkstra), used to show how much the heuristic saves."""
    n = len(stops)
    if n > MAX_STOPS:
        raise ValueError(f"at most {MAX_STOPS} stops")
    method = "A*" if use_heuristic else "Uniform cost (no heuristic)"
    t0 = time.perf_counter()
    if n == 0:
        return Plan(method, [], 0.0, 0.0, [])

    dist = distance_matrix(start, stops)
    weights = [s.weight for s in stops]
    full = (1 << n) - 1
    h = (lambda here, vis: _heuristic(here, vis, stops, dist)) if use_heuristic else (lambda here, vis: 0.0)

    # frontier entries: (f, tie-breaker, g, node, visited)
    counter = itertools.count()
    start_state = (0, 0)
    best_g = {start_state: 0.0}
    parent: dict[tuple[int, int], tuple[int, int] | None] = {start_state: None}
    frontier = [(h(0, 0), next(counter), 0.0, 0, 0)]
    closed = set()
    expanded = 0

    while frontier:
        f, _, g, here, visited = heapq.heappop(frontier)
        state = (here, visited)
        if state in closed:
            continue
        closed.add(state)

        if visited == full:  # goal: rebuild the path
            order = []
            s = state
            while parent[s] is not None:
                order.append(s[0] - 1)
                s = parent[s]
            order.reverse()
            plan = evaluate(order, stops, dist, method)
            plan.nodes_expanded = expanded
            plan.seconds = time.perf_counter() - t0
            assert abs(plan.cost - g) < 1e-6
            return plan

        expanded += 1
        waiting = sum(weights[j] for j in range(n) if not visited & (1 << j))
        for j in range(n):
            if visited & (1 << j):
                continue
            nxt = (j + 1, visited | (1 << j))
            if nxt in closed:
                continue
            g2 = g + dist[here][j + 1] * waiting
            if g2 < best_g.get(nxt, math.inf) - 1e-12:
                best_g[nxt] = g2
                parent[nxt] = state
                heapq.heappush(frontier, (g2 + h(nxt[0], nxt[1]), next(counter), g2, nxt[0], nxt[1]))

    raise RuntimeError("no route found")  # cannot happen


# ----------------------------------------------------------------- baselines

def brute_force(start, stops: list[Stop]) -> Plan:
    """Tries every order (n!). Only for checking A* on small cases."""
    dist = distance_matrix(start, stops)
    t0 = time.perf_counter()
    best = None
    count = 0
    for perm in itertools.permutations(range(len(stops))):
        count += 1
        p = evaluate(list(perm), stops, dist, "Brute force")
        if best is None or p.cost < best.cost:
            best = p
    best.nodes_expanded = count
    best.seconds = time.perf_counter() - t0
    return best


def date_order(start, stops: list[Stop]) -> Plan:
    """First come, first served: oldest report first (how a group chat
    usually handles it)."""
    dist = distance_matrix(start, stops)
    order = sorted(range(len(stops)), key=lambda i: (stops[i].created_at or datetime.min, i))
    return evaluate(order, stops, dist, "Oldest report first")


def nearest_neighbor(start, stops: list[Stop]) -> Plan:
    """Greedy: always drive to the closest report not visited yet."""
    dist = distance_matrix(start, stops)
    left = set(range(len(stops)))
    here, order = 0, []
    while left:
        j = min(left, key=lambda k: (dist[here][k + 1], k))
        order.append(j)
        left.remove(j)
        here = j + 1
    return evaluate(order, stops, dist, "Nearest neighbor")


def urgency_then_nearest(start, stops: list[Stop]) -> Plan:
    """Common-sense rule: all Urgent first, then Needs Help, then Sighted;
    inside each group, go to the closest one next."""
    dist = distance_matrix(start, stops)
    left = set(range(len(stops)))
    here, order = 0, []
    while left:
        top = max(stops[k].weight for k in left)
        group = [k for k in left if stops[k].weight == top]
        j = min(group, key=lambda k: (dist[here][k + 1], k))
        order.append(j)
        left.remove(j)
        here = j + 1
    return evaluate(order, stops, dist, "Urgent first, then nearest")


ALL_METHODS = {
    "A*": a_star,
    "Nearest neighbor": nearest_neighbor,
    "Urgent first, then nearest": urgency_then_nearest,
    "Oldest report first": date_order,
}
