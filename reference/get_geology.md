# Download USGS State Geologic Map Compilation units for a watershed

Downloads the geologic map units of the USGS State Geologic Map
Compilation (SGMC; Horton and others, 2017) that touch a watershed and
saves them unchanged. SGMC joins the 48 conterminous state geologic maps
(1:50,000 to 1:1,000,000 scale) with standardized lithology and age;
units are not reconciled across state lines.

## Usage

``` r
get_geology(
  watershed_file,
  attempts = 3,
  out_dir = "1_input/geology",
  meta_dir = "1_input/source_metadata/geology",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- attempts:

  Tries per page before giving up.

- out_dir:

  Folder for the download.

- meta_dir:

  Folder for the layer description.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved units, `sgmc_geology_huc12_<HUC12>.gpkg`.

## Details

The units come from the ScienceBase copy of the SGMC feature service,
with its field names changed to lower case. If it fails, the USGS energy
program's copy is tried (in December 2026 that copy began refusing
public requests); the log records which was used.

## References

Horton, J.D., San Juan, C.A., and Stoeser, D.B. (2017). The State
Geologic Map Compilation (SGMC) geodatabase of the conterminous United
States (ver. 1.1, August 2017). U.S. Geological Survey Data Series 1052.
doi:10.3133/ds1052

## See also

[`harmonize_geology()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_geology.md).

## Examples

``` r
if (FALSE) { # \dontrun{
geo_file <- get_geology(ws_file)
} # }
```
