# AI: Rescue Run Planner (A* search)

A Verified Rescuer often has several open reports nearby. **Plan my run** lets them pick up to 10 reports and finds the visiting order that gets help to every animal soonest, giving Urgent cases more weight. It uses **A\* search**, a classic informed search algorithm from AI.

**Contents:** [Files](#files) · [Run it](#run-it) · [The problem](#the-problem-as-a-search-problem) · [Why A*](#why-a) · [Implementation](#implementation) · [Integration in the app](#integration-in-the-app) · [Testing](#testing) · [Results](#results) · [Screenshots](#screenshots) · [Limits](#limits) · [References](#references)

## Files

| File | What it is |
|---|---|
| `ai/rescue_planner.py` | Reference version of A* and the baseline methods (standard library only) |
| `ai/test_planner.py` | Checks A* against brute force on 300 random cases and checks the heuristic |
| `ai/compare.py` | Runs the comparison and writes `ai/results/` |
| `ai/results/summary.md` | Result tables (made by `compare.py`) |
| `ai/results/figures/` | Charts used below and in the presentation |
| `lib/utils/rescue_planner.dart` | Same algorithm in Dart, used by the app |
| `test/rescue_planner_test.dart` | Dart tests, including the same demo case as the Python test |
| `lib/screens/rescue_run_screen.dart` | The Plan my run screen |
| `lib/screens/report.dart` | Reports bulletin, where Verified Rescuers find the Plan my run card |

## Run it

```bash
python ai/test_planner.py     # should print "All planner tests passed."
python ai/compare.py          # needs pandas, numpy, matplotlib (same as data_science/)
flutter test                  # includes test/rescue_planner_test.dart
```

On Windows, if `python` is not found, use `py`. To keep the packages separate, make a virtual environment first:

```powershell
python -m venv .venv
.venv\Scripts\python -m pip install pandas numpy matplotlib
.venv\Scripts\python ai\test_planner.py
.venv\Scripts\python ai\compare.py
```

In the app: log in as a **Verified Rescuer** → Reports → **View All Reports** → **Plan my run** card → pick 2 to 10 reports → **Plan my run**. The card is hidden for everyone else.

## The problem as a search problem

**Goal:** visit every selected report, so that animals wait as little as possible.

**Cost (weighted waiting):** for each report, the km travelled before reaching it × its urgency weight (Urgent 3, Needs Help 2, Sighted 1). Distance stands in for time. This is the weighted version of the *minimum latency problem*, also called the traveling repairman or deliveryman problem [3].

| Part | In this problem |
|---|---|
| State | (where the rescuer is now, which reports are already visited) |
| Start state | (rescuer's phone location, none visited) |
| Goal test | all selected reports visited |
| Actions | drive to one report not visited yet |
| Step cost | distance of the drive × total weight of all reports still waiting |
| Heuristic h | Σ over waiting reports j of weight(j) × straight-line distance(here, j) |

**Why the step cost works:** every km driven delays every animal still waiting, so one leg costs `km × (weights still waiting)`. Adding up the legs gives exactly the weighted waiting of the whole route, and the cost of the rest of the trip depends only on the current state. That is what lets A* treat (current stop, visited set) as the state. This is the same state that the Held–Karp method uses for the traveling salesman problem [4].

**Why h is admissible:** no animal can be reached sooner than the straight line from where the rescuer is now, so h never overestimates the remaining cost. It is also consistent (`h(s) ≤ step cost + h(s')`, from the triangle inequality), so A* with a closed list always returns the best order [1, 2]. `test_planner.py` checks both points.

**Small example:** a Sighted dog is 1 km east of the rescuer and an Urgent dog is 1.5 km west.

| Order | Waiting | Total |
|---|---|---|
| East first (closest first) | Sighted waits 1 km × 1, Urgent waits 3.5 km × 3 | 11.5 |
| West first (A*) | Urgent waits 1.5 km × 3, Sighted waits 4 km × 1 | **8.5** |

Going to the closer dog first looks sensible but makes the Urgent animal wait more than twice as long. A* finds the better order. This exact case is a Dart unit test.

## Why A*

We looked at four ways to choose the visiting order:

| Approach | Finds the best order? | Speed for 10 reports | Verdict |
|---|---|---|---|
| Rules of thumb (closest first, urgent first, oldest first) | No | Instant | Fast, but often wrong (see [Results](#results)) |
| Brute force: try every order | Yes | 10! = 3,628,800 orders | Too slow on a phone |
| Uniform cost search (Dijkstra) | Yes | About 860 states | Correct, but explores blindly |
| **A\* search** | **Yes** | **About 170 states** | **Correct and fast** |

A* fits because:
1. **It guarantees the best order.** With an admissible heuristic, the first complete route A* takes off the queue is optimal [1]. The rules of thumb cannot promise that.
2. **It is fast enough for a phone.** The heuristic points the search toward promising orders, so it expands about 80% fewer states than uniform cost search with the same answer.
3. **The heuristic comes from data the app already has.** Every report has a latitude, a longitude and an urgency, and the straight-line distance is a natural lower bound.
4. **It is explainable.** The state, step cost and heuristic are standard textbook search concepts [2], so the result can be checked by hand on small cases.

We did not choose a learning-based method (for example, a neural network), because there is no history of completed rescue runs to train on, and a trained model cannot guarantee the best order.

## Implementation

The algorithm exists twice and both versions give the same answers:

| | Python (`ai/rescue_planner.py`) | Dart (`lib/utils/rescue_planner.dart`) |
|---|---|---|
| Purpose | Reference version, experiments, charts | Runs inside the app on the phone |
| Dependencies | Standard library only | Pure Dart (no Flutter or network), so it can be unit-tested |
| Priority queue | `heapq` | Small binary min-heap (`_MinHeap`), since Dart has none built in |
| Visited set | Bitmask (int) | Bitmask (int) |
| Distances | Haversine formula [5], Earth radius 6371.0088 km | Same |
| Baselines | Nearest neighbor, urgent first, oldest first, brute force | Nearest neighbor (shown in the app as the comparison) |

**How the Dart version works, step by step:**
1. Build a distance table between the rescuer and every selected report (node 0 = rescuer, node i + 1 = report i).
2. Number each state as `node × 2ⁿ + visited`, so the best cost, parent and closed flag of every state fit in flat lists instead of a hash map.
3. Put the start state in the priority queue, ordered by `f = g + h`.
4. Repeatedly take the state with the smallest `f`. If every report is visited, follow the parents back to get the order. Otherwise, add one new state for each report not yet visited.
5. Return a `RunPlan`: the order, the weighted waiting, the route length, and the km before reaching each stop.

**Size limit:** at most 10 reports per run (`RescuePlanner.maxStops`). The number of states grows as n × 2ⁿ (5,121 for 10 reports), so 10 keeps planning instant on a phone.

The main call in the app:

```dart
final plan = RescuePlanner.plan(
  startLat: lat,                              // rescuer's GPS position
  startLng: lng,
  stops: picked.map(PlanStop.fromReport).toList(),
);
// plan.order     -> visit order (indexes into `picked`)
// plan.totalKm   -> route length
// plan.arrivalKm -> km before reaching each stop
```

## Integration in the app

```mermaid
flowchart TD
    A[Reports bulletin] -->|Verified Rescuer only| B[Plan my run card]
    B --> C[Pick 2 to 10 open reports]
    G[Phone GPS location] --> D
    C --> D[RescuePlanner.plan - A* search]
    D --> E[Route map with numbered stops<br/>and ordered list]
    D --> F[Compare with closest-first order]
    E --> H[Open route in Google Maps]
```

| Step | What happens | Code |
|---|---|---|
| 1. Who can use it | The card only shows when the logged-in user is a Verified Rescuer, so regular users never see it | `_runPlannerCard()` in `lib/screens/report.dart`, using `ResponseService.isCurrentVerified` |
| 2. Picking reports | Lists open reports (not yet Rescued), closest first, with their urgency color. At most 10 can be ticked | `_picker()` in `lib/screens/rescue_run_screen.dart` |
| 3. Location | Uses the phone location that the app already keeps for the map. If location is off, the app's location banner asks for it and the button stays disabled | `ReportService.myLat` / `myLng`, `LocationBanner` |
| 4. Planning | Turns each report into a `PlanStop` and runs A*. It also runs nearest neighbor for the comparison message | `_makePlan()` |
| 5. Showing the plan | A map (OpenStreetMap tiles [7]) draws the route with numbered markers colored by urgency. A summary card shows the stop count, the route length and how much less the animals wait. The ordered list opens each report's details | `_result()`, `_routeMap()`, `_summaryCard()` |
| 6. Driving | **Open route in Google Maps** passes the start, the stops in order (as waypoints) and the last stop, so the rescuer gets real road directions [8] | `_openInMaps()` |

The planner only reads reports and does not change the database, so no new tables, migrations or permissions were needed.

## Testing

| Test | What it checks | Result |
|---|---|---|
| `ai/test_planner.py` | A* equals brute force on 300 random cases (1 to 7 reports); uniform cost search gives the same cost; A* never expands more states; no baseline beats A*; the heuristic is consistent on 200 random states; edge cases (0 or 1 report, more than 10, same urgency on a line, date order) | All pass |
| `test/rescue_planner_test.dart` | The distance matches the Python version; the demo case gives the same order and cost as Python; A* equals brute force on 150 random cases; 0, 1 and 10 reports work and 11 are refused; the Urgent-vs-closer example above | All pass (`flutter test`) |
| Manual test on a phone | As a Verified Rescuer: the card shows, the plan appears on the map, and Google Maps opens the route. As a regular user: the card is hidden | Verified Rescuer flow checked on an Android phone (see [Screenshots](#screenshots)) |

## Methods compared

| Method | Rule |
|---|---|
| **A\*** | Optimal order for the cost above |
| Nearest neighbor | Always go to the closest report next |
| Urgent first, then nearest | All Urgent first, then Needs Help, then Sighted; closest first inside each group |
| Oldest report first | First come, first served |

## Results

Full tables: [`ai/results/summary.md`](results/summary.md). Raw data: `ai/results/runs.csv` and `ai/results/search_effort.csv`.

We ran 1,400 simulated runs of 4 to 10 reports around Batangas City (fixed random seed 413, so the numbers can be reproduced), plus the open reports in `supabase/scripts/seed_demo.sql`. The runs are simulated because the demo seed has only 4 open reports and real user reports are private (`PRIVACY.md`).

| Method | Extra waiting vs A* | Found the best order | Avg route | Avg km before reaching an Urgent animal |
|---|---|---|---|---|
| **A\*** | **0%** | **100%** | 22.7 km | 8.7 km |
| Nearest neighbor | +7.9% | 35% | 22.5 km | 11.3 km |
| Urgent first, then nearest | +27.6% | 9% | 29.8 km | 6.4 km |
| Oldest report first | +100.2% | 0% | 37.1 km | 21.2 km |

- **Nearest neighbor** is a strong shortcut, but animals wait **7.9% longer** on average and it finds the best order in only 35% of runs. It also reaches Urgent animals later.
- **Urgent first** reaches Urgent animals soonest, but the zig-zagging makes everyone else wait, so total waiting is **27.6% worse** and the route is 31% longer.
- **Oldest first** doubles the waiting and has the longest routes.
- **A\*** balances both: Urgent animals come early, and the route stays almost as short as nearest neighbor's.
- The gap grows with run size: with 10 reports, nearest neighbor is +8.8% and urgent first is +39.9%.
- **The heuristic matters:** with 10 reports, A* expands about 170 states, while uniform cost search expands about 860, out of 5,121 possible. That is 80% less work, with the same optimal answer.
- On the demo data, A* and nearest neighbor agree (the kittens are right next to the start), and both beat urgent first (31.9 vs 53.5) and oldest first (79.0).

![Extra waiting by method](results/figures/extra_wait_by_method.png)

![Km travelled by method](results/figures/km_by_method.png)

![Search effort: A* vs uniform cost search](results/figures/search_effort.png)

![Example route: nearest neighbor vs A*](results/figures/example_route.png)

## Screenshots

Taken on an Android phone, logged in as a Verified Rescuer.

| 1. Plan my run card | 2. Picking reports | 3. The planned run | 4. Ordered list |
|---|---|---|---|
| <img src="screenshots/1-plan-card.jpg" width="200"> | <img src="screenshots/2-pick-reports.jpg" width="200"> | <img src="screenshots/3-planned-run.jpg" width="200"> | <img src="screenshots/4-planned-run-list.jpg" width="200"> |

1. **Reports list:** the Plan my run card appears under the title for Verified Rescuers only.
2. **Picking reports:** open reports, closest first, with their urgency color and distance. The button stays disabled until at least 2 are picked.
3. **The planned run:** the route from the rescuer (blue dot) through the stops in A* order, numbered and colored by urgency. In this run the best order happens to match the closest-first order, because the two Urgent dogs are also the closest, and the summary says so.
4. **Ordered list:** each stop with the km travelled before reaching it, and the button that opens the route in Google Maps.

## Limits

- Straight-line distances, not roads. The app labels the route "straight line" and offers the real route in Google Maps.
- One rescuer and one trip, with no time windows and no carrying limit.
- At most 10 reports, because the state space grows as n × 2ⁿ.
- The urgency weights (3 / 2 / 1) are a design choice. Changing them changes the trade-off between urgency and distance.
- The results use simulated reports, not real rescue data.

**Possible next steps:** road distances from a routing service, planning for several rescuers at once, and time windows (for example, a report that must be reached before dark).

## References

1. Hart, P. E., Nilsson, N. J., & Raphael, B. (1968). A formal basis for the heuristic determination of minimum cost paths. *IEEE Transactions on Systems Science and Cybernetics, 4*(2), 100–107. https://doi.org/10.1109/TSSC.1968.300136
2. Russell, S., & Norvig, P. (2021). *Artificial Intelligence: A Modern Approach* (4th ed.). Pearson. Chapter 3: Solving Problems by Searching (informed search, A*, admissible and consistent heuristics).
3. Blum, A., Chalasani, P., Coppersmith, D., Pulleyblank, W. R., Raghavan, P., & Sudan, M. (1994). The minimum latency problem. In *Proceedings of the 26th Annual ACM Symposium on Theory of Computing (STOC '94)* (pp. 163–171). https://doi.org/10.1145/195058.195125
4. Held, M., & Karp, R. M. (1962). A dynamic programming approach to sequencing problems. *Journal of the Society for Industrial and Applied Mathematics, 10*(1), 196–210.
5. Sinnott, R. W. (1984). Virtues of the haversine. *Sky and Telescope, 68*(2), 159.
6. Original Pawnder app (Flutter and Supabase), IT 331 Group 2. https://github.com/deynblip/IT331_FinalProject_Pawnder
7. flutter_map package (map widget) and OpenStreetMap tiles. https://pub.dev/packages/flutter_map · https://www.openstreetmap.org/copyright
8. Google Maps URLs (directions with waypoints). https://developers.google.com/maps/documentation/urls/get-started
