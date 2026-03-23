import streamlit as st
import plotly.graph_objects as go
from snowflake_conn import run_query, run_query_fresh


def render():
    st.markdown("## Data quality")
    st.markdown(
        "Self-serve monitoring for the analytics team. "
        "Shows GE validation status and row count trends for gold-layer tables. "
        "Data on this page is not cached — it always reflects the current state."
    )

    # ----------------------------------------------------------------
    # Last pipeline run freshness
    # ----------------------------------------------------------------
    st.markdown("#### Pipeline freshness")

    freshness = run_query_fresh("""
        select
            table_name,
            max(run_timestamp)                              as last_run_at,
            datediff('hour', max(run_timestamp),
                     current_timestamp())                   as hours_ago,
            max(case when validation_success
                     then run_timestamp end)                as last_success_at,
            count(*)                                        as total_runs_30d,
            sum(case when validation_success
                     then 1 else 0 end)                     as successful_runs_30d
        from analytics_prod.marts.ge_validation_log
        where run_date >= current_date() - 30
        group by 1
        order by table_name
    """)

    if freshness.empty:
        st.warning(
            "The GE validation log table is not available. "
            "Ask DE to create it per docs/specifications/dag_spec.md."
        )
    else:
        for _, row in freshness.iterrows():
            hours = row["hours_ago"] or 999
            pass_rate = (
                row["successful_runs_30d"] / row["total_runs_30d"] * 100
                if row["total_runs_30d"] else 0
            )

            if hours < 25:
                status_icon = "🟢"
                status_text = f"{int(hours)}h ago"
            elif hours < 49:
                status_icon = "🟡"
                status_text = f"{int(hours)}h ago — approaching SLA"
            else:
                status_icon = "🔴"
                status_text = f"{int(hours)}h ago — SLA BREACHED"

            col1, col2, col3 = st.columns([2, 2, 1])
            col1.markdown(f"**{row['table_name']}** {status_icon} {status_text}")
            col2.markdown(f"30-day pass rate: **{pass_rate:.1f}%**")
            col3.markdown(f"{int(row['total_runs_30d'])} runs")

    st.markdown("---")

    # ----------------------------------------------------------------
    # Row count trend
    # ----------------------------------------------------------------
    st.markdown("#### fct_transactions row count trend")

    row_counts = run_query("""
        select
            date_trunc('month', transaction_date)::date     as month,
            count(*)                                        as row_count
        from analytics_prod.marts.fct_transactions
        where transaction_date >= dateadd('month', -12, current_date())
        group by 1
        order by 1
    """)

    if not row_counts.empty:
        fig = go.Figure()
        fig.add_scatter(
            x=row_counts["month"],
            y=row_counts["row_count"],
            mode="lines+markers",
            line=dict(color="#003168", width=2),
            marker=dict(size=6)
        )
        # Add ±10% bands around the trailing mean
        mean_count = row_counts["row_count"].mean()
        fig.add_hline(y=mean_count * 1.1, line_dash="dot",
                      line_color="#E8A020", annotation_text="+10%")
        fig.add_hline(y=mean_count * 0.9, line_dash="dot",
                      line_color="#E8A020", annotation_text="-10%")
        fig.update_layout(
            height=260,
            margin=dict(t=10, b=10, l=0, r=0),
            plot_bgcolor="white",
            yaxis=dict(gridcolor="#F0F0F0"),
            xaxis_title="",
            yaxis_title="Rows"
        )
        st.plotly_chart(fig, use_container_width=True)
        st.caption(
            "Dashed lines show ±10% from the trailing 12-month mean. "
            "Drops outside this band are flagged in the GE freshness suite."
        )

    st.markdown("---")

    # ----------------------------------------------------------------
    # Recent GE failures
    # ----------------------------------------------------------------
    st.markdown("#### Recent validation failures")

    failures = run_query_fresh("""
        select
            run_date,
            table_name,
            expectation_type,
            column_name,
            observed_value,
            failure_message
        from analytics_prod.marts.ge_validation_log
        where validation_success = false
          and run_date >= current_date() - 14
        order by run_date desc
        limit 20
    """)

    if failures.empty:
        st.success("No validation failures in the past 14 days.")
    else:
        st.dataframe(failures, use_container_width=True, hide_index=True)
        st.caption(
            "For each failure, check `data_quality/expectations/` to understand "
            "the expectation that was violated, then follow "
            "`docs/runbooks/runbook_data_freshness_alert.md`."
        )
