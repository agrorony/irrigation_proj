#############################################
# Perkins (PERK) – חודש אחרון Mesonet download
# Requires: R >= 4.2, package 'mesonet'
#############################################

# 1. Install and load package ----------------------------------------------

# Run this line once to install from CRAN:
# install.packages("mesonet")

library(mesonet)

# 2. Define station and date range -----------------------------------------

station_id <- "PERK"          # Perkins Mesonet station

# חישוב התאריכים של החודש האחרון
end_date   <- Sys.Date()                    # תאריך היום
start_date <- end_date - 30                 # 30 ימים אחורה

# המרה לפורמט טקסט
start_date <- as.character(start_date)
end_date   <- as.character(end_date)

cat("מוריד נתונים מ-", start_date, "עד", end_date, "\n")

# 3. Set up a local cache directory (so files are reused) ------------------

cache_dir <- "~/mesonet_cache"      # choose any folder you like
if (!dir.exists(cache_dir)) {
  dir.create(cache_dir, recursive = TRUE)
}

# 4. Retrieve sub-daily data from Mesonet ----------------------------------

# This downloads Mesonet Time Series (MTS) files if needed and returns
# a data.frame with sub-daily measurements (5-min air vars, 15-min soil temp,
# 30-min soil moisture, etc.) for the specified station and period.
# Variables include:
#  - RAIN (precipitation)
#  - TAIR (air temperature at 1.5 m)
#  - RELH (relative humidity)
#  - SRAD (solar radiation)
#  - WSPD, WDIR, WS2M (wind)
#  - PRES (pressure)
#  - TS05, TS25, TS60 (soil temperature under native vegetation)
#  - TR05, TR25, TR60 (delta-T for soil moisture)
#  - VW05, VW25, VW45 (volumetric soil water at shallower depths), etc.
# See ?mnet_retrieve and ?mnet_variable_definition for full list.

sub_daily <- mnet_retrieve(
  stid       = station_id,
  start_date = start_date,
  end_date   = end_date,
  file_cache = cache_dir,
  ask        = FALSE,   # do not ask about creating cache
  silent     = FALSE    # print progress
)

# Optional: remove units to simplify later processing
sub_daily <- mnet_drop_units(sub_daily)

# 5. (Optional but recommended) calculate volumetric water content (VWC) ----
# This uses TRxx + site/soil info and van Genuchten parameters internally.

sub_with_vwc <- mnet_calc_vwc(sub_daily)
# This will add columns like VWC05, VWC25, VWC60 if the necessary inputs exist.

# 6. Summarize to daily data -----------------------------------------------

# tz = "America/Chicago" is appropriate for Oklahoma (Central Time)
daily <- mnet_summarize(
  sub_daily = sub_with_vwc,
  tz        = "America/Chicago",
  interval  = "1 day",
  include_qc_variables = FALSE
)

# At this point, 'daily' includes many daily variables.
# Key ones you probably care about:
#  - RAIN   : daily liquid precipitation
#  - HAVG   : average humidity (relative humidity)
#  - TAVG   or TAIR_avg: average air temperature (depends on standardized names)
#  - WSPD   : average wind speed
#  - ATOT   : daily total solar radiation (MJ/m^2)
#  - PAVG   : average station pressure
#  - S5AV, S25AV, ... : average soil temperature at depths
#  - TR60_avg and/or VWxx_avg: soil moisture related vars (deep layer ~60 cm)

# Have a look at the column names to decide exactly what to use:
print(names(daily))

# 7. (Optional) Create a smaller daily table with key variables -------------

# NOTE:
# Use the actual column names that appear in 'names(daily)' on your machine.
# Below is an example selection; adjust names if needed.

cols_keep <- intersect(
  c(
    "DATE",        # date of summary (Central Time)
    "RAIN",        # daily rain
    "TAVG",        # or "TAIR_avg" depending on how it appears
    "HAVG",        # average humidity
    "WSPD",        # average 10 m wind speed
    "ATOT",        # total solar radiation (MJ/m^2)
    "PAVG",        # average station pressure (if present)
    "S5AV",        # soil temp 5 cm
    "S25AV",       # soil temp 25 cm
    "S60AV",       # soil temp 60 cm if present
    "TR60_avg",    # average delta-T at 60 cm
    "VW45_avg",    # volumetric soil water at 45 cm (closest to 1 m if present)
    "VWC60_avg"    # volumetric water content at 60 cm (if created by mnet_calc_vwc)
  ),
  names(daily)
)

daily_key <- daily[, cols_keep, drop = FALSE]

# 8. Save results to CSV ----------------------------------------------------

# יצירת שמות קבצים עם תאריך
date_suffix <- format(Sys.Date(), "%Y%m%d")

# Raw sub-daily data
write.csv(sub_with_vwc,
          file = paste0("perkins_subdaily_last_month_", date_suffix, ".csv"),
          row.names = FALSE)

# Daily summarized data
write.csv(daily_key,
          file = paste0("perkins_daily_last_month_", date_suffix, ".csv"),
          row.names = FALSE)

cat("\nנתונים נשמרו בהצלחה!\n")
cat("מספר ימים שהורדו:", nrow(daily_key), "\n")

#############################################
# End of script
#############################################