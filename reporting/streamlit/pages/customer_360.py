import streamlit as st
import plotly.express as px
from snowflake_conn import run_query


def render():
    st.markdown("## Customer 360")

    # ----------------------------------------------------------------
    # Customer lookup
    # ----------------------------------------------------------------
    col_search, col_btn = st.columns([3, 1])
    with col_search:
        customer_id = st.text_input(
            "Customer ID",
            placeholder="Enter a customer ID (e.g. C-0012847)",
            help="Customer IDs are visible in the CRM. Do not share customer IDs externally."
        )
    with col_btn:
        st.markdown("<div style='margin-top:28px'>", unsafe_allow_html=True)
        search = st.button("Look up", type="primary")
        st.markdown("</div>", unsafe_allow_html=True)

    if not customer_id or not search:
        st.info("Enter a customer ID above and click Look up.")
        return

    customer_id = customer_id.strip()

    # ----------------------------------------------------------------
    # Fetch customer record
    # ----------------------------------------------------------------
    customer = run_query(f"""
        select
            customer_id,
            full_name,
            province_code,
            city,
            income_band,
            credit_score_band,
            relationship_manager_id,
            pipeda_classification,
            dbt_valid_from
        from analytics_prod.marts.dim_customer
        where customer_id = '{customer_id}'
          and dbt_is_current = true
        limit 1
    """)

    if customer.empty:
        st.error(f"No current record found for customer ID: {customer_id}")
        st.markdown(
            "If this customer was recently added, the next pipeline run "
            "(06:00 ET weekdays) will make them available."
        )
        return

    row = customer.iloc[0]

    # ----------------------------------------------------------------
    # Identity header
    # ----------------------------------------------------------------
    st.markdown(f"### {row['full_name']}")

    # PIPEDA classification banner for compliance awareness
    pipeda = row["pipeda_classification"]
    pipeda_colors = {
        "Public": "#1A6B3C",
        "Internal": "#003168",
        "Confidential": "#B8600A",
        "Restricted": "#C0392B"
    }
    color = pipeda_colors.get(pipeda, "#666666")
    st.markdown(
        f"<div style='background:{color}15; border-left:3px solid {color}; "
        f"padding:8px 12px; border-radius:0 4px 4px 0; margin-bottom:16px'>"
        f"<span style='color:{color}; font-weight:500; font-size:13px'>"
        f"PIPEDA classification: {pipeda}</span></div>",
        unsafe_allow_html=True
    )

    col1, col2, col3 = st.columns(3)
    col1.markdown(f"**Province:** {row['province_code']}")
    col1.markdown(f"**City:** {row['city']}")
    col2.markdown(f"**Income band:** {row['income_band']}")
    col2.markdown(f"**Credit score band:** {row['credit_score_band']}")
    col3.markdown(f"**Relationship manager:** {row['relationship_manager_id'] or 'Unassigned'}")
    col3.markdown(f"**Record since:** {str(row['dbt_valid_from'])[:10]}")

    st.markdown("---")

    # ----------------------------------------------------------------
    # Transaction summary
    # ----------------------------------------------------------------
    st.markdown("#### Transaction summary — trailing 90 days")

    txn_summary = run_query(f"""
        select
            count(*)                                        as txn_count,
            sum(case when debit_credit_indicator = 'CREDIT'
                     then amount_cad end)                   as deposits_cad,
            sum(case when debit_credit_indicator = 'DEBIT'
                     then abs(amount_cad) end)              as withdrawals_cad,
            sum(amount_cad)                                 as net_flow_cad,
            max(transaction_date)                           as last_transaction_date
        from analytics_prod.marts.fct_transactions
        where customer_id = '{customer_id}'
          and transaction_date >= current_date() - 90
          and is_internal_transfer = false
    """)

    if not txn_summary.empty and txn_summary["txn_count"].iloc[0]:
        ts = txn_summary.iloc[0]
        c1, c2, c3, c4 = st.columns(4)
        c1.metric("Transactions", f"{int(ts['txn_count']):,}")
        c2.metric("Deposits", f"${ts['deposits_cad']/1000:.1f}K" if ts["deposits_cad"] else "$0")
        c3.metric("Withdrawals", f"${ts['withdrawals_cad']/1000:.1f}K" if ts["withdrawals_cad"] else "$0")
        c4.metric("Last activity", str(ts["last_transaction_date"])[:10])
    else:
        st.caption("No transactions in the past 90 days.")

    # Recent transaction list
    recent_txns = run_query(f"""
        select
            transaction_date,
            transaction_type_code,
            channel_code,
            amount_cad,
            debit_credit_indicator
        from analytics_prod.marts.fct_transactions
        where customer_id = '{customer_id}'
          and is_internal_transfer = false
        order by transaction_date desc
        limit 20
    """)

    if not recent_txns.empty:
        recent_txns["amount_cad"] = recent_txns["amount_cad"].apply(
            lambda x: f"${abs(x):,.2f}"
        )
        recent_txns.columns = ["Date", "Type", "Channel", "Amount", "D/C"]
        st.dataframe(recent_txns, use_container_width=True, hide_index=True)

    st.markdown("---")

    # ----------------------------------------------------------------
    # Open loans
    # ----------------------------------------------------------------
    st.markdown("#### Open loans")

    loans = run_query(f"""
        select
            fl.loan_id,
            dp.product_name,
            fl.origination_date,
            fl.maturity_date,
            fl.original_principal_cad,
            fl.outstanding_principal_cad,
            fl.interest_rate_pct,
            fl.days_past_due,
            fl.loan_status,
            fl.ifrs9_stage,
            fl.ifrs9_stage_name
        from analytics_prod.marts.fct_loans fl
        left join analytics_prod.marts.dim_product dp on fl.product_key = dp.product_key
        left join analytics_prod.marts.dim_customer dc on fl.customer_key = dc.customer_key
        where dc.customer_id = '{customer_id}'
          and fl.snapshot_date = (select max(snapshot_date) from analytics_prod.marts.fct_loans)
          and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
    """)

    if loans.empty:
        st.caption("No open loans.")
    else:
        for _, loan in loans.iterrows():
            status_color = {
                "CURRENT": "#1A6B3C",
                "ARREARS_<30": "#E8A020",
                "ARREARS_30": "#C0392B",
                "ARREARS_60": "#C0392B",
                "ARREARS_90+": "#8B0000"
            }.get(loan["loan_status"], "#666666")

            with st.expander(
                f"{loan['product_name']} — ${loan['outstanding_principal_cad']:,.0f} outstanding"
            ):
                lc1, lc2, lc3 = st.columns(3)
                lc1.markdown(f"**Loan ID:** {loan['loan_id']}")
                lc1.markdown(f"**Originated:** {str(loan['origination_date'])[:10]}")
                lc1.markdown(f"**Matures:** {str(loan['maturity_date'])[:10]}")
                lc2.markdown(f"**Original principal:** ${loan['original_principal_cad']:,.0f}")
                lc2.markdown(f"**Outstanding:** ${loan['outstanding_principal_cad']:,.0f}")
                lc2.markdown(f"**Interest rate:** {loan['interest_rate_pct']:.2f}%")
                lc3.markdown(
                    f"**Status:** <span style='color:{status_color}'>{loan['loan_status']}</span>",
                    unsafe_allow_html=True
                )
                lc3.markdown(f"**Days past due:** {int(loan['days_past_due'])}")
                lc3.markdown(f"**IFRS 9 stage:** {loan['ifrs9_stage']} — {loan['ifrs9_stage_name']}")
