# Download Annual NLCD land cover for a watershed

Downloads Annual National Land Cover Database (NLCD) rasters for a
watershed, one GeoTIFF per year, and saves them unchanged (30 m, in the
source's own coordinate system). Annual NLCD covers the conterminous
United States for every year from 1985 on.

## Usage

``` r
get_landcover(
  watershed_file,
  years = NULL,
  product = c("land_cover", "impervious"),
  source = c("auto", "mrlc", "mirror"),
  buffer_m = 300,
  attempts = 3,
  out_dir = "1_input/landcover",
  meta_dir = "1_input/source_metadata/landcover",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- years:

  Years to download. `NULL` (the default) means the latest year the
  source used holds.

- product:

  `"land_cover"` (16 classes; see
  [`nlcd_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/nlcd_classes_path.md))
  or `"impervious"` (fractional impervious surface, percent).

- source:

  `"auto"`, `"mrlc"`, or `"mirror"`; see Details.

- buffer_m:

  Meters added around the watershed so its edge is covered after
  resampling.

- attempts:

  Tries per request before giving up.

- out_dir:

  Folder for the rasters.

- meta_dir:

  Folder for the source description.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A named vector of paths, one per year, named like `land_cover_2024`,
with the source used as attribute `"source"`.

## Details

There are two sources:

- `"mrlc"`: the USGS/MRLC Web Coverage Service. It holds the newest
  release (Collection 1.2, 1985-2025). The service is asked to describe
  itself first; its coverage name, coordinate system, and years are read
  from that description, which is saved as source metadata. In December
  2026 the service rejected every request for a single year (a server
  error about a missing start time).

- `"mirror"`: a window read directly from the Cloud-Optimized GeoTIFF
  mosaics in the Source Cooperative public copy of USGS's Annual NLCD
  bucket (USGS's own bucket, `s3://usgs-landcover`, charges the person
  downloading). The copy is of Collection 1.1 (1985-2024) and is kept by
  an individual (Kyle Barron), not USGS; the files are USGS's,
  unchanged. Only the watershed's window is transferred, not the
  national file.

`"auto"` (the default) tries MRLC for the first year and, if that fails,
uses the mirror for every year, so all years come from the same release.
The retrieval log records the source and collection used.

## See also

[`harmonize_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_landcover.md).

## Examples

``` r
if (FALSE) { # \dontrun{
lc <- get_landcover(ws_file, years = c(1985, 2005, 2024))
} # }
```
