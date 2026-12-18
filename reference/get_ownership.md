# Download land ownership and management for a watershed

Queries the USGS Protected Areas Database of the United States (PAD-US)
fee-manager web service for the areas that touch the watershed, and
saves them unchanged (NAD83, EPSG:4269). PAD-US maps public land and
voluntarily provided conservation land: who owns it, who manages it, its
designation, public access, and GAP protection status. It does not map
private parcels, so land it does not cover is treated as private or
unknown by
[`harmonize_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_ownership.md).

## Usage

``` r
get_ownership(
  watershed_file,
  layer_url = paste0("https://services.arcgis.com/v01gqwM5QqNysAAi/",
    "ArcGIS/rest/services/Fee_Managers_PADUS/FeatureServer/0"),
  attempts = 3,
  wait_s = 15,
  page_size = 2000,
  out_dir = "1_input/ownership",
  meta_dir = "1_input/source_metadata/ownership",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- layer_url:

  Address of the PAD-US fee-manager feature layer.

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

The path of the saved areas, `padus_fee_huc12_<HUC12>.gpkg`.

## Details

The layer used holds fee (owned) lands plus Department of Defense and
tribal areas, so management designations that overlap fee land are not
repeated. USGS recommends manager type rather than owner type for the
most complete picture of federal land.

## See also

[`harmonize_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_ownership.md).

## Examples

``` r
if (FALSE) { # \dontrun{
own <- harmonize_ownership(get_ownership(ws_file), ws_file)
} # }
```
