import streamlit as st
import snowflake.connector
import pandas as pd
from typing import Optional


@st.cache_resource
def get_connection():
    """
    Returns a cached Snowflake connection. The @cache_resource decorator means
    the connection object is shared across all sessions and reruns — it persists
    until the app is restarted or the connection is closed.

    Credentials come from .streamlit/secrets.toml (local) or the Streamlit
    Community Cloud secrets manager (deployed). Never hardcode credentials here.
    """
    return snowflake.connector.connect(
        account=st.secrets["snowflake"]["account"],
        user=st.secrets["snowflake"]["user"],
        password=st.secrets["snowflake"]["password"],
        database=st.secrets["snowflake"]["database"],
        schema="MARTS",
        warehouse=st.secrets["snowflake"]["warehouse"],
        role=st.secrets["snowflake"]["role"],
        client_session_keep_alive=True
    )


@st.cache_data(ttl=900, show_spinner=False)
def run_query(sql: str) -> pd.DataFrame:
    """
    Run a SQL query and return a DataFrame. Results are cached for 15 minutes
    (ttl=900 seconds). The cache key is the SQL string itself — identical queries
    within the TTL window hit the cache, not Snowflake.

    For queries that should always be fresh (e.g. data quality checks), pass
    show_spinner=False and handle caching in the calling function with ttl=0.
    """
    conn = get_connection()
    try:
        cur = conn.cursor()
        cur.execute(sql)
        df = cur.fetch_pandas_all()
        # Snowflake returns column names in uppercase; normalize to lowercase
        df.columns = [c.lower() for c in df.columns]
        return df
    except Exception as e:
        st.error(f"Query failed: {e}")
        return pd.DataFrame()


def run_query_fresh(sql: str) -> pd.DataFrame:
    """Bypass cache — use for data quality and freshness checks."""
    conn = get_connection()
    cur = conn.cursor()
    cur.execute(sql)
    df = cur.fetch_pandas_all()
    df.columns = [c.lower() for c in df.columns]
    return df
