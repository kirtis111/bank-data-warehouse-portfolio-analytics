import streamlit as st
import plotly.express as px
import plotly.graph_objects as go
from snowflake_conn import run_query


def render():
    st.markdown("## Portfolio overview")
    st.markdown(
        "Month-to-date metrics. All figures in CAD. "
        "Excludes internal transfers. Fiscal year ends November."
    )

    # ----------------------------------------------------------------
    # KPI header row
    # ----------------------------------------------------------------
    kpis = run_query("""
        select
            sum(case when debit_credit_indicator = 'CREDIT'
                     and is_internal_transfer = false
                     then amount_cad end)                   as deposit_volume_cad,
            sum(case when debit_credit_indicator = 'DEBIT'
                     and is_internal_transfer = false
                     then abs(amount_cad) end)              as withdrawal_volume_cad,
            count(distinct customer_id)                     as transacting_customers,
            sum(case when is_large_cash_transaction
                     then 1 else 0 end)                     as large_cash_count
        from analytics_prod.marts.fct_transactions
        where date_trunc('month', transaction_date) = date_trunc('month', current_date())
          and is_internal_transfer = false
    """)

    loan_kpis = run_query("""
        select
            sum(outstanding_principal_cad)                  as loan_book_cad,
            round(
                div0(
                    sum(case when is_credit_impaired
                             then outstanding_principal_cad end),
                    sum(outstanding_principal_cad)
                ) * 100, 4
            )                                               as npl_rate_pct
        from analytics_prod.marts.fct_loans
        where snapshot_date = (select max(snapshot_date) from analytics_prod.marts.fct_loans)
          and loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
    """)

    col1, col2, col3, col4 = st.columns(4)

    if not kpis.empty:
        dep = kpis["deposit_volume_cad"].iloc[0] or 0
        wdr = kpis["withdrawal_volume_cad"].iloc[0] or 0
        cust = kpis["transacting_customers"].iloc[0] or 0
        lct = kpis["large_cash_count"].iloc[0] or 0

        col1.metric("Deposit volume (MTD)", f"${dep/1e9:.2f}B")
        col2.metric("Net flow (MTD)", f"${(dep - wdr)/1e6:.0f}M")
        col3.metric("Transacting customers", f"{int(cust):,}")
        col4.metric("Large cash transactions", f"{int(lct):,}")

    if not loan_kpis.empty:
        book = loan_kpis["loan_book_cad"].iloc[0] or 0
        npl = loan_kpis["npl_rate_pct"].iloc[0] or 0
        col1.metric("Loan book", f"${book/1e9:.2f}B")
        col2.metric("NPL rate", f"{npl:.2f}%")

    st.markdown("---")

    # ----------------------------------------------------------------
    # Monthly deposit trend
    # ----------------------------------------------------------------
    col_left, col_right = st.columns([2, 1])

    with col_left:
        st.markdown("#### Monthly deposit volume — trailing 13 months")
        monthly = run_query("""
            select
                transaction_month,
                sum(case when debit_credit_indicator = 'CREDIT'
                         and is_internal_transfer = false
                         then amount_cad end) / 1e9     as deposit_billions,
                sum(case when debit_credit_indicator = 'DEBIT'
                         and is_internal_transfer = false
                         then abs(amount_cad) end) / 1e9 as withdrawal_billions
            from analytics_prod.marts.fct_transactions
            where transaction_month >= dateadd('month', -13, date_trunc('month', current_date()))
              and is_internal_transfer = false
            group by 1
            order by 1
        """)

        if not monthly.empty:
            fig = go.Figure()
            fig.add_bar(
                x=monthly["transaction_month"],
                y=monthly["deposit_billions"],
                name="Deposits",
                marker_color="#003168"
            )
            fig.add_bar(
                x=monthly["transaction_month"],
                y=monthly["withdrawal_billions"],
                name="Withdrawals",
                marker_color="#5AA0D8"
            )
            fig.update_layout(
                barmode="group",
                height=320,
                margin=dict(t=10, b=10, l=0, r=0),
                yaxis_title="CAD billions",
                legend=dict(orientation="h", y=1.1),
                plot_bgcolor="white",
                yaxis=dict(gridcolor="#F0F0F0")
            )
            st.plotly_chart(fig, use_container_width=True)

    with col_right:
        st.markdown("#### Deposit mix by province")
        by_province = run_query("""
            select
                branch_province_code        as province,
                sum(case when debit_credit_indicator = 'CREDIT'
                         and is_internal_transfer = false
                         then amount_cad end) / 1e9 as deposit_billions
            from analytics_prod.marts.fct_transactions
            where date_trunc('month', transaction_date) = date_trunc('month', current_date())
              and is_internal_transfer = false
            group by 1
            having deposit_billions > 0
            order by 2 desc
        """)

        if not by_province.empty:
            fig2 = px.pie(
                by_province,
                values="deposit_billions",
                names="province",
                hole=0.45,
                color_discrete_sequence=px.colors.sequential.Blues_r
            )
            fig2.update_traces(textposition="inside", textinfo="percent+label")
            fig2.update_layout(
                height=320,
                margin=dict(t=10, b=10, l=0, r=0),
                showlegend=False
            )
            st.plotly_chart(fig2, use_container_width=True)

    # ----------------------------------------------------------------
    # Channel mix table
    # ----------------------------------------------------------------
    st.markdown("#### Transaction channel mix (MTD)")
    channels = run_query("""
        select
            channel_code,
            count(*)                                        as txn_count,
            round(100 * count(*) / sum(count(*)) over (), 2) as pct_of_total,
            sum(abs(amount_cad)) / 1e6                     as volume_mm_cad
        from analytics_prod.marts.fct_transactions
        where date_trunc('month', transaction_date) = date_trunc('month', current_date())
          and is_internal_transfer = false
        group by 1
        order by txn_count desc
    """)

    if not channels.empty:
        channels.columns = ["Channel", "Transactions", "% of total", "Volume ($M)"]
        channels["Volume ($M)"] = channels["Volume ($M)"].round(1)
        st.dataframe(channels, use_container_width=True, hide_index=True)
