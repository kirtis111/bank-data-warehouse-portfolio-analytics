import streamlit as st
import plotly.express as px
import plotly.graph_objects as go
from snowflake_conn import run_query


def render():
    st.markdown("## Loan portfolio")
    st.markdown("Metrics as of the most recent month-end snapshot.")

    snap_date = run_query(
        "select max(snapshot_date) as snap from analytics_prod.marts.fct_loans"
    )
    latest = snap_date["snap"].iloc[0] if not snap_date.empty else "unknown"
    st.caption(f"Snapshot date: {latest}")

    # ----------------------------------------------------------------
    # IFRS 9 stage breakdown
    # ----------------------------------------------------------------
    col_left, col_right = st.columns(2)

    with col_left:
        st.markdown("#### IFRS 9 stage distribution")
        stages = run_query(f"""
            select
                ifrs9_stage_name                                as stage,
                ifrs9_stage,
                count(distinct loan_id)                         as loan_count,
                sum(outstanding_principal_cad) / 1e9           as book_billions
            from analytics_prod.marts.fct_loans
            where snapshot_date = '{latest}'
              and loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
            group by 1, 2
            order by 2
        """)

        if not stages.empty:
            fig = px.bar(
                stages,
                x="stage",
                y="book_billions",
                color="stage",
                color_discrete_map={
                    "Performing": "#003168",
                    "Underperforming": "#E8A020",
                    "Non-performing": "#C0392B"
                },
                labels={"book_billions": "Outstanding ($B)", "stage": ""},
                text_auto=".2f"
            )
            fig.update_layout(
                height=280,
                showlegend=False,
                margin=dict(t=10, b=10, l=0, r=0),
                plot_bgcolor="white",
                yaxis=dict(gridcolor="#F0F0F0")
            )
            st.plotly_chart(fig, use_container_width=True)

    with col_right:
        st.markdown("#### NPL rate trend — trailing 8 snapshots")
        npl_trend = run_query("""
            select
                snapshot_date,
                round(
                    div0(
                        sum(case when is_credit_impaired
                                 then outstanding_principal_cad end),
                        sum(outstanding_principal_cad)
                    ) * 100, 4
                ) as npl_rate_pct
            from analytics_prod.marts.fct_loans
            where loan_status not in ('WRITTEN_OFF', 'PAID_OFF')
            group by 1
            order by 1 desc
            limit 8
        """)

        if not npl_trend.empty:
            npl_trend = npl_trend.sort_values("snapshot_date")
            fig2 = px.line(
                npl_trend,
                x="snapshot_date",
                y="npl_rate_pct",
                markers=True,
                labels={"npl_rate_pct": "NPL rate (%)", "snapshot_date": ""}
            )
            fig2.update_traces(line_color="#C0392B", marker_color="#C0392B")
            fig2.update_layout(
                height=280,
                margin=dict(t=10, b=10, l=0, r=0),
                plot_bgcolor="white",
                yaxis=dict(gridcolor="#F0F0F0")
            )
            st.plotly_chart(fig2, use_container_width=True)

    st.markdown("---")

    # ----------------------------------------------------------------
    # Product mix table
    # ----------------------------------------------------------------
    st.markdown("#### Loan book by product")
    product_mix = run_query(f"""
        select
            dp.product_category,
            dp.product_name,
            count(distinct fl.loan_id)                          as loans,
            round(sum(fl.outstanding_principal_cad) / 1e9, 3)  as book_billions_cad,
            round(avg(fl.interest_rate_pct), 2)                 as avg_rate_pct,
            round(div0(
                sum(case when fl.is_credit_impaired
                         then fl.outstanding_principal_cad end),
                sum(fl.outstanding_principal_cad)
            ) * 100, 3)                                         as npl_rate_pct
        from analytics_prod.marts.fct_loans fl
        left join analytics_prod.marts.dim_product dp on fl.product_key = dp.product_key
        where fl.snapshot_date = '{latest}'
          and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
        group by 1, 2
        order by 4 desc
    """)

    if not product_mix.empty:
        product_mix.columns = [
            "Category", "Product", "Loan count",
            "Book ($B)", "Avg rate (%)", "NPL rate (%)"
        ]
        st.dataframe(product_mix, use_container_width=True, hide_index=True)
