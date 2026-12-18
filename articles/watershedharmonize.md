# Getting started: one watershed, start to finish

This article builds a complete harmonized dataset for one HUC12
watershed: Upper Tenderfoot Creek, Montana (HUC12 100301030801). Every
layer ends up in the same coordinate system (EPSG:5070, Conus Albers)
and, for rasters, on the same 10 m grid, with consistent attribute
names, units, and NoData values. Every download is recorded in a
retrieval log, and the dataset finishes with a layer catalog, a data
dictionary, and EML metadata.

The whole run takes roughly 10 to 30 minutes, almost all of it waiting
on the web services.

## Before you start

``` r

library(watershedharmonize)
```

**LANDFIRE email.** The forest and disturbance layers come from the
LANDFIRE Product Service, which asks for an email address with each
request (no account is needed). Save yours once per computer so it never
appears in your scripts: run `usethis::edit_r_environ()`, add a line
like

    LANDFIRE_EMAIL=you@example.edu

then save the file and restart R.

**Where files go.** Work in a project folder of its own (in RStudio,
File, New Project), not inside another package or project. Every
function has folder arguments whose defaults follow one layout, relative
to your working directory (an RStudio project folder works well):

| Folder | Holds |
|----|----|
| `1_input/` | Downloads exactly as the provider sent them, their source metadata, and `retrieval_log.csv` |
| `3_incremental/` | Intermediate files, such as clipped layers before their attributes are renamed |
| `4_product/data/` | Final layers |
| `4_product/` | Layer catalog, data dictionary, and `eml.xml` |

Each `get_*()` function reuses a file that is already there, so
rerunning a script after a service outage only downloads what is
missing. Use `refresh = TRUE` to download again.

## Find the watershed

If you know a point but not the HUC12 code, look it up (longitude
first):

``` r

find_huc12(lon = -110.93, lat = 46.93)
#>          huc12                   name states areasqkm
#> 1 100301030801 Upper Tenderfoot Creek     MT   105.73
```

Then download the boundary. Everything else is requested for this
boundary.

``` r

ws_raw <- get_watershed("100301030801")
```

## Vector layers

The boundary, streams, and roads stay as vectors. Each is reprojected
(and streams and roads are clipped to the watershed), then
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
keeps, renames, and converts their attributes according to the crosswalk
(see
[`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md)).

``` r

ws_final <- harmonize_attributes(harmonize_watershed(ws_raw), "watershed_boundary")

streams_raw   <- get_streams(ws_raw)
streams_final <- harmonize_attributes(harmonize_streams(streams_raw, ws_raw), "streams")

roads_raw   <- get_roads(ws_raw)
roads_final <- harmonize_attributes(harmonize_roads(roads_raw, ws_raw), "roads")
```

Roads come from three sources, each kept as its own layer because they
overlap: Forest Service roads (above), Census TIGER/Line roads (public
roads of every jurisdiction and many private roads), and BLM roads and
trails. A watershed with none from a source gets an empty layer with the
usual columns.

``` r

tiger_raw   <- get_roads_tiger(ws_raw)
tiger_final <- harmonize_attributes(harmonize_roads(tiger_raw, ws_raw, prefix = "roads_tiger"),
                                    "roads_tiger")
blm_raw     <- get_roads_blm(ws_raw)
blm_final   <- harmonize_attributes(harmonize_roads(blm_raw, ws_raw, prefix = "roads_blm"),
                                    "roads_blm")
```

Land ownership and management come from the USGS Protected Areas
Database (PAD-US). It maps public and conservation land, so ground it
does not cover is labeled “Private or unknown”. The result is a vector
layer covering the whole watershed, plus a raster of land manager on the
common grid with a legend of codes and areas:

``` r

own_raw   <- get_ownership(ws_raw)
own_final <- harmonize_ownership(own_raw, ws_raw)
read.csv(own_final[["legend"]])
```

Stream gauges and daily discharge come from the USGS Water Data APIs,
through the dataRetrieval package (`install.packages("dataRetrieval")`).
Many HUC12s have no gauge inside them, so search a little beyond the
boundary. USGS limits requests per hour; a free API key, saved as
`API_USGS_PAT` in your `.Renviron`, raises the limit.

``` r

gauges_raw <- get_gauges(ws_raw, buffer_m = 5000)
q_raw      <- get_streamflow(gauges_raw, start = "2000-10-01")
gauges_final <- harmonize_gauges(gauges_raw)
q_final      <- harmonize_streamflow(q_raw)
```

## Waterbodies, wetlands, and dams

``` r

wb_raw   <- get_waterbodies(ws_raw)
wb_final <- harmonize_waterbodies(wb_raw, ws_raw)

# National Wetlands Inventory, with Cowardin codes split into named parts
wet_raw   <- get_wetlands(ws_raw)
wet_final <- harmonize_wetlands(wet_raw, ws_raw)

# National Inventory of Dams (inside the watershed; buffer_m widens the search)
dam_raw   <- get_dams(ws_raw)
dam_final <- harmonize_dams(dam_raw)
```

## Snow

NRCS SNOTEL stations measure snow water equivalent, snow depth,
precipitation, and temperature at mountain sites.
[`get_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/get_snotel.md)
finds the stations within a distance of the watershed (30 km by default)
and downloads their daily records;
[`harmonize_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_snotel.md)
converts them to metric units in one table.

``` r

sn_raw   <- get_snotel(ws_raw, start = "1991-10-01")
sn_final <- harmonize_snotel(sn_raw)
head(read.csv(sn_final[["snotel"]]))
```

## Water quality

The Water Quality Portal combines samples from USGS, EPA, states,
tribes, and volunteer groups. The package uses its WQX 3.0 services,
which (unlike the legacy ones) include USGS samples after March 2024.

``` r

wq_raw   <- get_water_quality(ws_raw)        # or characteristics = "Total suspended solids"
wq_final <- harmonize_water_quality(wq_raw)
head(read.csv(wq_final[["water_quality_summary"]]))
```

## Geology

``` r

geo_raw   <- get_geology(ws_raw)
geo_final <- harmonize_geology(geo_raw, ws_raw)
g <- sf::st_read(geo_final, quiet = TRUE)
sf::st_drop_geometry(g)[, c("unit_name", "generalized_lithology", "percent_of_watershed")]
```

## Fire

MTBS maps large fires from 1984 on.
[`get_fires()`](https://joelwise92.github.io/watershedharmonize/reference/get_fires.md)
keeps every fire whose perimeter touches the watershed and requests each
fire year’s 30 m burn severity;
[`harmonize_fires()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_fires.md)
clips the perimeters (recording each fire’s area inside the watershed),
puts severity on the common grid with class names, and tabulates the
area of each class by year.

``` r

fire_raw   <- get_fires(ws_raw)                        # e.g. start_year = 2000
fire_final <- harmonize_fires(fire_raw, ws_raw)
read.csv(fire_final[["fire_severity_summary"]])
```

## Climate

Daily gridMET (1979 on, conterminous US) and monthly TerraClimate (1950
on, with water balance variables such as snow water equivalent and
climatic water deficit) come from the University of Idaho’s THREDDS
server, cut to a box around the watershed.
[`harmonize_climate()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_climate.md)
averages the about 4 km cells over the watershed, weighting each by its
area inside, and can map means for a period on the common grid.

``` r

gm_raw   <- get_climate(ws_raw, "gridmet", start = 1991, end = 2020)
gm_final <- harmonize_climate(gm_raw, ws_raw, period = c(1991, 2020))
head(read.csv(gm_final[["climate_gridmet"]]))

tc_raw   <- get_climate(ws_raw, "terraclimate", variables = c("ppt", "swe", "def", "q"))
tc_final <- harmonize_climate(tc_raw, ws_raw)
```

## Raster layers on the common grid

Each raster is reprojected onto the same grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
and masked to the watershed. Continuous values (elevation, rainfall) are
resampled with bilinear interpolation; classes, years, and counts with
nearest neighbor.

``` r

# Elevation: USGS 3DEP 1/3 arc-second (about 10 m)
dem_raw   <- get_dem(ws_raw)
dem_final <- harmonize_dem(dem_raw, ws_raw)

# Land cover from USGS Annual NLCD: the latest year, or any years since 1985
lc_raw   <- get_landcover(ws_raw)                     # e.g. years = c(1985, 2005, 2025)
lc_final <- harmonize_landcover(lc_raw, ws_raw)
read.csv(lc_final[["land_cover_summary"]])

# Soil erodibility (K-factor) from SSURGO: whole soil, fine earth, and
# percent of each map unit with no K
soils_raw   <- get_soils(ws_raw)
soils_final <- harmonize_soils(soils_raw, ws_raw)

# Rainfall intensity from NOAA Atlas 14: 2-year storms of 30 min, 1 h, 6 h
precip_raw   <- get_precip(ws_raw)
precip_final <- harmonize_precip(precip_raw, ws_raw)

# Forest canopy cover and height from LANDFIRE 2024
forest_raw   <- get_forest(ws_raw)
forest_final <- harmonize_forest(forest_raw, ws_raw)

# Disturbance history from LANDFIRE, 1999-2025: last harvest, fire, and
# insect year, number of disturbed years, and last severity
dist_raw   <- get_disturbance(ws_raw)
dist_final <- harmonize_disturbance(dist_raw, ws_raw)
```

Terrain and flow routing come from the DEM, with no download: a
depression-filled DEM, slope, D8 flow direction, and contributing area.

``` r

terrain_final <- terrain_layers(dem_final)
```

The index of sediment connectivity (Cavalli et al. 2013) describes how
well each hillslope cell is connected to the stream network for sediment
transfer:

``` r

ic_final <- connectivity_index(dem_final, streams_file = streams_final)
```

Most choices are arguments. For example, a 100-year, 24-hour storm, or
disturbance since 2015 only:

``` r

get_precip(ws_raw, ari_years = 100, durations = "24h")
get_disturbance(ws_raw, start_year = 2015)
```

The output grid is set the same way in every `harmonize_*()` function,
with `crs` and `resolution_m`. Use the same values for every layer.

## Look at it

A quick map shows whether everything lines up:

``` r

plot_watershed(ws_final, dem_file = dem_final, streams_file = streams_final,
               roads_file = c(roads_final, tiger_final, blm_final))
```

Add `out_file = "4_product/watershed_map.png"` to save it as an image.

## Metadata

Three files describe the dataset. The **layer catalog** has one row per
layer: where it came from, which version, when, its checksum, and how it
was processed.

``` r

catalog <- build_layer_catalog(
  raw = list(watershed_boundary = ws_raw, dem = dem_raw, streams = streams_raw,
             soils = soils_raw, precip = precip_raw, forest = forest_raw,
             disturbance = dist_raw, roads = roads_raw, roads_tiger = tiger_raw,
             roads_blm = blm_raw, ownership = own_raw),
  harmonized = list(watershed_boundary = ws_final, dem = dem_final,
                    streams = streams_final, soils = soils_final[1:3],
                    precip = precip_final, forest = forest_final,
                    disturbance = dist_final[1:5], roads = roads_final,
                    roads_tiger = tiger_final, roads_blm = blm_final,
                    ownership = own_final[c("ownership", "ownership_manager")])
)
```

The **data dictionary** has one row per variable, with its units,
description, and actual range in this watershed. Vector layers are named
by layer and rasters by variable, matching the crosswalk:

``` r

final_files <- c(
  list(watershed_boundary = ws_final, streams = streams_final, roads = roads_final,
       roads_tiger = tiger_final, roads_blm = blm_final, dem = dem_final,
       ownership = own_final[["ownership"]],
       ownership_manager = own_final[["ownership_manager"]]),
  as.list(soils_final[c("soil_kw", "soil_kf", "soil_pct_no_k")]),
  as.list(precip_final),
  as.list(forest_final),
  as.list(dist_final[1:5]),
  as.list(terrain_final),
  as.list(ic_final)
)
dictionary <- build_data_dictionary(final_files)
```

**EML** (Ecological Metadata Language) combines both with a title,
abstract, creator, and license that you write once. It needs the EML and
yaml packages: `install.packages(c("EML", "yaml"))`.

First copy the settings template into your project and open it:

``` r

file.copy(eml_settings_template(), "eml_settings.yml")
file.edit("eml_settings.yml")
```

**Before going on,** replace every `[bracketed]` value with your own
title, abstract, name, organization, email, and license, and save the
file. Keep the indentation as it is (spaces, not tabs).
[`build_eml()`](https://joelwise92.github.io/watershedharmonize/reference/build_eml.md)
stops with a list of anything still in brackets.

Then build the metadata:

``` r

build_eml(dictionary, catalog, ws_final, final_files, settings = "eml_settings.yml")
```

The result, `4_product/eml.xml`, is checked against the EML schema and
is ready for a repository such as HydroShare or the Environmental Data
Initiative.

## Many watersheds at once

[`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md)
runs everything above for one HUC12, and
[`build_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/build_watersheds.md)
runs it for many in one project folder. For example, every HUC12 in the
Smith River subbasin (HUC8 10030103):

``` r

basin <- huc12s_in("10030103")
summary <- build_watersheds(basin$huc12, eml_settings = "eml_settings.yml")
summary
```

A watershed or layer that fails is recorded in the summary
(`4_product/build_summary.csv`) and the run continues. Run the same call
again later to fill in what failed: everything already downloaded is
reused.

## A different watershed

Change the HUC12 code and run the same script. The package works
anywhere in the lower 48 states, with two limits: NOAA Atlas 14 does not
cover every state (Oregon and Washington, for example), and roads are
National Forest System roads only.
