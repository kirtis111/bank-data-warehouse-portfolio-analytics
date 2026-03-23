# Row-level security specification

Defines which Azure AD groups can see which data in the Power BI report. Review annually and whenever a new region or business unit is onboarded.

Last reviewed: October 2024. Next review: October 2025.

---

## RLS roles

### Role: `National_View`

**Members:** Senior leadership, CFO office, CRO office, Analytics team

**Access:** All provinces, all branch types, all product categories

```dax
-- No filter applied — unrestricted
TRUE()
```

**Azure AD group:** `BK-Analytics-National`

---

### Role: `Ontario_View`

**Members:** Ontario Retail Banking team, Ontario branch network leads

**Access:** Branches where `province_code = 'ON'` only

```dax
dim_branch[province_code] = "ON"
```

**Azure AD group:** `BK-Retail-Ontario`

---

### Role: `Quebec_View`

**Members:** Quebec Retail Banking team

```dax
dim_branch[province_code] = "QC"
```

**Azure AD group:** `BK-Retail-Quebec`

---

### Role: `Western_View`

**Members:** Western Canada Retail Banking team (BC, AB, SK, MB)

```dax
dim_branch[province_code] IN {"BC", "AB", "SK", "MB"}
```

**Azure AD group:** `BK-Retail-Western`

---

### Role: `Atlantic_View`

**Members:** Atlantic Canada team (NS, NB, NL, PE)

```dax
dim_branch[province_code] IN {"NS", "NB", "NL", "PE"}
```

**Azure AD group:** `BK-Retail-Atlantic`

---

## Adding a new user

1. Add the user to the appropriate Azure AD group (IT ServiceNow request)
2. The user will automatically inherit that group's RLS role on next Power BI sync (~15 minutes)
3. No changes needed to this spec or the Power BI model unless it's a new role

## Adding a new role

1. Define the DAX filter here first
2. Get sign-off from Analytics team lead and the relevant business unit VP
3. Add the role in Power BI Desktop (Modeling → Manage Roles)
4. Publish and test with a test user account before communicating rollout
5. Update this document and commit to git

## Relationship between RLS and the Snowflake roles

The Power BI RLS and the Snowflake role-based access are separate controls. A user seeing Ontario-only data in Power BI can still run unrestricted queries in Snowflake if they have the `REPORTER` Snowflake role. Both controls should be maintained. RLS is for the dashboard layer; Snowflake role grants are for the SQL access layer. If a user should not see certain data at all (including in SQL), the Snowflake role grant is the authoritative control.
