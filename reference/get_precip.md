# Download NOAA Atlas 14 rainfall frequency grids for a watershed

Gets NOAA Atlas 14 precipitation frequency grids (partial duration
series) for the storms you choose, in three steps:

## Usage

``` r
get_precip(
  watershed_file,
  ari_years = 2,
  durations = c("30m", "60m", "06h"),
  volume = "auto",
  volumes_file = atlas14_volumes_path(),
  attempts = 3,
  wait_s = 20,
  out_dir = "1_input/precip",
  meta_dir = "1_input/source_metadata/precip",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- ari_years:

  Return period (average recurrence interval) in years, as used in
  NOAA's file names: 1, 2, 5, 10, 25, 50, 100, 200, 500, or 1000.

- durations:

  Storm durations as in NOAA's file names: a number and a unit letter
  (`m` minutes, `h` hours, `d` days), such as `"30m"`, `"60m"`, `"06h"`,
  or `"24h"`.

- volume:

  `"auto"` to look up the volume from the point table, or a NOAA
  download folder code such as `"inw"`.

- volumes_file:

  Table of Atlas 14 volumes and their download folders.

- attempts:

  Tries for the point table before giving up.

- wait_s:

  Seconds to wait after the first failed try; the wait grows with each
  try.

- out_dir:

  Folder for the grid zips.

- meta_dir:

  Folder for the point table.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A named vector of zip file paths, one per duration, named like
`precip_2yr_30m`.

## Details

1.  Downloads NOAA's point table of rainfall intensities at the
    watershed's center. It names the Atlas 14 volume and version that
    cover the watershed, and its values are a check on the gridded
    results. It is saved as `pfds_point_intensity_<HUC12>.txt` in
    `meta_dir`.

2.  Looks up that volume's download folder in the table at
    [`atlas14_volumes_path()`](https://joelwise92.github.io/watershedharmonize/reference/atlas14_volumes_path.md),
    unless `volume` names a folder.

3.  Downloads one grid per duration as NOAA's original zip file,
    unchanged.

Files that already exist are reused, so a watershed whose files are all
present needs no web access. NOAA's server is retried after pauses if it
does not respond. Atlas 14 does not cover every state (for example,
Oregon and Washington); those watersheds stop with a message saying so.

## See also

[`harmonize_precip()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_precip.md)
to turn the grids into intensity rasters.

## Examples

``` r
if (FALSE) { # \dontrun{
precip_files <- get_precip(ws_file)                              # 2-year, 30 min, 1 h, 6 h
storm_100yr  <- get_precip(ws_file, ari_years = 100, durations = "24h")
} # }
```
