"""
explore.py - Exploratory analysis and charts for ASEAN rabies deaths.

Input:  data_science/data/clean/rabies_deaths_clean.csv  (made by clean_data.py)
        Optional: an Our World in Data population CSV in data_science/data/raw/
Output: PNG charts in data_science/figures/ and a printed findings summary.

Run from anywhere:  python data_science/explore.py
Uses only pandas, numpy and matplotlib.
"""

import matplotlib
matplotlib.use("Agg")  # draw charts to files only, no pop-up windows
import matplotlib.pyplot as plt
import numpy as np

# Shared calculations live in rabies_analysis.py, so this script and
# export_insights.py always produce the same numbers.
import rabies_analysis as ra
from rabies_analysis import RABIES_FREE, MIN_YEARS_FOR_TREND

FIG_DIR = ra.REPO_ROOT / "data_science" / "figures"
FIG_DIR.mkdir(parents=True, exist_ok=True)

# --- Chart style: one highlight colour for the Philippines, grey for the rest ---
PH_COLOR = "#257de0"     # blue = Philippines (the focus of the story)
MUTED = "#b5b5b5"        # grey = other countries (context only)
TEXT = "#191919"
TEXT_2 = "#666666"
SOURCE = "Source: WHO GHO via Our World in Data"
# For charts that also use population data.
SOURCE_WITH_POP = ("Sources: rabies deaths, WHO GHO via Our World in Data; "
                   "population, UN WPP 2024 via Our World in Data")

plt.rcParams.update({
    "font.size": 10,
    "axes.edgecolor": TEXT_2,
    "axes.labelcolor": TEXT,
    "axes.titleweight": "bold",
    "axes.spines.top": False,     # remove chart clutter
    "axes.spines.right": False,
    "axes.grid": True,
    "axes.axisbelow": True,       # grid lines go behind bars and lines
    "grid.color": "#e6e6e6",      # light grid so it stays in the background
    "grid.linewidth": 0.8,
    "xtick.color": TEXT_2,
    "ytick.color": TEXT_2,
})


def add_source(fig, text=SOURCE):
    """Write the data source in the bottom-left corner of a figure."""
    fig.text(0.01, 0.01, text, fontsize=8, color=TEXT_2, ha="left", va="bottom")


def save(fig, name):
    """Save a figure as a 150 dpi PNG in the figures folder."""
    fig.tight_layout(rect=(0, 0.04, 1, 1))  # leave room at the bottom for the source note
    fig.savefig(FIG_DIR / name, dpi=150)
    plt.close(fig)
    charts.append(name)


charts = []  # names of the charts saved, printed at the end


# =============================================================================
# 1. LOAD
# =============================================================================
df = ra.load_clean()
print(f"Loaded {len(df)} rows, {df['country'].nunique()} countries, "
      f"{df['year'].min()}-{df['year'].max()}")

# Rows flagged as suspicious in clean_data.py are listed here and then left out
# of every trend calculation and trend chart. They stay in the file itself.
suspect_rows = df[df["suspect"]]
print("\nSuspect rows excluded from trends:")
print(suspect_rows[["country", "year", "deaths"]].to_string(index=False))

# Optional population file (any CSV in raw/ with "population" in its name).
pop, pop_file = ra.load_population()
HAS_POP = pop is not None


# =============================================================================
# 2. MERGE  (only runs if a population file exists)
# =============================================================================
if HAS_POP:
    print(f"\nPopulation file: {pop_file}")
    df = ra.add_population(df, pop)       # adds population + deaths_per_million
    print(f"Rows with no population match: {df['population'].isna().sum()}")
else:
    print("\nNo population CSV found in data/raw/: skipping per-million and correlation.")

# 'trend' = the data used for trends: no suspect rows, no rabies-free countries.
trend = ra.trend_rows(df)


# =============================================================================
# EDA 1. DATA OVERVIEW
# =============================================================================
year_min, year_max = int(df["year"].min()), int(df["year"].max())
full_years = set(range(year_min, year_max + 1))

print("\n" + "=" * 60)
print("DATA OVERVIEW")
print("=" * 60)
print(f"Shape: {df.shape[0]} rows x {df.shape[1]} columns")
print("Columns and dtypes:")
print(df.dtypes.to_string())
print(f"Years: {year_min}-{year_max}")
print(f"Countries: {df['country'].nunique()}")
print("Missing years per country (no row in the data):")
missing_years = {}
for country, g in df.groupby("country"):
    missing_years[country] = sorted(full_years - set(g["year"]))
    gaps = missing_years[country]
    print(f"  {country:<12} {len(gaps):>2}  {', '.join(map(str, gaps)) if gaps else '-'}")

complete = [c for c, gaps in missing_years.items() if not gaps]
print(f"\nWhat this shows: {len(complete)} of {len(missing_years)} countries "
      f"({', '.join(complete)}) have a value for every year {year_min}-{year_max}; "
      f"the others have gaps, which stay as gaps and are never filled with 0.")
print(f"{len(suspect_rows)} rows are flagged as suspect: they stay in the data but "
      f"are left out of every statistic and trend below."
      + (" The population and deaths_per_million columns come from the "
         "population merge." if HAS_POP else ""))


# =============================================================================
# EDA 2. DESCRIPTIVE STATISTICS
# =============================================================================
# Yearly deaths per country, using only non-suspect rows and leaving out the
# rabies-free countries (the same 'trend' rows the analysis below uses).
stats = (trend.groupby("country")["deaths"]
         .agg(["count", "mean", "median", "std", "min", "max"])
         .sort_values("median", ascending=False))

print("\n" + "=" * 60)
print("DESCRIPTIVE STATISTICS (yearly reported deaths, non-suspect rows)")
print("=" * 60)
print(stats.round(1).to_string())
stats.round(2).to_csv(FIG_DIR / "summary_stats.csv")
print("Saved to data_science/figures/summary_stats.csv")

top, runner_up = stats.index[0], stats.index[1]
cv = stats["std"] / stats["mean"]        # spread relative to the average
print(f"\nWhat this shows: {top} has the highest median, "
      f"{stats.at[top, 'median']:.0f} deaths a year, "
      f"{stats.at[top, 'median'] / stats.at[runner_up, 'median']:.1f} times the next "
      f"country, {runner_up} ({stats.at[runner_up, 'median']:.0f}).")
print(f"Relative to its own average, {cv.idxmin()} is the steadiest (standard "
      f"deviation = {cv.min():.0%} of the mean) and {cv.idxmax()} varies the most "
      f"({cv.max():.0%}). Countries have {int(stats['count'].min())}-"
      f"{int(stats['count'].max())} usable years, so the ones with fewer years are "
      f"less certain.")


# =============================================================================
# EDA 3. DISTRIBUTION
# =============================================================================
# Horizontal box plot of yearly deaths per country, highest median at the top.
order_box = stats.index[::-1]            # barh-style: drawn bottom-up
values_box = [trend.loc[trend["country"] == c, "deaths"].values for c in order_box]

fig, ax = plt.subplots(figsize=(8, 4.8))
bp = ax.boxplot(values_box, orientation="horizontal", patch_artist=True,
                widths=0.6, whis=1.5)
for country, box in zip(order_box, bp["boxes"]):
    color = PH_COLOR if country == "Philippines" else MUTED
    box.set(facecolor=color, edgecolor=color)
for country, flier in zip(order_box, bp["fliers"]):
    color = PH_COLOR if country == "Philippines" else TEXT_2
    flier.set(marker="o", markersize=5, markerfacecolor="white",
              markeredgecolor=color, markeredgewidth=1.5)
for line in bp["whiskers"] + bp["caps"]:
    line.set(color=TEXT_2, linewidth=1)
for line in bp["medians"]:
    line.set(color=TEXT, linewidth=1.5)

ax.set_yticks(range(1, len(order_box) + 1), labels=order_box)
for tick in ax.get_yticklabels():
    if tick.get_text() == "Philippines":
        tick.set_color(PH_COLOR)
        tick.set_fontweight("bold")
x_max = stats["max"].max()
for i, country in enumerate(order_box, start=1):
    ax.text(x_max * 1.03, i, f"{int(stats.at[country, 'count'])} yrs",
            va="center", fontsize=8, color=TEXT_2)
ax.set_xlim(0, x_max * 1.12)
ax.set_title(f"Yearly reported rabies deaths by ASEAN country, {year_min}-{year_max}",
             loc="left")
ax.set_xlabel("Reported deaths in a year")
ax.grid(axis="y", visible=False)              # only vertical grid lines
fig.text(0.99, 0.01, "Box = middle half of years, line = median. "
         "Rabies-free and suspect values not shown.",
         fontsize=8, color=TEXT_2, ha="right", va="bottom")
add_source(fig)
save(fig, "deaths_distribution.png")

print("\n" + "=" * 60)
print("DISTRIBUTION")
print("=" * 60)
q1 = trend.groupby("country")["deaths"].quantile(0.25)
q3 = trend.groupby("country")["deaths"].quantile(0.75)
iqr = q3 - q1
print("Middle half of years (25th-75th percentile) per country:")
for country in stats.index:
    print(f"  {country:<12} {q1[country]:6.1f} - {q3[country]:6.1f}  "
          f"(IQR {iqr[country]:.1f})")

# Same 1.5 x IQR rule the box plot uses to draw points beyond the whiskers.
t_q = trend.assign(q1=trend["country"].map(q1), q3=trend["country"].map(q3))
t_iqr = t_q["q3"] - t_q["q1"]
outliers = t_q[(t_q["deaths"] < t_q["q1"] - 1.5 * t_iqr)
               | (t_q["deaths"] > t_q["q3"] + 1.5 * t_iqr)]
print("Saved data_science/figures/deaths_distribution.png")

ph_low = stats.at["Philippines", "min"]
overlap = [c for c in stats.index if c != "Philippines" and stats.at[c, "max"] >= ph_low]
print(f"\nWhat this shows: the Philippines' lowest year ({ph_low:.0f} deaths) is "
      + (f"higher than every year of every other ASEAN country."
         if not overlap else
         f"higher than every other country's highest year except "
         f"{', '.join(overlap)}."))
if len(outliers):
    listed = ", ".join(f"{r.country} {r.year} ({r.deaths})"
                       for r in outliers.sort_values(["country", "year"]).itertuples())
    print(f"Years beyond the whiskers (more than 1.5 x IQR from the box): {listed}. "
          f"These are reported values and are kept.")
else:
    print("No year lies beyond the whiskers (more than 1.5 x IQR from the box).")


# =============================================================================
# 3. ANALYZE
# =============================================================================

# --- 3a. Philippines trend ---------------------------------------------------
s = ra.ph_summary(trend)
ph = s["series"]
first_year, last_year, peak_year = s["first_year"], s["last_year"], s["peak_year"]
pct_change, avg_early, avg_recent = s["pct_change"], s["avg_early"], s["avg_recent"]
early_label = "{}-{}".format(*s["early_years"])      # e.g. "2010-2022"
recent_label = "{}-{}".format(*s["recent_years"])    # e.g. "2023-2024"

print("\n--- Philippines trend ---")
print(ph.to_string())
print(f"Change {first_year} -> {last_year}: {ph[first_year]} -> {ph[last_year]} "
      f"({pct_change:+.1f}%)")
print(f"Average {early_label}: {avg_early:.1f} deaths/year")
print(f"Average {recent_label}: {avg_recent:.1f} deaths/year "
      f"({(avg_recent / avg_early - 1) * 100:+.1f}% vs {early_label})")

# --- 3b. Pick the comparison window -----------------------------------------
# The most recent 5-year window in which the most (non-rabies-free) countries
# have complete, non-suspect data. Totals only compare fairly over the same years.
win_years, complete_countries, endemic = ra.comparison_window(trend)
win_start, win_end = win_years[0], win_years[-1]
incomplete = sorted(set(endemic) - set(complete_countries))
print(f"\n--- Comparison window: {win_start}-{win_end} ---")
print(f"Chosen because it is the most recent 5-year window where "
      f"{len(complete_countries)} of {len(endemic)} rabies-endemic countries have "
      f"complete data.")
if incomplete:
    print(f"Incomplete in this window: {incomplete}")
# Show why later windows lost out: which countries lack a usable year after win_end.
for yr in range(win_end + 1, trend["year"].max() + 1):
    have = set(trend.loc[trend["year"] == yr, "country"])
    print(f"  {yr} not used: no usable data for {sorted(set(endemic) - have)}")

# --- 3c. Ranking by total deaths in the window ------------------------------
window = ra.window_rows(df, win_years)
ranking = ra.rank_totals(df, win_years)
asean_total = ranking.sum()
ph_share = ranking["Philippines"] / asean_total * 100

print("\nTotal deaths per country:")
for country, total in ranking.items():
    label = " (rabies-free)" if country in RABIES_FREE else ""
    print(f"  {country:<12} {total:>5}  ({total / asean_total * 100:4.1f}%){label}")
print(f"  {'ASEAN total':<12} {asean_total:>5}")

# --- 3d. Ranking per million (only with population) -------------------------
if HAS_POP:
    ranking_pm = ra.rank_per_million(df, win_years)
    print("\nDeaths per million people per year:")
    for country, rate in ranking_pm.items():
        if country in RABIES_FREE and country not in set(window["country"]):
            print(f"  {country:<12} no reports (rabies-free)")
        else:
            label = " (rabies-free)" if country in RABIES_FREE else ""
            print(f"  {country:<12} {rate:5.2f}{label}")

# --- 3e. Countries with enough years for a trend line -----------------------
trend_countries = ra.trend_countries(trend)
print(f"\nCountries with >= {MIN_YEARS_FOR_TREND} usable years: {trend_countries}")

# --- 3f. Correlation: population vs deaths (only with population) -----------
if HAS_POP:
    r, n_pairs = ra.population_correlation(trend)
    strength = ("very weak" if abs(r) < 0.2 else "weak" if abs(r) < 0.4
                else "moderate" if abs(r) < 0.6 else "strong")
    direction = "positive" if r > 0 else "negative"
    print(f"\n--- Correlation (n = {n_pairs} country-years) ---")
    print(f"Pearson r = {r:.2f}: a {strength} {direction} relationship.")
    print("Plain words: r runs from -1 to +1. Near +1 means bigger countries "
          "almost always report more deaths; near 0 means population size tells "
          "us little about the death count.")
    print("Correlation is not causation: other factors (dog vaccination, access "
          "to post-exposure shots, reporting quality) drive deaths too.")


# =============================================================================
# 4. CHARTS
# =============================================================================

def with_gaps(series):
    """Put the series on a full year range so missing years become NaN.
    Matplotlib breaks the line at NaN, so gaps show as gaps instead of zeros."""
    full = range(df["year"].min(), df["year"].max() + 1)
    return series.reindex(full)


# --- Chart 1: Philippines trend ---------------------------------------------
fig, ax = plt.subplots(figsize=(8, 4.5))
ph_full = with_gaps(ph)
ax.plot(ph_full.index, ph_full.values, color=PH_COLOR, linewidth=2,
        marker="o", markersize=5)
ax.axhline(avg_early, color=TEXT_2, linewidth=1, linestyle="--")
ax.text(first_year, avg_early + 6, f"{early_label} average: {avg_early:.0f}",
        color=TEXT_2, fontsize=9)
# Label only the start, the end and the peak, not every point.
for yr in sorted({first_year, last_year, peak_year}):
    ax.annotate(f"{ph[yr]}", (yr, ph[yr]), textcoords="offset points",
                xytext=(0, 8), ha="center", fontsize=9, color=TEXT)
ax.set_title("Reported human rabies deaths in the Philippines, 2010-2024", loc="left")
ax.set_xlabel("Year")
ax.set_ylabel("Reported deaths")
ax.set_ylim(0, ph.max() * 1.15)
ax.set_xticks(range(2010, 2025, 2))
add_source(fig)
save(fig, "ph_deaths_trend.png")


# --- Chart 2: ASEAN trends, Philippines highlighted --------------------------
# "Small multiples": one small panel per country instead of 8 lines on one chart.
# Why: on a single chart the lines overlap, and a gap could mean two different
# things. Here each panel shows its own gaps, and the two kinds look different:
#   - light grey shaded year = the country did not report that year (no data)
#   - hollow dot "excluded"  = a value WAS reported but we flagged it as suspect
# Layout: top row = the 4 countries with the most deaths (one shared y-scale);
# bottom row = the 4 with far fewer deaths (a smaller shared y-scale), otherwise
# their lines would be squashed flat against zero. The row labels say so.
from matplotlib.lines import Line2D
from matplotlib.patches import Patch

order = [c for c in ranking.index if c in trend_countries]   # biggest first
rows = [order[:4], order[4:8]]
all_years = range(df["year"].min(), df["year"].max() + 1)

fig, axes = plt.subplots(2, 4, figsize=(12, 6.4), sharex=True)
for row_i, countries in enumerate(rows):
    row_max = df[df["country"].isin(countries)]["deaths"].max()
    for i, country in enumerate(countries):
        ax = axes[row_i, i]
        is_ph = country == "Philippines"
        color = PH_COLOR if is_ph else TEXT_2
        rows_c = df[df["country"] == country].set_index("year")

        # Shade the years with no row at all (not reported).
        for yr in all_years:
            if yr not in rows_c.index:
                ax.axvspan(yr - 0.5, yr + 0.5, color="#ececec", linewidth=0, zorder=0)

        # The trend line, using only non-suspect values (gaps stay gaps).
        good = with_gaps(rows_c.loc[~rows_c["suspect"], "deaths"])
        ax.plot(good.index, good.values, color=color, linewidth=2,
                marker="o", markersize=3, zorder=3)

        # Suspect values: shown as hollow dots, not connected to the line.
        bad = rows_c.loc[rows_c["suspect"], "deaths"]
        ax.scatter(bad.index, bad.values, s=40, facecolor="white",
                   edgecolor=color, linewidth=1.5, zorder=4,
                   clip_on=False)   # values near 0 would otherwise be cut in half
        for yr, v in bad.items():
            ax.annotate("excluded", (yr, v), xytext=(0, 8), textcoords="offset points",
                        ha="right" if yr == max(all_years) else "center",
                        fontsize=8, color=TEXT_2)

        ax.set_title(country, loc="left", fontsize=10, fontweight="bold",
                     color=PH_COLOR if is_ph else TEXT)
        ax.set_ylim(0, row_max * 1.18)
        ax.set_xlim(min(all_years) - 0.5, max(all_years) + 0.5)
        ax.set_xticks([2010, 2017, 2024])
        ax.grid(axis="x", visible=False)
        if i > 0:                       # same scale across the row: label it once
            ax.tick_params(labelleft=False)

axes[0, 0].set_ylabel("Reported deaths")
axes[1, 0].set_ylabel("Reported deaths\n(smaller scale)")

fig.suptitle("Reported rabies deaths in ASEAN countries, 2010-2024",
             x=0.01, ha="left", fontweight="bold", fontsize=12)
legend_items = [
    Line2D([], [], color=TEXT_2, linewidth=2, marker="o", markersize=3,
           label="Reported deaths"),
    Patch(facecolor="#ececec", label="Not reported (no data)"),
    Line2D([], [], linestyle="none", marker="o", markersize=6, markerfacecolor="white",
           markeredgecolor=TEXT_2, label="Reported but excluded (suspect)"),
]
fig.legend(handles=legend_items, loc="upper right", ncol=3, frameon=False,
           fontsize=9, bbox_to_anchor=(0.995, 0.995))
fig.text(0.99, 0.01, "Brunei and Singapore (rabies-free) not shown.",
         fontsize=8, color=TEXT_2, ha="right", va="bottom")
add_source(fig)
save(fig, "asean_trends.png")


def ranking_chart(values, title, xlabel, filename, fmt, source=SOURCE):
    """Horizontal bar chart, largest at the top, Philippines highlighted."""
    values = values.sort_values()                     # barh draws bottom-up
    fig, ax = plt.subplots(figsize=(8, 4.8))
    colors = [PH_COLOR if c == "Philippines" else MUTED for c in values.index]
    ax.barh(values.index, values.values, color=colors, height=0.7)
    reported = set(window["country"])   # countries with at least one row in the window
    for i, (country, v) in enumerate(values.items()):
        if country in RABIES_FREE:
            # A country with no rows in the window (Brunei) gets "no reports", not "0".
            label = "0 (rabies-free)" if country in reported else "no reports (rabies-free)"
        else:
            label = fmt(v)
        ax.text(v + values.max() * 0.01, i, label, va="center", fontsize=9, color=TEXT)
    ax.set_title(title, loc="left")
    ax.set_xlabel(xlabel)
    ax.set_xlim(0, values.max() * 1.15)
    ax.grid(axis="y", visible=False)                  # only vertical grid lines
    add_source(fig, source)
    save(fig, filename)


# --- Chart 3: ranking by total deaths ---------------------------------------
ranking_chart(ranking,
              f"Total reported rabies deaths by ASEAN country, {win_start}-{win_end}",
              f"Reported deaths ({win_start}-{win_end} combined)",
              "asean_ranking.png", lambda v: f"{v:,.0f}")

# --- Chart 4 & 5: only with population data ---------------------------------
if HAS_POP:
    ranking_chart(ranking_pm,
                  f"Rabies deaths per million people per year, {win_start}-{win_end}",
                  "Deaths per 1,000,000 people per year",
                  "asean_per_million.png", lambda v: f"{v:.2f}",
                  source=SOURCE_WITH_POP)

    fig, ax = plt.subplots(figsize=(8, 5))
    pairs = trend[["country", "population", "deaths"]].dropna()
    is_ph = pairs["country"] == "Philippines"
    ax.scatter(pairs["population"] / 1e6, pairs["deaths"], s=40,
               c=np.where(is_ph, PH_COLOR, MUTED), edgecolor="white", linewidth=1)
    ax.set_title(f"Population vs reported rabies deaths (Pearson r = {r:.2f})", loc="left")
    ax.set_xlabel("Population (millions)")
    ax.set_ylabel("Reported deaths in that year")
    # The longer two-source line fills the bottom edge, so this note sits in the
    # empty top-right corner of the plot instead of the bottom-right corner.
    ax.text(0.99, 0.98, "Each dot = one country-year. Blue = Philippines.",
            transform=ax.transAxes, fontsize=8, color=TEXT_2, ha="right", va="top")
    add_source(fig, SOURCE_WITH_POP)
    save(fig, "population_vs_deaths.png")


# =============================================================================
# 5. FINDINGS
# =============================================================================
second = ranking.index[1]
ph_vs_second = ranking["Philippines"] / ranking[second]

findings = [
    f"The Philippines reported {ph[last_year]} rabies deaths in {last_year}, "
    f"the highest of any year from {first_year} to {last_year}.",

    f"Philippine rabies deaths rose {pct_change:.0f}% from {ph[first_year]} in "
    f"{first_year} to {ph[last_year]} in {last_year}.",

    f"The Philippines averaged {avg_recent:.1f} deaths a year in {recent_label}, "
    f"{(avg_recent / avg_early - 1) * 100:.0f}% more than its {early_label} average "
    f"of {avg_early:.0f}.",

    f"From {win_start} to {win_end}, the Philippines reported {ranking['Philippines']:,} "
    f"of ASEAN's {asean_total:,} rabies deaths ({ph_share:.0f}%), the most of any "
    f"member country.",

    f"Over the same period the Philippines reported {ph_vs_second:.1f} times as many "
    f"deaths as {second}, the country with the next-highest count "
    f"({ranking[second]:,}).",

    f"Brunei and Singapore reported zero rabies deaths in every year with data, "
    f"showing that rabies elimination is achievable in the region.",
]

print("\n" + "=" * 60)
print("FINDINGS")
print("=" * 60)
for i, f in enumerate(findings, 1):
    print(f"{i}. {f}")

print("\nCharts saved to data_science/figures/:")
for name in charts:
    print(f"  - {name}")
if not HAS_POP:
    print("  (asean_per_million.png and population_vs_deaths.png skipped: "
          "no population data)")
