import streamlit as st
from streamlit.runtime.scriptrunner import get_script_run_ctx

st.set_page_config(
    page_title="Customer 360 | Bank Analytics",
    page_icon=None,
    layout="wide",
    initial_sidebar_state="expanded"
)

# Simple password gate — this is an internal tool used by relationship managers
# and analysts. It is NOT a production auth system. For proper SSO, the infra
# team would need to configure Azure AD integration at the Streamlit server level.
# Raise DA-541 if this becomes a compliance requirement.

def check_password():
    if "authenticated" not in st.session_state:
        st.session_state.authenticated = False

    if st.session_state.authenticated:
        return True

    st.markdown("## Bank Portfolio Analytics")
    st.markdown("Internal tool — authorized users only.")

    with st.form("login_form"):
        password = st.text_input("Access code", type="password")
        submitted = st.form_submit_button("Sign in")
        if submitted:
            if password == st.secrets.get("ACCESS_CODE", ""):
                st.session_state.authenticated = True
                st.rerun()
            else:
                st.error("Incorrect access code. Contact the analytics team.")

    return st.session_state.authenticated


if not check_password():
    st.stop()

# Navigation
with st.sidebar:
    st.markdown("### Navigation")
    page = st.radio(
        label="Page",
        options=["Portfolio Overview", "Customer 360", "Loan Portfolio", "Data Quality"],
        label_visibility="collapsed"
    )
    st.markdown("---")
    st.markdown(
        "<small style='color: #888;'>Data as of last pipeline run.<br>"
        "Check the Data Quality page for freshness.</small>",
        unsafe_allow_html=True
    )

# Route to pages
if page == "Portfolio Overview":
    from pages import portfolio_overview
    portfolio_overview.render()

elif page == "Customer 360":
    from pages import customer_360
    customer_360.render()

elif page == "Loan Portfolio":
    from pages import loan_portfolio
    loan_portfolio.render()

elif page == "Data Quality":
    from pages import data_quality
    data_quality.render()
