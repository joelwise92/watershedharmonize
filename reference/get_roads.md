# Download USFS National Forest System roads for a watershed

Queries the USDA Forest Service Enterprise Data Warehouse (EDW) map
service `EDW_RoadBasic_01`, layer 0 ("National Forest System Roads"),
for road segments touching a watershed, and saves them unchanged as a
GeoPackage in the service's coordinate system (NAD83 geographic,
EPSG:4269). Segments that cross the boundary are kept whole;
[`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md)
clips them.

## Usage

``` r
get_roads(
  watershed_file,
  attempts = 3,
  wait_s = 15,
  page_size = 2000,
  out_dir = "1_input/roads",
  meta_dir = "1_input/source_metadata/roads",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- attempts:

  Tries per page before giving up.

- wait_s:

  Seconds to wait after the first failed try; the wait grows with each
  try.

- page_size:

  Segments per request (the service's maximum is 2,000).

- out_dir:

  Folder for the downloaded roads.

- meta_dir:

  Folder for the provider's metadata.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved roads, `usfs_nfs_roads_huc12_<HUC12>.gpkg`.

## Details

Only National Forest System roads are included. County, state, and
private roads are not, so a watershed outside national forest land gets
an empty (but valid) roads layer with the same columns.

The service returns at most 2,000 segments per request, so results are
requested in pages. A failed request is retried after a growing pause.
EDW road data are updated daily from the national forests' databases, so
the retrieval date is the effective version. The layer description, its
metadata record, and the national FGDC metadata record are saved as
source metadata.

## See also

[`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md),
then
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
with `layer = "roads"`.

## Examples

``` r
if (FALSE) { # \dontrun{
roads_file <- get_roads(ws_file)
} # }
```
