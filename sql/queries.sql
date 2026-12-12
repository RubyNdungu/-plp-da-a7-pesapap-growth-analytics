-- Validation Query: Verify row counts, unique primary keys, null checks, and foreign key integrity across users, transactions, and experiment.
SELECT
    (SELECT COUNT(*) FROM users) AS users_rows,
    (SELECT COUNT(DISTINCT user_id) FROM users) AS users_unique_ids,
    (SELECT COUNT(*) FROM users WHERE user_id IS NULL OR signup_date IS NULL OR county IS NULL OR acquisition_channel IS NULL) AS users_null_rows,
    (SELECT COUNT(*) FROM transactions) AS txns_rows,
    (SELECT COUNT(DISTINCT txn_id) FROM transactions) AS txns_unique_ids,
    (SELECT COUNT(*) FROM transactions WHERE txn_id IS NULL OR user_id IS NULL OR txn_date IS NULL OR product IS NULL OR amount IS NULL) AS txns_null_rows,
    (SELECT COUNT(*) FROM transactions t LEFT JOIN users u ON t.user_id = u.user_id WHERE u.user_id IS NULL) AS orphan_txns,
    (SELECT COUNT(*) FROM experiment) AS exp_rows,
    (SELECT COUNT(DISTINCT user_id) FROM experiment) AS exp_unique_users,
    (SELECT COUNT(*) FROM experiment e LEFT JOIN users u ON e.user_id = u.user_id WHERE u.user_id IS NULL) AS orphan_exp_users;

-- Question a: What are PesaPap's core headline KPIs across users, active transacting users, total transactions, total volume (KES), average order value (AOV), and overall onboarding conversion rate?
SELECT
    COUNT(DISTINCT u.user_id) AS total_users,
    COUNT(DISTINCT t.user_id) AS transacting_users,
    ROUND(100.0 * COUNT(DISTINCT t.user_id) / COUNT(DISTINCT u.user_id), 2) AS pct_users_transacted,
    COUNT(t.txn_id) AS total_transactions,
    ROUND(COALESCE(SUM(t.amount), 0), 2) AS total_volume_kes,
    ROUND(COALESCE(AVG(t.amount), 0), 2) AS avg_transaction_amount_kes,
    ROUND(100.0 * AVG(CAST(e.converted AS REAL)), 2) AS overall_conversion_rate_pct
FROM users u
LEFT JOIN transactions t ON u.user_id = t.user_id
LEFT JOIN experiment e ON u.user_id = e.user_id;

-- Question b: How do total transaction volume, transaction count, average transaction value, and active transacting users break down by county?
SELECT
    u.county,
    COUNT(DISTINCT u.user_id) AS registered_users,
    COUNT(DISTINCT t.user_id) AS active_buyers,
    COUNT(t.txn_id) AS txn_count,
    ROUND(COALESCE(SUM(t.amount), 0), 2) AS total_volume_kes,
    ROUND(COALESCE(AVG(t.amount), 0), 2) AS avg_txn_amount_kes,
    ROUND(100.0 * COALESCE(SUM(t.amount), 0) / NULLIF((SELECT SUM(amount) FROM transactions), 0), 2) AS volume_share_pct
FROM users u
LEFT JOIN transactions t ON u.user_id = t.user_id
GROUP BY u.county
ORDER BY total_volume_kes DESC;

-- Question c: How do transaction volume, transaction count, average amount, and unique users compare across product lines (Airtime, Bill Pay, Send Money, Merchant Pay)?
SELECT
    product,
    COUNT(txn_id) AS txn_count,
    COUNT(DISTINCT user_id) AS unique_users,
    ROUND(SUM(amount), 2) AS total_volume_kes,
    ROUND(AVG(amount), 2) AS avg_txn_amount_kes,
    ROUND(100.0 * SUM(amount) / (SELECT SUM(amount) FROM transactions), 2) AS volume_share_pct,
    ROUND(100.0 * COUNT(txn_id) / (SELECT COUNT(*) FROM transactions), 2) AS txn_share_pct
FROM transactions
GROUP BY product
ORDER BY total_volume_kes DESC;

-- Question d: Which acquisition channels bring in the most users, highest transacting share, strongest total volume, and highest volume per acquired user?
SELECT
    u.acquisition_channel,
    COUNT(DISTINCT u.user_id) AS acquired_users,
    COUNT(DISTINCT t.user_id) AS transacting_users,
    COUNT(t.txn_id) AS txn_count,
    ROUND(COALESCE(SUM(t.amount), 0), 2) AS total_volume_kes,
    ROUND(COALESCE(SUM(t.amount), 0) * 1.0 / COUNT(DISTINCT u.user_id), 2) AS volume_per_acquired_user_kes,
    ROUND(100.0 * AVG(CAST(e.converted AS REAL)), 2) AS conversion_rate_pct
FROM users u
LEFT JOIN transactions t ON u.user_id = t.user_id
LEFT JOIN experiment e ON u.user_id = e.user_id
GROUP BY u.acquisition_channel
ORDER BY volume_per_acquired_user_kes DESC;

-- Question e: How does monthly transaction volume and transaction count evolve over time?
SELECT
    STRFTIME('%Y-%m', txn_date) AS txn_month,
    COUNT(txn_id) AS txn_count,
    COUNT(DISTINCT user_id) AS active_users,
    ROUND(SUM(amount), 2) AS monthly_volume_kes,
    ROUND(AVG(amount), 2) AS avg_txn_amount_kes
FROM transactions
GROUP BY STRFTIME('%Y-%m', txn_date)
ORDER BY txn_month;

-- Question f: What are the experiment group sizes, conversion counts, conversion rates, and average transaction volume per user across Group A and Group B?
SELECT
    e.group AS experiment_group,
    COUNT(DISTINCT e.user_id) AS users_in_group,
    SUM(e.converted) AS converted_users,
    ROUND(100.0 * AVG(CAST(e.converted AS REAL)), 2) AS conversion_rate_pct,
    ROUND(COALESCE(SUM(t.amount), 0), 2) AS total_txn_volume_kes,
    ROUND(COALESCE(SUM(t.amount), 0) * 1.0 / COUNT(DISTINCT e.user_id), 2) AS volume_per_user_kes
FROM experiment e
LEFT JOIN transactions t ON e.user_id = t.user_id
GROUP BY e.group
ORDER BY e.group;

-- Question g: How does monthly transaction volume change from one month to the next, classifying each month's momentum relative to the prior month using a CTE, CASE WHEN, and LAG?
WITH monthly_metrics AS (
    SELECT
        STRFTIME('%Y-%m', txn_date) AS txn_month,
        COUNT(txn_id) AS txn_count,
        ROUND(SUM(amount), 2) AS total_volume_kes
    FROM transactions
    GROUP BY STRFTIME('%Y-%m', txn_date)
),
lagged_metrics AS (
    SELECT
        txn_month,
        txn_count,
        total_volume_kes,
        LAG(total_volume_kes) OVER (ORDER BY txn_month) AS prev_month_volume_kes
    FROM monthly_metrics
)
SELECT
    txn_month,
    txn_count,
    total_volume_kes,
    prev_month_volume_kes,
    ROUND(total_volume_kes - prev_month_volume_kes, 2) AS mom_change_kes,
    ROUND(100.0 * (total_volume_kes - prev_month_volume_kes) / NULLIF(prev_month_volume_kes, 0), 2) AS mom_growth_pct,
    CASE
        WHEN prev_month_volume_kes IS NULL THEN 'Baseline Month'
        WHEN total_volume_kes > prev_month_volume_kes * 1.05 THEN 'Strong Growth'
        WHEN total_volume_kes >= prev_month_volume_kes THEN 'Modest Growth'
        WHEN total_volume_kes >= prev_month_volume_kes * 0.95 THEN 'Slight Pullback'
        ELSE 'Sharp Contraction'
    END AS mom_momentum_status
FROM lagged_metrics
ORDER BY txn_month;

-- Question h: For each user's chronological sequence of transactions, what is the gap in days since their previous transaction and how do we classify repeat cadence using a CTE, CASE WHEN, and LAG?
WITH user_txn_sequence AS (
    SELECT
        user_id,
        txn_id,
        txn_date,
        product,
        amount,
        ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY txn_date, txn_id) AS txn_seq_num,
        LAG(txn_date) OVER (PARTITION BY user_id ORDER BY txn_date, txn_id) AS prev_txn_date,
        LAG(amount) OVER (PARTITION BY user_id ORDER BY txn_date, txn_id) AS prev_txn_amount
    FROM transactions
),
cadence_calc AS (
    SELECT
        user_id,
        txn_id,
        txn_date,
        prev_txn_date,
        txn_seq_num,
        amount,
        prev_txn_amount,
        CAST(JULIANDAY(txn_date) - JULIANDAY(prev_txn_date) AS INTEGER) AS days_since_prev_txn
    FROM user_txn_sequence
)
SELECT
    user_id,
    txn_id,
    txn_date,
    prev_txn_date,
    txn_seq_num,
    days_since_prev_txn,
    amount,
    prev_txn_amount,
    CASE
        WHEN prev_txn_date IS NULL THEN 'First Transaction'
        WHEN days_since_prev_txn <= 7 THEN 'Weekly / High Frequency'
        WHEN days_since_prev_txn <= 30 THEN 'Monthly / Active Repeat'
        ELSE 'Dormant Return (>30d)'
    END AS repeat_cadence_segment
FROM cadence_calc
ORDER BY user_id, txn_seq_num
LIMIT 200;
