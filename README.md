# letterboxd-scripts

This repository is for better documenting scripts for importing data into Letterboxd lists. I mostly just use lynx and sed, but not everyone knows how to do that offhand...

Documentation for the import format: https://letterboxd.com/about/importing-data/ 

## AMC FearFest 2026

Use `lynx` and Bash to generate a Letterboxd import CSV from AMC's [2026 FearFest schedule](https://www.amc.com/blogs/check-out-the-full-schedule-for-amc-s-fearfest-2026--1075776):

```sh
bash amc_fearfest_2026.sh
```

This writes `amc_fearfest_2026.csv` in the current directory. Pass a path to choose another output file:

```sh
bash amc_fearfest_2026.sh fearfest.csv
```

The script requires `lynx`. It extracts timed movie listings in schedule order, skips non-movie programming, and writes a `Title,Year` CSV. Repeated screenings with the same title and year are included once; years are included when AMC specifies them.

## MeTV Saturday Three Stooges

Use `lynx` and Bash to generate a Letterboxd import CSV from the Three Stooges shorts in MeTV's Saturday schedule:

```sh
bash metv_saturday_stooges.sh
```

By default, this uses the current Saturday or the next Saturday and writes `outputs/metv_saturday_stooges_YYYY-MM-DD.csv`. Pass a Saturday date to choose a schedule, and optionally pass an output path:

```sh
bash metv_saturday_stooges.sh 2026-10-10 stooges.csv
```

For schedules no longer available on MeTV's site, pass a Wayback Machine URL for an archived MeTV schedule page:

```sh
bash metv_saturday_stooges.sh --archive-url \
  'https://web.archive.org/web/20261101125525/https://www.metv.com/schedule/2026-11-14'
```

Alternatively, provide a 14-digit Wayback snapshot timestamp and the Saturday schedule date:

```sh
bash metv_saturday_stooges.sh --snapshot 20261101125525 2026-11-14
```

Both archive modes default to `outputs/metv_saturday_stooges_YYYY-MM-DD.csv`. Append an output path to either command to override it.

The script requires `lynx`. It writes each short's title and Three Stooges review URL in the `Title,Review` columns and does not include episode descriptions.

The downloaded Lynx text dump is removed after a successful run. If fetching or parsing fails, the script keeps the dump and prints its path; inspect it with `cat /path/from/the/error`. To keep the dump after a successful run for debugging, add `--keep-temp` before the date or archive option:

```sh
bash metv_saturday_stooges.sh --keep-temp --archive-url \
  'https://web.archive.org/web/20261101125525/https://www.metv.com/schedule/2026-11-14'
```

## MeTV Saturday Morning Cartoons

Use `lynx` and Bash to generate a Letterboxd import CSV from MeTV's Saturday morning cartoons schedule:

```sh
bash metv_saturday_cartoons.sh
```

By default, this uses the current Saturday or the next Saturday. Pass a Saturday date to choose a schedule:

```sh
bash metv_saturday_cartoons.sh 2026-11-07
```

The script requires `lynx`. It saves the downloaded schedule as `mschlyn` and writes the import CSV to `sedoutput.csv` in the current directory.
