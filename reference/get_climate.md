# Download gridMET or TerraClimate climate for a watershed

Downloads daily gridMET or monthly TerraClimate climate for a box around
a watershed, one NetCDF file per variable, from the Northwest Knowledge
Network THREDDS server (University of Idaho). The server cuts out the
box and dates, so only the watershed's cells are transferred. Files are
saved unchanged, in the source's grid (about 4 km, longitude/latitude).

## Usage

``` r
get_climate(
  watershed_file,
  source = c("gridmet", "terraclimate"),
  variables = NULL,
  start = NULL,
  end = NULL,
  buffer_m = 5000,
  attempts = 3,
  out_dir = "1_input/climate",
  meta_dir = "1_input/source_metadata/climate",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- source:

  `"gridmet"` or `"terraclimate"`.

- variables:

  Variable codes; see
  [`climate_variables_path()`](https://joelwise92.github.io/watershedharmonize/reference/climate_variables_path.md).
  `NULL` (the default) gives the main hydrology variables for the source
  (the table's `default` column).

- start, end:

  First and last date, as dates (`"2000-10-01"`) or years (`2000` means
  January 1 for `start` and December 31 for `end`). `NULL` means the
  first or last date the server holds for every variable asked for.
  TerraClimate uses whole months.

- buffer_m:

  Meters added around the watershed before the box is cut, so every cell
  touching the watershed is included (cells are about 4 km).

- attempts:

  Tries per request before giving up.

- out_dir:

  Folder for the NetCDF files.

- meta_dir:

  Folder for the server's dataset descriptions.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A named vector of paths, one per variable, with attributes `source`,
`start`, and `end`.

## Details

- **gridMET** (Abatzoglou 2013): daily, conterminous United States, 1979
  to about two days ago. Variables include precipitation, minimum and
  maximum temperature, humidity, radiation, wind, reference
  evapotranspiration, vapor pressure deficit, and fire danger indices.

- **TerraClimate** (Abatzoglou et al. 2018): monthly, global, 1950 to
  the end of the last processed year. Adds water balance variables:
  actual evapotranspiration, climatic water deficit, runoff, soil
  moisture, and snow water equivalent.

Each variable's description is read from the server first, saved as
source metadata, and used to check the dates. Every file is checked to
hold the expected number of days or months.

## References

Abatzoglou, J. T. (2013). Development of gridded surface meteorological
data for ecological applications and modelling. International Journal of
Climatology, 33, 121-131. doi:10.1002/joc.3413

Abatzoglou, J. T., Dobrowski, S. Z., Parks, S. A., and Hegewisch, K. C.
(2018). TerraClimate, a high-resolution global dataset of monthly
climate and climatic water balance from 1958-2015. Scientific Data, 5,
170191. doi:10.1038/sdata.2017.191

## See also

[`harmonize_climate()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_climate.md).

## Examples

``` r
if (FALSE) { # \dontrun{
gm <- get_climate(ws_file, "gridmet", start = 1991, end = 2020)
tc <- get_climate(ws_file, "terraclimate", variables = c("ppt", "swe", "def"))
} # }
```
