# DEC-003 — Fiscal year convention

**Status:** Ratified  
**Date:** August 2023  
**Ratified by:** Analytics team lead, Finance reporting lead  
**Implemented in:** `macros/fiscal_year.sql`, `dim_date.sql`, `dbt_project.yml` variable `fiscal_year_end_month: 11`

## Decision

The bank's fiscal year ends in **November**. Dates in November and December are attributed to the *following* fiscal year.

Example: November 1, 2024 belongs to FY2025. October 31, 2024 belongs to FY2024.

Fiscal quarters (Nov year-end):
- Q1: December, January, February
- Q2: March, April, May
- Q3: June, July, August
- Q4: September, October, November

## Rationale

The Finance reporting team uses a November year-end convention and all executive reporting is built around this. Aligning the DW fiscal calendar to Finance eliminates a constant source of translation errors when comparing DW output to Finance output.

Two alternative fiscal calendars were considered: (1) calendar year (Jan–Dec), which would simplify the fiscal_year macro but would require Finance to translate every number; (2) October year-end (used by some subsidiaries), which applies to a different legal entity and is not relevant to the retail bank DW.

## Implementation note

The `fiscal_year` macro accepts an optional `year_end_month` parameter so models can override the default if needed (e.g. for a future subsidiary integration with a different fiscal year). The default reads from the `fiscal_year_end_month` project variable, which is set to 11.

## Known confusion point

Finance presentation materials sometimes label the quarters differently depending on the audience. The Q3 labelling issue documented in INV-001 was partly caused by a Finance analyst using calendar Q3 (Jul–Sep) in a slide that was labelled "Q3 FY2024" — which in the DW convention refers to Jun–Aug. When sharing reports with Finance, always include the explicit calendar date range alongside the fiscal quarter label.

