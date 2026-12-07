"""
test_planner.py - Checks that A* really finds the best order.

Run:  python ai/test_planner.py
"""

import random
import sys
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rescue_planner as rp  # noqa: E402

# Shared test case: the 4 open demo reports from supabase/scripts/seed_demo.sql,
# with the rescuer starting at BatStateU Alangilan. The Dart test
# (test/rescue_planner_test.dart) uses the same numbers.
START = (13.7840, 121.0740)
# created_at = hours before "now", as in the seed script.
_NOW = datetime(2026, 12, 6, 12, 0)
DEMO = [
    rp.Stop("market_dog", 13.7565, 121.0583, "urgent", _NOW - timedelta(hours=2)),
    rp.Stop("alangilan_kittens", 13.7867, 121.0728, "needs_help", _NOW - timedelta(hours=5)),
    rp.Stop("pallocan_dog", 13.7648, 121.0572, "sighted", _NOW - timedelta(days=1)),
    rp.Stop("kumintang_dog", 13.7500, 121.0536, "urgent", _NOW - timedelta(hours=3)),
]


def test_demo_case():
    best = rp.a_star(START, DEMO)
    brute = rp.brute_force(START, DEMO)
    assert abs(best.cost - brute.cost) < 1e-9, (best.cost, brute.cost)
    print("demo order:", [DEMO[i].id for i in best.order])
    print(f"demo cost: {best.cost:.4f}  total km: {best.total_km:.4f}")
    return best


def test_matches_brute_force(trials=300):
    rng = random.Random(7)
    for _ in range(trials):
        n = rng.randint(1, 7)
        start = (13.78 + rng.uniform(-0.05, 0.05), 121.06 + rng.uniform(-0.05, 0.05))
        stops = [
            rp.Stop(str(i), 13.78 + rng.uniform(-0.06, 0.06), 121.06 + rng.uniform(-0.06, 0.06),
                    rng.choice(list(rp.URGENCY_WEIGHT)))
            for i in range(n)
        ]
        a = rp.a_star(start, stops)
        u = rp.a_star(start, stops, use_heuristic=False)
        b = rp.brute_force(start, stops)
        assert abs(a.cost - b.cost) < 1e-9
        assert abs(u.cost - b.cost) < 1e-9
        assert a.nodes_expanded <= u.nodes_expanded
        assert sorted(a.order) == list(range(n))
        for name, method in rp.ALL_METHODS.items():
            assert method(start, stops).cost >= a.cost - 1e-9, name


def test_heuristic_is_consistent(trials=200):
    """h(s) <= step cost + h(s') for every move, so A* stays optimal."""
    rng = random.Random(11)
    for _ in range(trials):
        n = rng.randint(2, 6)
        stops = [rp.Stop(str(i), 13.78 + rng.uniform(-0.05, 0.05), 121.06 + rng.uniform(-0.05, 0.05),
                         rng.choice(list(rp.URGENCY_WEIGHT))) for i in range(n)]
        dist = rp.distance_matrix((13.78, 121.06), stops)
        visited = rng.randrange(0, 1 << n)
        here = 0 if visited == 0 else rng.choice([j + 1 for j in range(n) if visited & (1 << j)])
        waiting = sum(s.weight for j, s in enumerate(stops) if not visited & (1 << j))
        h = rp._heuristic(here, visited, stops, dist)
        for j in range(n):
            if not visited & (1 << j):
                step = dist[here][j + 1] * waiting
                assert h <= step + rp._heuristic(j + 1, visited | (1 << j), stops, dist) + 1e-9


def test_edge_cases():
    assert rp.a_star(START, []).order == []
    one = rp.a_star(START, DEMO[:1])
    assert one.order == [0]
    try:
        rp.a_star(START, [DEMO[0]] * (rp.MAX_STOPS + 1))
        raise AssertionError("should refuse too many stops")
    except ValueError:
        pass
    # Same urgency everywhere and all on one road: visit in distance order.
    line = [rp.Stop(str(i), 13.78, 121.06 + 0.01 * k, "sighted") for i, k in enumerate([3, 1, 2])]
    assert rp.a_star((13.78, 121.06), line).order == [1, 2, 0]
    # Date order uses created_at, oldest first.
    now = datetime(2026, 12, 6)
    dated = [rp.Stop("new", 13.78, 121.07, "sighted", now),
             rp.Stop("old", 13.78, 121.08, "sighted", now - timedelta(days=1))]
    assert rp.date_order((13.78, 121.06), dated).order == [1, 0]


if __name__ == "__main__":
    test_demo_case()
    test_matches_brute_force()
    test_heuristic_is_consistent()
    test_edge_cases()
    print("All planner tests passed.")
