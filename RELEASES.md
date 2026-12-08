# Releases

## v22.4.0.6 — 2026-12-08
- File: Rutter_AccountLink_22.4.0.6.app (signed, Azure Trusted Signing)
- Submitted to Partner Center for automated validation (~3+ business days)
- Changes: importBankTransactions action on the bank accounts API (FND-4598) to add bank feed transactions to a per-account Rutter Payment Reconciliation Journal, skipping transaction IDs Dynamics already holds and returning the existing line for duplicates; setDimensions action (FND-3324) to merge dimensions into existing journal lines, and an optional per-line dimensionSetLines on createLines/updateLines/replaceLines. Calls without dimensionSetLines behave as before.

## v22.4.0.5 — 2026-11-12
- File: Rutter_AccountLink_22.4.0.5.app (signed, Azure Trusted Signing)
- Submitted to Partner Center for automated validation (~3+ business days)
- Changes: updateLines action (FND-3328) to update existing journal lines in one transaction, matching BC's PATCH on page 6407 (unchanged fields skipped, option captions, renames checked against an existing batch); replaceLines action (FND-3329) to delete, update and create journal lines in one transaction, with errors naming the failing part. Shipped actions unchanged.

## v22.4.0.4 — 2026-11-09
- File: Rutter_AccountLink_22.4.0.4.app (signed, Azure Trusted Signing)
- Submitted to Partner Center for automated validation (~3+ business days)
- Changes: postPaymentToBills action (FND-4220) to post one vendor payment line and apply exact amounts to several bills in one transaction, with BC's apply commits suppressed so any failure rolls the payment back; bill ids validated as GUIDs.

## v22.4.0.3 — 2026-10-06
- File: Rutter_AccountLink_22.4.0.3.app (signed, Azure Trusted Signing)
- Submitted to Partner Center for automated validation (~3+ business days)
- Changes: createLines action to create a set of journal lines in one transaction (fixed field order, VAT/tax overrides, balancing posting groups, custom fields via page 6407 incl. page extensions, over-length and date-formula handling).
- Live: 2026-10-06

## v22.4.0.2 — 2026-09-01
- File: Rutter_AccountLink_22.4.0.2.app (signed, Azure Trusted Signing)
- Submitted to Partner Center for automated validation (~3+ business days)
- Changes: invoice credit memos report now shows correct amount applied per invoice; repo file cleanup; new predeploy file-prep skill.

## v22.4.0.1 — 2026-08-26
- File: Rutter_AccountLink_22.4.0.1.app (signed, Azure Trusted Signing)
- Submitted to Partner Center for automated validation (~3+ business days)
- Changes: batch delete journal lines batch operation; VAT country tax area/tax group equivalent support for journal lines; new post-lines action to post a given set of journal lines.

## v22.3.0.17 — 2026-08-10
- File: Rutter_AccountLink_22.3.0.17.app (signed, Azure Trusted Signing)
- Submitted to Partner Center for automated validation (~3+ business days)
- Changes: FND-2811 fix — stamp CLE's RTR Sales Invoice Id from "Sales Invoice Entity Aggregate".Id (the field the public salesInvoices API actually binds "id" to) instead of re-deriving it via Draft Invoice SystemId, fixing order-posted invoices getting the wrong GUID; PreviewMode early exit added.
