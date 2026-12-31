# EDO 0.18.0 — career management

All career management stays offline and uses the existing schema-3 career file.
Optional fields are validated and legacy slots migrate without retroactive
sporting claims. Existing competitions, permanent transfers, finances, match
ratings, XP and contract thresholds remain unchanged.

* **Menajer:** choose playing time, earnings or development. Advice compares
  valid offers by actual contract terms, effective player GEN, modeled club
  positional depth and promised role. It does not accept an offer automatically
  or fabricate rival offers.
* **Kiralık transfer:** at season end, sufficient measured form with fewer than
  three starts in the six most recent role observations may earn up to three
  offers from lower positional-depth clubs. Loan salary is the parent wage;
  no extra signing bonus. One-season loan is shown explicitly, with any parent
  deal extension necessary to guarantee a one-season contract after return
  included in terms. Actual roster, league, contracts and sporting history move
  to the temporary club; after the loan the return offer restores the parent
  deal and trust adjusted for measured loan form. No fabricated appearances.
* **Milli takım:** existing eligibility remains unchanged. A qualifying
  invitation is displayed prominently with accept and season-specific decline.
  Decline never grants a cap and prevents the current season's tournament
  entry; next season restarts eligibility. Accept registers the national squad,
  and only a completed actual national match grants a cap. Existing pre-update
  national tournament participation remains playable.
* **Ödüller:** the full 14-fixture measured personal season ledger can award
  Mevki başarı ödülü (8 role-rated, 8 measured, 7 positional tasks completed,
  average at least 6.8) and Sezon istikrar ödülü (10 rated, 9 ratings at least
  7.0). Partial/legacy unobserved seasons cannot gain invented awards; awards
  are idempotent and do not generate extra match stats, XP, or cash.

Regression: tests/career_management_0180.gd through actual career screen actions,
the result reducer, local save/reload, national match begin/finish, loan/return,
and corrupted optional metadata. No physical-phone performance claim.
