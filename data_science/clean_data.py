"""
clean_data.py - Clean the WHO rabies deaths dataset for the 10 ASEAN countries.

Source: WHO Global Health Observatory, "Reported number of human rabies deaths",
        fetched through the Our World in Data Chart API each time the script runs:
        https://ourworldindata.org/grapher/reported-rabies-deaths.csv
        A successful download replaces data/raw/reported-rabies-deaths.csv, so the
        saved copy is always the latest version. If the request fails (no internet,
        timeout, HTTP error, bad response), the script falls back to that saved
        file. See data/raw/readme.md.
        Population (OWID, same API) is downloaded the same way, trimmed to the
        ASEAN countries from 2010, and saved to data/raw/population.csv.
        It is not used here: explore.py and
        export_insights.py use it for per-million rates and the correlation.
Supports: SDG 3 (Good Health and Well-being), target 3.3 - neglected tropical diseases.

Run from anywhere:  python data_science/clean_data.py
Skip the download:  python data_science/clean_data.py --offline
Uses only pandas, numpy and the Python standard library.
"""

import argparse
import io
import urllib.request
from pathlib import Path

import numpy as np
import pandas as pd

# Paths are built from this file's location, so the script works from any folder.
REPO_ROOT = Path(__file__).resolve().parent.parent
RAW_PATH = REPO_ROOT / "data_science" / "data" / "raw" / "reported-rabies-deaths.csv"
META_PATH = RAW_PATH.with_name("reported-rabies-deaths.metadata.json")
POP_PATH = RAW_PATH.with_name("population.csv")
POP_META_PATH = RAW_PATH.with_name("population.metadata.json")
CLEAN_DIR = REPO_ROOT / "data_science" / "data" / "clean"
CLEAN_PATH = CLEAN_DIR / "rabies_deaths_clean.csv"

# The 10 ASEAN member states, spelled exactly as they appear in the raw file.
# (East Timor is also in the file but is not an ASEAN member, so it is excluded.)
ASEAN = [
    "Brunei", "Cambodia", "Indonesia", "Laos", "Malaysia",
    "Myanmar", "Philippines", "Singapore", "Thailand", "Vietnam",
]


# OWID Chart API: add .csv to the chart URL for the data, .metadata.json for the metadata.
API_QUERY = "?v=1&csvType=full&useColumnShortNames=false"
API_BASE = "https://ourworldindata.org/grapher/reported-rabies-deaths"
CSV_URL = API_BASE + ".csv" + API_QUERY
META_URL = API_BASE + ".metadata.json" + API_QUERY
POP_BASE = "https://ourworldindata.org/grapher/population"
POP_URL = POP_BASE + ".csv" + API_QUERY
POP_META_URL = POP_BASE + ".metadata.json" + API_QUERY
HEADERS = {"User-Agent": "Pawnder data fetch/1.0"}
TIMEOUT = 15  # seconds
EXPECTED_COLUMNS = ["Entity", "Code", "Year", "Reported number of human rabies deaths"]
POP_COLUMNS = ["Entity", "Code", "Year", "Population"]


def fetch(url):
    """Download a URL and return the response body as bytes."""
    request = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
        return response.read()


def load_csv(url, path, expected_columns, meta_url, meta_path, offline=False, label="",
             trim=None):
    """Return a CSV from the OWID Chart API as a DataFrame, or None if there is
    neither a download nor a saved copy.

    Online (default): download the CSV, check it, and save it over the local copy.
    Any failure falls back to the local copy.
    Offline: read the local copy directly.
    label is put in front of the messages (e.g. "Population: ").
    trim, if given, is a function that filters the downloaded table before it
    is saved; without it the response is saved exactly as received."""
    if not offline:
        try:
            body = fetch(url)
            if not body.strip():
                raise ValueError("empty response")
            data = pd.read_csv(io.BytesIO(body))
            if list(data.columns) != expected_columns:
                raise ValueError(f"unexpected columns {list(data.columns)}, "
                                 f"expected {expected_columns}")
            if data.empty:
                raise ValueError("no data rows")
        except Exception as e:  # network error, timeout, HTTP error, bad CSV, ...
            print(f"{label}WARNING: could not load data from the OWID Chart API ({e}).")
            print(f"         Falling back to the saved file {path.name}.")
        else:
            # Only overwrite the saved copy once the download has passed the checks.
            if trim is None:
                path.write_bytes(body)
                print(f"{label}Loaded from OWID Chart API ({len(data)} rows)")
            else:
                n_full = len(data)
                data = trim(data)
                data.to_csv(path, index=False, lineterminator="\n")
                print(f"{label}Loaded from OWID Chart API ({n_full} rows, "
                      f"trimmed to {len(data)})")

            # The metadata is optional: if it fails, keep going without it.
            try:
                meta_path.write_bytes(fetch(meta_url))
                print(f"{label}Saved metadata to {meta_path.name}")
            except Exception as e:
                print(f"{label}WARNING: could not download the metadata ({e}). Continuing.")
            return data

    if not path.exists():
        return None
    data = pd.read_csv(path)
    print(f"{label}Loaded from local cache")
    return data


def load_raw(offline=False):
    """Return the rabies deaths data (required: stops if there is none at all)."""
    data = load_csv(CSV_URL, RAW_PATH, EXPECTED_COLUMNS, META_URL, META_PATH, offline)
    if data is None:
        raise SystemExit(f"No saved data at {RAW_PATH}. Run once with internet access.")
    return data


# The population API only returns the full series (every country and region,
# 10,000 BCE onward, about 1.6 MB), but the analysis only needs the ASEAN
# countries from 2010, the first year of the rabies data. Keeping just those rows
# makes the saved copy small enough to commit.
POP_FIRST_YEAR = 2010


def trim_population(pop):
    """Keep only the 10 ASEAN countries from POP_FIRST_YEAR onward."""
    keep = pop["Entity"].isin(ASEAN) & (pop["Year"] >= POP_FIRST_YEAR)
    return pop[keep].reset_index(drop=True)


def update_population(offline=False):
    """Download population.csv for explore.py (optional: the script keeps going
    without it, and explore.py then skips the per-million parts)."""
    pop = load_csv(POP_URL, POP_PATH, POP_COLUMNS, POP_META_URL, POP_META_PATH,
                   offline, label="Population: ", trim=trim_population)
    if pop is None:
        print(f"Population: WARNING: no saved {POP_PATH.name} either. "
              f"Per-million figures will be skipped.")


parser = argparse.ArgumentParser(description="Clean the WHO rabies deaths data for ASEAN.")
parser.add_argument("--offline", action="store_true",
                    help="skip the API request and read the saved CSV in data/raw/")
args = parser.parse_args()


# =============================================================================
# 1. LOAD
# =============================================================================
raw = load_raw(offline=args.offline)
update_population(offline=args.offline)
rows_before = len(raw)

# Rename the long original column names to short, consistent ones.
df = raw.rename(columns={
    "Entity": "country",
    "Code": "code",
    "Year": "year",
    "Reported number of human rabies deaths": "deaths",
})


# =============================================================================
# 2. INSPECT
# =============================================================================
print("=" * 60)
print("INSPECT RAW DATA")
print("=" * 60)
print(f"Rows: {rows_before}   Columns: {list(raw.columns)}")
print(f"Years: {df['year'].min()} - {df['year'].max()}")
print(f"Countries/entities: {df['country'].nunique()}")
print("Missing values per column:")
print(df.isna().sum().to_string())


# =============================================================================
# 3. CLEAN
# =============================================================================
removed = {}  # keeps track of how many rows each step removed, for the report

# 3a. Remove aggregate rows (World, continents, income groups).
#     Real countries have a 3-letter ISO code (e.g. "PHL"). Aggregates have no
#     code or a custom one like "OWID_WRL". This file currently has none, but
#     we keep the step as a safeguard in case a future download includes them.
is_country = df["code"].notna() & df["code"].str.fullmatch(r"[A-Z]{3}")
removed["aggregate rows (no 3-letter ISO code)"] = int((~is_country).sum())
df = df[is_country]

# 3b. Keep only the 10 ASEAN countries.
in_asean = df["country"].isin(ASEAN)
removed["non-ASEAN countries"] = int((~in_asean).sum())
df = df[in_asean].copy()

# 3c. Fix data types. errors="coerce" turns anything non-numeric into NaN
#     instead of crashing, so bad values are caught in the next step.
df["year"] = pd.to_numeric(df["year"], errors="coerce")
df["deaths"] = pd.to_numeric(df["deaths"], errors="coerce")

# 3d. Missing values.
#     We DROP rows with a missing year or missing deaths count. We do NOT fill
#     missing deaths with 0: in this dataset 0 is a real reported value
#     (e.g. Brunei and Singapore are rabies-free and report 0), so a blank means
#     "not reported", which is different from "no deaths".
#     Note: in this file, years a country did not report are simply absent
#     (no row at all), so this step normally removes nothing. Those gaps are
#     listed in the report below and left as gaps, not invented.
has_values = df["year"].notna() & df["deaths"].notna()
removed["missing year or deaths"] = int((~has_values).sum())
df = df[has_values]
df["year"] = df["year"].astype(int)
df["deaths"] = df["deaths"].astype(int)  # death counts are whole numbers

# 3e. Remove impossible values (negative death counts).
valid = df["deaths"] >= 0
removed["negative deaths"] = int((~valid).sum())
df = df[valid]

# 3f. Drop duplicate country-year rows (keep the first one).
dupes = df.duplicated(subset=["country", "year"], keep="first")
removed["duplicate country-year rows"] = int(dupes.sum())
df = df[~dupes]

# 3g. Flag suspicious values (but do NOT change or delete them).
#     A value is flagged when it is less than 20% of that country's typical
#     (median) yearly deaths, for countries that usually report 20+ deaths.
#     Example: Vietnam reports 66-110 deaths every year but 0 in 2024, which is
#     more likely a reporting gap than a real drop. The analysis step can
#     decide whether to exclude flagged rows.
median = df.groupby("country")["deaths"].transform("median")
df["suspect"] = (median >= 20) & (df["deaths"] < 0.2 * median)

# 3h. Sort by country, then year.
df = df.sort_values(["country", "year"]).reset_index(drop=True)


# =============================================================================
# 4. VALIDATE
# =============================================================================
# These checks stop the script if something went wrong in the cleaning.
assert set(df["country"]).issubset(ASEAN), "Non-ASEAN country found"
assert not df.duplicated(["country", "year"]).any(), "Duplicate country-years"
assert df["deaths"].ge(0).all(), "Negative deaths found"
assert df.isna().sum().sum() == 0, "Missing values remain"


# =============================================================================
# 5. SAVE
# =============================================================================
CLEAN_DIR.mkdir(parents=True, exist_ok=True)
df.to_csv(CLEAN_PATH, index=False)


# =============================================================================
# CLEANING REPORT
# =============================================================================
print()
print("=" * 60)
print("CLEANING REPORT")
print("=" * 60)
print(f"Rows before: {rows_before}")
print(f"Rows after:  {len(df)}")
print(f"Rows removed: {rows_before - len(df)}")
for reason, n in removed.items():
    print(f"  - {reason}: {n}")

missing_countries = sorted(set(ASEAN) - set(df["country"]))
print(f"\nASEAN countries with no data: {missing_countries or 'none'}")

print("\nYears covered per ASEAN country:")
all_years = np.arange(df["year"].min(), df["year"].max() + 1)
for country, g in df.groupby("country"):
    gaps = sorted(set(all_years) - set(g["year"]))
    gap_text = ", ".join(map(str, gaps)) if gaps else "none"
    print(f"  {country:<12} {g['year'].min()}-{g['year'].max()}  "
          f"({len(g):>2} years)  missing years: {gap_text}")

print(f"\nMissing values remaining: {int(df.isna().sum().sum())}")

print("\nSuspicious values flagged (kept, marked suspect=True):")
flagged = df[df["suspect"]]
print(flagged.to_string(index=False) if len(flagged) else "  none")

print("\nPhilippines rows:")
print(df[df["country"] == "Philippines"].to_string(index=False))

print(f"\nSaved clean data to: {CLEAN_PATH.relative_to(REPO_ROOT)}")
