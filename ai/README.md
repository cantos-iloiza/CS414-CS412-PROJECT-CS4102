# AI: Rescue Run Planner (A* search)

A Verified Rescuer often has several open reports nearby. **Plan my run** lets them pick up to 10 reports and finds the visiting order that gets help to every animal soonest, giving Urgent cases more weight. It uses **A\* search**.

| File | What it is |
|---|---|
| `ai/rescue_planner.py` | Reference version of A* and the baseline methods (standard library only) |
| `ai/test_planner.py` | Checks A* against brute force on 300 random cases and checks the heuristic |
| `ai/compare.py` | Runs the comparison and writes `ai/results/` |
| `ai/results/summary.md` | Result tables (made by `compare.py`) |
| `ai/results/figures/` | Charts for the presentation |
| `lib/utils/rescue_planner.dart` | Same algorithm in Dart, used by the app |
| `test/rescue_planner_test.dart` | Dart tests, including the same demo case as the Python test |
| `lib/screens/rescue_run_screen.dart` | The Plan my run screen |

## Run it

```bash
python ai/test_planner.py     # should print "All planner tests passed."
python ai/compare.py          # needs pandas, numpy, matplotlib (same as data_science/)
flutter test                  # includes test/rescue_planner_test.dart
```

In the app: log in as a **Verified Rescuer** → Reports → **View All Reports** → **Plan my run** card → pick 2 to 10 reports → **Plan my run**. The card is hidden for everyone else.

## The problem as a search problem

**Goal:** visit every selected report, so that animals wait as little as possible.

**Cost (weighted waiting):** for each report, the km travelled before reaching it × its urgency weight (Urgent 3, Needs Help 2, Sighted 1). Distance stands in for time.

| Part | In this problem |
|---|---|
| State | (where the rescuer is now, which reports are already visited) |
| Start state | (rescuer's phone location, none visited) |
| Goal test | all selected reports visited |
| Actions | drive to one report not visited yet |
| Step cost | distance of the drive × total weight of all reports still waiting |
| Heuristic h | Σ over waiting reports j of weight(j) × straight-line distance(here, j) |

**Why the step cost works:** every km driven delays every animal still waiting, so one leg costs `km × (weights still waiting)`. Adding up the legs gives exactly the weighted waiting of the whole route, and the cost of the rest of the trip depends only on the current state. That is what lets A* treat (current stop, visited set) as the state.

**Why h is admissible:** no animal can be reached sooner than the straight line from where the rescuer is now, so h never overestimates the remaining cost. It is also consistent (`h(s) ≤ step cost + h(s')`, from the triangle inequality), so A* with a closed list always returns the best order. `test_planner.py` checks both points.

## Methods compared

| Method | Rule |
|---|---|
| **A\*** | Optimal order for the cost above |
| Nearest neighbor | Always go to the closest report next |
| Urgent first, then nearest | All Urgent first, then Needs Help, then Sighted; closest first inside each group |
| Oldest report first | First come, first served |

## Results (from `ai/results/summary.md`)

1,400 simulated runs of 4 to 10 reports around Batangas City, plus the open reports in `supabase/scripts/seed_demo.sql`. The runs are simulated because the demo seed has only 4 open reports and real user reports are private (`PRIVACY.md`).

- **Nearest neighbor** is a strong shortcut, but animals wait **7.9% longer** on average and it finds the best order in only 35% of runs. It also reaches Urgent animals later (11.3 km on average vs 8.7 km with A*).
- **Urgent first** reaches Urgent animals soonest (6.4 km), but the zig-zagging makes everyone else wait, so total waiting is **27.6% worse** and the route is 31% longer (29.8 km vs 22.7 km).
- **Oldest first** doubles the waiting (**+100%**) and has the longest routes (37.1 km).
- A* balances both: Urgent animals come early, and the route stays almost as short as nearest neighbor's (22.7 km vs 22.5 km).
- The gap grows with run size: with 10 reports, nearest neighbor is +8.8% and urgent first is +39.9%.
- **The heuristic matters:** with 10 reports, A* expands about 170 states, while uniform cost search (no heuristic) expands about 860, out of 5,121 possible. That is 80% less work, with the same optimal answer.
- On the demo data, A* and nearest neighbor agree (the kittens are right next to the start), and both beat urgent first (31.9 vs 53.5) and oldest first (79.0).

Charts: `extra_wait_by_method.png`, `km_by_method.png`, `search_effort.png`, `example_route.png`.

## Limits

- Straight-line distances, not roads. The app shows "straight line" and offers the real route in Google Maps.
- One rescuer and one trip, with no time windows and no carrying limit.
- At most 10 reports, because the state space grows as n × 2ⁿ.
- The urgency weights (3 / 2 / 1) are a design choice. Changing them changes the trade-off between urgency and distance.

## Presentation outline (about 8 to 10 minutes)

1. **Problem (1 min):** rescuers juggle several reports, and the order matters. Show the Reports bulletin.
2. **Why A\* (1 min):** we need the best order (not just a good one) and fast enough for a phone; A* with an admissible heuristic guarantees both for up to 10 stops. Greedy methods are fast but not optimal; brute force is optimal but 10! = 3.6 million orders.
3. **How it works (3 min):** walk through the table above: state, step cost, heuristic, and why h never overestimates. Show `example_route.png`.
4. **Results (2 min):** `extra_wait_by_method.png`, `km_by_method.png`, `search_effort.png`.
5. **In the app (2 min):** live demo of Plan my run as a Verified Rescuer, then open the route in Google Maps.
6. **Limits and next steps (1 min):** road distances (routing API), several rescuers, time windows.
