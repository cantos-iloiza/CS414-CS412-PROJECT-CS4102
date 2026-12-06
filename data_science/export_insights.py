"""
export_insights.py - Write assets/insights.json for the Pawnder Insights screen.

Every number is calculated from the cleaned data when the script runs (through
rabies_analysis.py, the same functions explore.py uses). Nothing is typed in by hand.

Same rules as explore.py:
  - suspect rows are kept out of trends (they appear with status "excluded")
  - years a country did not report stay missing (status "no_data", deaths null)
  - Brunei and Singapore are marked rabies-free

Run from anywhere:  python data_science/export_insights.py
Uses only pandas, numpy and the Python standard library.
"""

import json
from datetime import date

import rabies_analysis as ra
from rabies_analysis import ASEAN, RABIES_FREE

OUT_PATH = ra.REPO_ROOT / "assets" / "insights.json"


# =============================================================================
# 1. LOAD + ANALYZE (shared functions)
# =============================================================================
df = ra.load_clean()
pop, _ = ra.load_population()
HAS_POP = pop is not None
if HAS_POP:
    df = ra.add_population(df, pop)

trend = ra.trend_rows(df)
ph = ra.ph_summary(trend)
win_years, _, _ = ra.comparison_window(trend)
ranking = ra.rank_totals(df, win_years)
reported_in_window = set(ra.window_rows(df, win_years)["country"])

ph_series = ph["series"]
first, last = ph["first_year"], ph["last_year"]
win_label = f"{win_years[0]}–{win_years[-1]}"           # en dash for display
early_label = "{}–{}".format(*ph["early_years"])
recent_label = "{}–{}".format(*ph["recent_years"])
asean_total = int(ranking.sum())
ph_total = int(ranking["Philippines"])
ph_share = ph_total / asean_total * 100
recent_rise = (ph["avg_recent"] / ph["avg_early"] - 1) * 100


# =============================================================================
# 2. BUILD THE JSON SECTIONS
# =============================================================================

# --- Headlines: 4 short facts for the cards ---------------------------------
latest_is_peak = ph["peak_year"] == last
headlines = [
    {
        "value": f"{int(ph_series[last]):,}",
        "label": f"rabies deaths in the Philippines in {last}",
        "detail": (f"That is {'the highest yearly count since ' + str(first) if latest_is_peak else 'the latest yearly count'}"
                   f", and {ph['pct_change']:.0f}% more than the {int(ph_series[first])} "
                   f"deaths reported in {first}."),
    },
    {
        "value": f"{abs(recent_rise):.0f}%",
        "label": (f"{'more' if recent_rise >= 0 else 'fewer'} deaths per year in "
                  f"{recent_label} than in {early_label}"),
        "detail": (f"The Philippines averaged {ph['avg_recent']:.1f} deaths a year in "
                   f"{recent_label}, compared with {ph['avg_early']:.1f} a year in "
                   f"{early_label}."),
    },
    {
        "value": f"{ph_share:.0f}%",
        "label": f"of ASEAN's reported rabies deaths ({win_label}) were in the Philippines",
        "detail": (f"{ph_total:,} of the region's {asean_total:,} reported deaths, "
                   f"more than any other ASEAN country."),
    },
    {
        "value": f"{len(RABIES_FREE)} of {len(ASEAN)}",
        "label": "ASEAN countries are rabies-free",
        "detail": (f"{' and '.join(RABIES_FREE)} report no rabies deaths, which shows "
                   f"that ending rabies is possible in this region."),
    },
]

# --- Countries: every ASEAN country, every year in the dataset's range -------
all_years = range(int(df["year"].min()), int(df["year"].max()) + 1)


def country_entry(name):
    rows = df[df["country"] == name].set_index("year")
    series = []
    for yr in all_years:
        if yr not in rows.index:
            # Not reported: keep it missing (null), never 0.
            series.append({"year": yr, "deaths": None, "status": "no_data"})
        else:
            series.append({
                "year": yr,
                "deaths": int(rows.at[yr, "deaths"]),
                "status": "excluded" if bool(rows.at[yr, "suspect"]) else "ok",
            })
    code = df.loc[df["country"] == name, "code"].iloc[0]
    return {"name": name, "code": code, "rabies_free": name in RABIES_FREE,
            "series": series}


# Philippines first, then the rest in ranking order (most deaths first).
country_order = ["Philippines"] + [c for c in ranking.index if c != "Philippines"]
countries = [country_entry(c) for c in country_order]


# --- Ranking ------------------------------------------------------------------
def ranking_list(values, digits):
    return [{
        "country": c,
        "value": round(float(v), digits) if digits else int(v),
        "rabies_free": c in RABIES_FREE,
        # False when a country has no rows at all in the window (Brunei),
        # so the app can say "no reports" instead of showing a misleading 0.
        "has_data": c in reported_in_window,
    } for c, v in values.items()]


ranking_json = {"years": win_label, "total": ranking_list(ranking, 0)}
if HAS_POP:
    ranking_json["per_million"] = ranking_list(ra.rank_per_million(df, win_years), 2)

# --- Why it matters (based on the findings) ---------------------------------
why_it_matters = [
    (f"The Philippines reports more rabies deaths than any other ASEAN country, "
     f"and the yearly count reached {int(ph_series[last])} in {last}."),
    "Almost all human rabies comes from the bite of an infected dog, and many of "
    "those dogs are unvaccinated strays.",
    "Reporting a stray in Pawnder helps rescuers reach animals sooner, so they can "
    "be cared for, vaccinated and rehomed instead of left on the street.",
]

# --- Notes (limitations) ------------------------------------------------------
notes = [
    "These are reported deaths. Some countries count only lab-confirmed cases, "
    "so the real numbers are likely higher.",
    "Values that looked like reporting errors are marked \"excluded\", and years "
    "a country did not report are shown as \"no data\"."
    + ("" if HAS_POP else " Totals are not adjusted for population size."),
]


# =============================================================================
# 3. SAVE
# =============================================================================
insights = {
    "title": "Rabies in ASEAN",
    "source": "WHO Global Health Observatory via Our World in Data (CC BY-NC-SA 4.0)",
    "updated": date.today().isoformat(),
    "headlines": headlines,
    "countries": countries,
    "ranking": ranking_json,
    "why_it_matters": why_it_matters,
    "notes": notes,
}

OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
with open(OUT_PATH, "w", encoding="utf-8") as f:
    json.dump(insights, f, indent=2, ensure_ascii=False)

print(f"Saved {OUT_PATH.relative_to(ra.REPO_ROOT)}: {len(headlines)} headlines, "
      f"{len(countries)} countries x {len(all_years)} years, "
      f"per_million={'yes' if HAS_POP else 'no (no population data)'}")
