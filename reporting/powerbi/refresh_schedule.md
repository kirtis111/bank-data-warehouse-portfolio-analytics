# Refresh schedule

| Table type | Refresh schedule | Gateway | Notes |
|---|---|---|---|
| Import tables (dims) | Daily 06:30 ET, Mon–Fri | On-prem gateway 1 | Triggered after dbt pipeline completes |
| `ge_validation_log` | Hourly 07:00–20:00 ET | On-prem gateway 1 | For Pipeline Health page freshness |
| DirectQuery (facts) | Live — no scheduled refresh | On-prem gateway 1 | Queries run on visual render |

**If a refresh fails:**

1. Check the gateway health: Power BI Admin Portal → Gateway Management
2. Check if the dbt pipeline ran successfully (Airflow dashboard)
3. If gateway is healthy and dbt ran, the issue may be Snowflake warehouse suspension — it auto-resumes but the first query can time out
4. Contact `#bi-ops` for gateway issues, `#data-platform` for Snowflake issues

**Failure notification:** BI Operations receives an email on refresh failure. They notify `#analytics-engineering` if the failure persists more than 2 hours.

**Manual refresh:** You can trigger a manual refresh from Power BI service → Datasets → Refresh now. Only use this if you've confirmed the upstream dbt run completed successfully.

---

**On-premise gateway:** `BK-GATEWAY-01` (Windows Server in the data centre)  
**Gateway contact:** BI Operations team, `#bi-ops`  
**Gateway owner:** BI Operations Manager
