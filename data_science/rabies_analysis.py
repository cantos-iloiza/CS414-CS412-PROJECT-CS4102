"""
rabies_analysis.py - Shared analysis functions for the ASEAN rabies data.

Used by:
  explore.py          (prints the analysis and draws the charts)
  export_insights.py  (writes assets/insights.json for the Pawnder app)

Keeping the calculations here means both scripts always agree on the numbers.
Uses only pandas and numpy.
"""

from pathlib import Path

import numpy as np
import pandas as pd

# --- Paths (built from this file's location, so they work from any folder) ---
REPO_ROOT = Path(__file__).resolve().parent.parent
CLEAN_PATH = REPO_ROOT / "data_science" / "data" / "clean" / "rabies_deaths_clean.csv"
RAW_DIR = REPO_ROOT / "data_science" / "data" / "raw"

# --- Decisions made for this project ---
ASEAN = [
    "Brunei", "Cambodia", "Indonesia", "Laos", "Malaysia",
    "Myanmar", "Philippines", "Singapore", "Thailand", "Vietnam",
]
RABIES_FREE = ["Brunei", "Singapore"]  # report 0 deaths every year
MIN_YEARS_FOR_TREND = 5                # need at least 5 years to talk about a trend
WINDOW = 5                             # length of the comparison window, in years
RECENT_YEARS = 2                       # "recent" = the last 2 years of data


def load_clean():
    """Load the cleaned data made by clean_data.py."""
    return pd.read_csv(CLEAN_PATH)


def trend_rows(df):
    """Rows used for trends: no suspect rows and no rabies-free countries."""
    return df[~df["suspect"] & ~df["country"].isin(RABIES_FREE)]


def load_population():
    """Return (population DataFrame with code/year/population, file name),
    or (None, None) if there is no population CSV in data/raw/."""
    files = sorted(RAW_DIR.glob("*population*.csv"))
    if not files:
        return None, None
    pop = pd.read_csv(files[0])
    # OWID files have the layout: Entity, Code, Year, <value column>.
    # The value column name varies, so we take the last column whatever its name.
    pop = pop.rename(columns={"Code": "code", "Year": "year", pop.columns[-1]: "population"})
    return pop[["code", "year", "population"]], files[0].name


def add_population(df, pop):
    """Left-join population on code + year and add deaths per 1,000,000 people.
    A left join keeps every rabies row, even ones with no population match.
    Rabies deaths are small numbers, so per million reads better than per 100,000."""
    out = df.merge(pop, on=["code", "year"], how="left")
    out["deaths_per_million"] = out["deaths"] / out["population"] * 1_000_000
    return out


def ph_summary(trend):
    """Philippines trend numbers: first vs latest year, early vs recent average."""
    ph = trend[trend["country"] == "Philippines"].set_index("year")["deaths"]
    first, last = int(ph.index.min()), int(ph.index.max())
    recent_start = last - RECENT_YEARS + 1     # e.g. 2023 when the data ends in 2024
    return {
        "series": ph,
        "first_year": first,
        "last_year": last,
        "pct_change": (ph[last] - ph[first]) / ph[first] * 100,
        "early_years": (first, recent_start - 1),   # e.g. 2010-2022
        "recent_years": (recent_start, last),       # e.g. 2023-2024
        "avg_early": ph.loc[first:recent_start - 1].mean(),
        "avg_recent": ph.loc[recent_start:last].mean(),
        "peak_year": int(ph.idxmax()),
    }


def comparison_window(trend):
    """Pick the most recent WINDOW-year span in which the most non-rabies-free
    countries have a complete, non-suspect value for every year. Comparing totals
    only makes sense if every country is summed over the same years.
    Returns (list of years, countries complete in it, all endemic countries)."""
    best = None
    for end in range(trend["year"].max(), trend["year"].min() + WINDOW - 2, -1):
        years = range(end - WINDOW + 1, end + 1)
        in_window = trend[trend["year"].isin(years)]
        complete = (in_window.groupby("country")["year"].nunique() == WINDOW).sum()
        if best is None or complete > best[1]:   # strict ">" keeps the most recent on ties
            best = (end, complete)
    years = list(range(best[0] - WINDOW + 1, best[0] + 1))

    counts = trend[trend["year"].isin(years)].groupby("country")["year"].nunique()
    complete_countries = counts[counts == WINDOW].index.tolist()
    endemic = sorted(trend["country"].unique())
    return years, complete_countries, endemic


def window_rows(df, years):
    """Non-suspect rows inside the comparison window (all countries)."""
    return df[df["year"].isin(years) & ~df["suspect"]]


def rank_totals(df, years):
    """Total deaths per country in the window, largest first.
    Rabies-free countries are included (0) so the comparison shows all of ASEAN."""
    ranking = window_rows(df, years).groupby("country")["deaths"].sum()
    for c in RABIES_FREE:          # make sure they appear even if they have no rows
        ranking.loc[c] = ranking.get(c, 0)
    return ranking.sort_values(ascending=False)


def rank_per_million(df, years):
    """Deaths per million people per year in the window (needs population).
    = total deaths / total person-years * 1,000,000
    Rabies-free countries are included (0) so the comparison shows all of ASEAN,
    as in rank_totals. A rabies-free country with no rows in the window (Brunei)
    gets 0 only as a placeholder, not as a real rate: the charts and the app show
    it as "no reports" (they check whether the country has rows in the window)."""
    pm = window_rows(df, years).groupby("country")[["deaths", "population"]].sum()
    rate = pm["deaths"] / pm["population"] * 1_000_000
    for c in RABIES_FREE:          # make sure they appear even if they have no rows
        rate.loc[c] = rate.get(c, 0)
    # "stable" keeps a country with rows (Singapore) above one without (Brunei) on a tie.
    return rate.sort_values(ascending=False, kind="stable")


def trend_countries(trend):
    """Countries with at least MIN_YEARS_FOR_TREND usable years."""
    n = trend.groupby("country")["year"].nunique()
    return n[n >= MIN_YEARS_FOR_TREND].index.tolist()


def population_correlation(trend):
    """Pearson r between population and deaths across country-years.
    Returns (r, number of country-years used)."""
    pairs = trend[["population", "deaths"]].dropna()
    return np.corrcoef(pairs["population"], pairs["deaths"])[0, 1], len(pairs)
