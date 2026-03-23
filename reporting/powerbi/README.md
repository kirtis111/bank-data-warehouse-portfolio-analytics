# Power BI report — bank portfolio analytics

## Where the file lives

SharePoint: `Data & Analytics > Power BI Reports > bank-portfolio-analytics.pbix`

Published workspace: `Bank Analytics` in the Power BI service (internal Power BI tenant). Direct link in the team Confluence.

---

## Connecting to Snowflake

The report connects to Snowflake via the on-premises data gateway. You should not need to configure this yourself — the connection is managed by BI Operations.

If you are setting up a new development machine and need to connect locally:

1. Install the Snowflake ODBC driver (download from the Snowflake portal)
2. Create a DSN named `SNOWFLAKE_ANALYTICS_PROD` pointing at the prod account
3. In Power BI Desktop: Get Data → Snowflake → enter the account identifier and use the DSN

DirectQuery tables (fct_transactions, fct_loans) run live against Snowflake when visuals render. Import tables refresh on the gateway schedule. On a slow connection, the DirectQuery pages can take 10–20 seconds to render — this is expected.

---

## Report structure

Three pages:

1. **Portfolio Summary** — Executive KPI overview. Designed for the monthly management pack. The four header cards (Transaction Volume MTD, Active Customers, Loan Book Size, NPL Rate) are the headline metrics from `docs/data_dictionary/metric_glossary.md`.

2. **Customer Analytics** — Customer segmentation, geographic breakdown, and top-customer concentration. Includes the 90-day active customer trend chart.

3. **Loan Portfolio** — Loan book health. IFRS 9 stage distribution, NPL rate trend (8 quarters), vintage heat map (from the loan_vintage_analysis analysis query), product mix.

4. **Pipeline Health** — Data freshness monitoring for internal use. Shows last GE run per table, row count trends, and last failure details. Not included in the monthly management pack export.

---

## Refreshing credentials

If you see a "credentials error" or "unable to connect to data source":

1. Open the Power BI service (not Desktop)
2. Go to Settings → Datasets → bank-portfolio-analytics
3. Click Data source credentials → Edit credentials
4. Enter your Snowflake username and password
5. Click Sign in

If you still get errors after this, the issue is likely the on-premises gateway. Contact `#bi-ops` in Slack.

---

## Exporting the management pack

For the monthly management pack:

1. Open the report in the Power BI service
2. Set the date slicer to the report month
3. Export → Export to PDF (not PowerPoint — the formatting breaks)
4. Pages to include: Portfolio Summary, Customer Analytics, Loan Portfolio
5. Exclude the Pipeline Health page from the export

The PDF goes to the CFO's office SharePoint folder: `Finance > Management Packs > [YYYY-MM]`.
