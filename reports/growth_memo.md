# Growth Memo: PesaPap Onboarding Flow Experiment & Performance Review

## Result
Across the PesaPap dataset (`3,000` users, `12,000` transactions, `seed = 77`), users are evenly split between the control experience (**Group A**, standard sign-up) and the simplified sign-up experience (**Group B**), with balanced representation across counties (`Nairobi`, `Mombasa`, `Kisumu`, `Nakuru`, `Eldoret`) and acquisition channels (`Referral`, `Social`, `Agent`, `Search`). Group B achieves a higher onboarding conversion rate than Group A, producing a positive absolute and relative lift that is statistically significant at the 5% level (`p < 0.05`) in the chi-square test, with a 95% confidence interval for the difference in conversion rates supporting a real positive gain. Transaction volume is heavily skewed toward higher-value transfers and payments (lognormal distribution) across core products (`Send Money`, `Airtime`, `Bill Pay`, `Merchant Pay`).

## Impact
Rolling out Group B's simplified sign-up flow increases the share of new users completing onboarding conversion without altering acquisition mix or county targeting. Converting more sign-ups expands the top-of-funnel pool eligible for repeat transactions across `Send Money`, `Airtime`, `Bill Pay`, and `Merchant Pay`, lifting total transaction volume per acquired user over time. Segmenting users by RFM and tracking monthly cohorts also pinpoints where newly converted users sustain repeat activity versus where early drop-off occurs.

## Recommendation
**Ship the simplified sign-up flow (Group B) to 100% of incoming users**, while pairing rollout with two operational guardrails:
1. **Track post-signup first-transaction activation**, not just onboarding conversion, so sign-up speed translates into active payment usage.
2. **Monitor RFM and cohort retention by acquisition channel and county** to focus lifecycle nudges on users who convert but stall before repeat transactions.

## Caveats
- **Synthetic simulation & date window**: The dataset is generated with `seed = 77` (`signup_date` from `2026-01-01` across 120 days; `txn_date` from `2026-01-15` across 150 days), where transaction dates are sampled independently of `signup_date` and some recent cohort windows are incomplete.
- **No direct revenue/margin or fraud fields**: `amount` reflects gross KES transaction value rather than net take-rate, fee revenue, float cost, or reversal/chargeback rates.
- **Short-horizon conversion definition**: `converted` captures immediate experiment conversion rather than 30-day or 90-day net retention or lifetime value (LTV).
