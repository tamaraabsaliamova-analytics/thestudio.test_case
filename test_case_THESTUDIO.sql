-- Query 1: Paid invoices with correct attribution

WITH paid_dates AS (
    SELECT
        checkout_id,
        MAX(state_set_at) AS paid_date
    FROM `sql-case-test-thestudio.test_case_THESTUDIO.checkouts_transitions`
    WHERE state = 'completed'
    GROUP BY checkout_id
),

order_enriched AS (
    SELECT
        o.order_id,
        o.invoice_id,
        o.checkout_id,
        o.customer_email,
        pd.paid_date
    FROM `sql-case-test-thestudio.test_case_THESTUDIO.orders` o
    LEFT JOIN paid_dates pd
        ON o.checkout_id = pd.checkout_id
),

invoice_level AS (
    SELECT
        i.invoice_id,
        i.buyer_type,
        i.creator_name,
        i.amount,
        MAX(oe.paid_date) AS paid_date,
        ARRAY_AGG(DISTINCT oe.customer_email IGNORE NULLS LIMIT 1)[OFFSET(0)] AS customer_email
    FROM `sql-case-test-thestudio.test_case_THESTUDIO.invoices` i
    LEFT JOIN order_enriched oe
        ON i.invoice_id = oe.invoice_id
    GROUP BY
        i.invoice_id,
        i.buyer_type,
        i.creator_name,
        i.amount
),

final_paid_invoices AS (
    SELECT
        il.invoice_id,
        il.amount,
        il.paid_date,
        CASE
            WHEN il.buyer_type = 'VirtualCustomer' THEN il.creator_name
            WHEN il.buyer_type = 'Customer' THEN hc.contact_owner
            ELSE NULL
        END AS rep_name
    FROM invoice_level il
    LEFT JOIN `sql-case-test-thestudio.test_case_THESTUDIO.hubspot_contacts` hc
        ON il.customer_email = hc.email
)

SELECT
    invoice_id,
    rep_name,
    paid_date,
    amount
FROM final_paid_invoices
WHERE paid_date IS NOT NULL
ORDER BY paid_date;


-- Query 2: Paid revenue and DIY lead conversion per rep

WITH paid_dates AS (
    SELECT
        checkout_id,
        MAX(state_set_at) AS paid_date
    FROM `sql-case-test-thestudio.test_case_THESTUDIO.checkouts_transitions`
    WHERE state = 'completed'
    GROUP BY checkout_id
),

order_enriched AS (
    SELECT
        o.order_id,
        o.invoice_id,
        o.checkout_id,
        o.customer_email,
        pd.paid_date
    FROM `sql-case-test-thestudio.test_case_THESTUDIO.orders` o
    LEFT JOIN paid_dates pd
        ON o.checkout_id = pd.checkout_id
),

invoice_level AS (
    SELECT
        i.invoice_id,
        i.buyer_type,
        i.creator_name,
        i.amount,
        MAX(oe.paid_date) AS paid_date,
        ARRAY_AGG(DISTINCT oe.customer_email IGNORE NULLS LIMIT 1)[OFFSET(0)] AS customer_email
    FROM `sql-case-test-thestudio.test_case_THESTUDIO.invoices` i
    LEFT JOIN order_enriched oe
        ON i.invoice_id = oe.invoice_id
    GROUP BY
        i.invoice_id,
        i.buyer_type,
        i.creator_name,
        i.amount
),

paid_invoices AS (
    SELECT
        il.invoice_id,
        il.buyer_type,
        il.amount,
        il.paid_date,
        CASE
            WHEN il.buyer_type = 'VirtualCustomer' THEN il.creator_name
            WHEN il.buyer_type = 'Customer' THEN hc.contact_owner
            ELSE NULL
        END AS rep_name
    FROM invoice_level il
    LEFT JOIN `sql-case-test-thestudio.test_case_THESTUDIO.hubspot_contacts` hc
        ON il.customer_email = hc.email
    WHERE il.paid_date IS NOT NULL
),

paid_revenue_per_rep AS (
    SELECT
        rep_name,
        SUM(amount) AS paid_revenue
    FROM paid_invoices
    GROUP BY rep_name
),

diy_paid_orders_per_rep AS (
    SELECT
        rep_name,
        COUNT(DISTINCT invoice_id) AS paid_diy_orders
    FROM paid_invoices
    WHERE buyer_type = 'Customer'
    GROUP BY rep_name
),

diy_leads_per_rep AS (
    SELECT
        contact_owner AS rep_name,
        COUNT(*) AS total_diy_leads
    FROM `sql-case-test-thestudio.test_case_THESTUDIO.hubspot_contacts`
    WHERE is_lead = TRUE
    GROUP BY contact_owner
)

SELECT
    COALESCE(r.rep_name, l.rep_name, p.rep_name) AS rep_name,
    IFNULL(r.paid_revenue, 0) AS paid_revenue,
    IFNULL(l.total_diy_leads, 0) AS total_diy_leads,
    IFNULL(p.paid_diy_orders, 0) AS paid_diy_orders,
    ROUND(
        IFNULL(
            SAFE_DIVIDE(p.paid_diy_orders, NULLIF(l.total_diy_leads, 0)),
            0
        ),
        2
    ) AS lead_conversion
FROM paid_revenue_per_rep r
FULL OUTER JOIN diy_leads_per_rep l
    ON r.rep_name = l.rep_name
FULL OUTER JOIN diy_paid_orders_per_rep p
    ON COALESCE(r.rep_name, l.rep_name) = p.rep_name
ORDER BY rep_name;