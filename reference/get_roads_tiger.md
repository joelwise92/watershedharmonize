# Download Census TIGER/Line roads for a watershed

Downloads the Census Bureau's TIGER/Line "All Roads" files for every
county the watershed touches, keeps the road segments that touch the
watershed, and saves them unchanged (in NAD83, EPSG:4269, as published).
TIGER/Line covers public roads of every jurisdiction (interstates to
county and local roads) and many private roads and four-wheel-drive
trails, so it fills in what
[`get_roads()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads.md)
(National Forest System roads only) leaves out. It is weaker on unpaved
backcountry roads, and many forest roads appear in both sources, so the
two are kept as separate layers rather than merged.

## Usage

``` r
get_roads_tiger(
  watershed_file,
  year = 2024,
  mtfcc = c("S1100", "S1200", "S1400", "S1500", "S1630", "S1640", "S1730", "S1740",
    "S1780"),
  attempts = 3,
  out_dir = "1_input/roads_tiger",
  meta_dir = "1_input/source_metadata/roads_tiger",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- year:

  TIGER/Line release year.

- mtfcc:

  Census feature class codes to keep; `NULL` keeps all.

- attempts:

  Tries per file before giving up.

- out_dir:

  Folder for the roads and the cached county files.

- meta_dir:

  Folder for source metadata.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved roads, `tiger_roads_<year>_huc12_<HUC12>.gpkg`.

## Details

Counties are found with the Census cartographic boundary file for the
same year (or the closest earlier year available), which is saved once
in `out_dir` and reused.

**Road classes.** `MTFCC` is the Census feature class code. By default
only vehicle roads are kept: S1100 primary road, S1200 secondary road,
S1400 local road, S1500 vehicular trail (4WD), S1630 ramp, S1640 service
drive, S1730 alley, S1740 private road for service vehicles, and S1780
parking lot road. Walkways (S1710), stairways (S1720), winter trails
(S1810), bike paths (S1820), bridle paths (S1830), and Census
internal-use lines (S1750) are left out unless listed in `mtfcc`.

## See also

[`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md)
with `prefix = "roads_tiger"`, then
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
with `layer = "roads_tiger"`.

## Examples

``` r
if (FALSE) { # \dontrun{
tiger <- get_roads_tiger(ws_file)
tiger_final <- harmonize_attributes(harmonize_roads(tiger, ws_file, prefix = "roads_tiger"),
                                    "roads_tiger")
} # }
```
