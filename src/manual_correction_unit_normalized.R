library(tidyverse)

# Latest version of gold standard
df <- read_csv("data/processed/combined_annotations/gold_standard_with_ISINs_edited_revised_2.csv")

# Extended unit dictionary with LLM versions
unit_dict <- read_csv("data/processed/unit_normalization/unit_normalization_dict_extended.csv") |>
  select(unit, unit_normalized_updated = normalized_unit, factor)

# For later separate look up of factor for standardization after manual correction
factor_dict <- unit_dict |>
  filter(!is.na(unit_normalized_updated)) |>
  distinct(unit_normalized_updated, factor)
unit_dict <- select(unit_dict, -factor)

# 1. Look-up: normalise units with the extended dictionary -------------------
df <- df |> left_join(unit_dict, by = "unit")

# 2. Manual corrections per report and unit for ambiguous units ---------------
# MT CO2e could be either million metric tons CO2e or metric tons CO2e, 
# so we checked the reports manually and compiled correct normalized units
manual <- tribble(
  ~report_name,                                          ~unit,                      ~unit_normalized_corrected, ~reason,
  "acuity brands inc_2022_report.pdf",                   "MT CO2e",                  "t CO2e", "checked by report and aligns with BB",
  "acuity brands inc_2022_report.pdf",                   "MtCO2e",                   "t CO2e", "checked by report and aligns with BB",
  "americold realty inc_2022_report.pdf",                "MTCO2e",                   "t CO2e", "according to BB, not clear from report",
  "apollo commercial real estate fina_2019_report.pdf",  "MT CO2e",                  "t CO2e", "abbreviation MT = metric tons in report and BB",
  "blackline safety_2021_report.pdf",                    "MT CO2e",                  "t CO2e", "reference to GRI 305-1 with default t CO2e; explicit in 2024 report",
  "cabot corp_2018_report.pdf",                          "MM MT CO2e",               "Mt CO2e", "reference to GRI 305-1 with default t CO2e; aligns with BB",
  "cubesmart reit_2021_report.pdf",                      "MTCO2e",                   "t CO2e", "according to BB",
  "inchcape plc_2022_report.pdf",                        "tCO2e",                    "t CO2e", "all but Scope 3 total is given in t CO2e",
  "inchcape plc_2022_report.pdf",                        "m tCO2e",                  "Mt CO2e", "m t CO2e stands for million metric tons CO2e",
  "jpmorgan chase_2020_report.pdf",                      "MtCO2e",                   "t CO2e", "explicit mention of unit on page 29, aligns with BB",
  "rexford industrial realty reit_2022_report.pdf",      "MT CO2e",                  "t CO2e", "data book from 2025 shows values of similar scale in t CO2e",
  "rexford industrial realty reit_2022_report.pdf",      "MT C02e",                  "t CO2e", "data book from 2025 shows values of similar scale in t CO2e",
  "stantec inc_2019_report.pdf",                         "mtCO2e",                   "t CO2e", "explicit mention in report",
  "uniper_2019_report.pdf",                              "million metric tons",      "Mt CO2e", "explicit mention in report",
  "uniper_2019_report.pdf",                              "million metric tons CO2",  "Mt CO2e", "explicit mention in report",
  "uniper_2019_report.pdf",                              "m metric t CO2",           "Mt CO2e", "explicit mention in report",
  "uniper_2019_report.pdf",                              "metric tons",              "t CO2e", "explicit mention in report"
)

# 3. Manual correction for units with a value but no dictionary entry  ---------
df |>
  filter(!is.na(unit), is.na(unit_normalized_updated)) |>
  distinct(report_name, unit) |>
  print()


# Units without a dictionary entry (long free-text units) --------------------
manual_no_dict <- tribble(
  ~report_name,                               ~unit,                                                  ~unit_normalized_corrected, ~reason,
  "Daimler_2020_report.pdf",                  "CO2 emissions from energy consumption (in 1,000 t)",  "kt CO2e", "unit is given in 1,000 t",
  "dampskibsselskabet norden_2019_report.pdf", "CO2 emissions (1,000 tonnes)",                        "kt CO2e", "unit is given in 1,000 tonnes",
  "nordea_2017_report.pdf",                   "CO2e emissions (tonnes)",                              "t CO2e",  "unit is given in tonnes"
)

manual <- bind_rows(manual, manual_no_dict)

df <- df |>
  left_join(select(manual, report_name, unit, unit_normalized_corrected),
            by = c("report_name", "unit")) |>
  # If a manual correction exists, use it instead of the dictionary entry
  mutate(unit_normalized_updated = coalesce(unit_normalized_corrected, unit_normalized_updated)) |>
  select(-unit_normalized_corrected)

# 3. Add standardization factor: look up for the final (corrected) normalised unit ----------------
df <- df |> left_join(factor_dict, by = "unit_normalized_updated")

# Overview of what changed compared to the old column
df |>
  filter(coalesce(unit_normalized, "") != coalesce(unit_normalized_updated, "")) |>
  count(report_name, unit, unit_normalized, unit_normalized_updated) |>
  print(n = Inf)

# Replace old column with the new one and move factor column to the right of new normalized column
df <- df |>
  select(-unit_normalized) |>
  rename(unit_normalized = unit_normalized_updated) |>
  relocate(unit_normalized, .after = unit) |>
  relocate(factor, .after = unit_normalized)

# Save
write_csv(df, "data/processed/combined_annotations/gold_standard_with_ISINs_unit_normalized_updated.csv")
