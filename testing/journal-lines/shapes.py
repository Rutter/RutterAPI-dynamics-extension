#!/usr/bin/env python3
"""The payload catalogue — data, no HTTP.

Every shape is modelled on a real production payload. They were harvested from Datadog:

    env:production "Creating dimensionSetLines for journalLines"
    extra_fields: ["journalLinesRequest"]

That log carries the complete body the create strategy sent to Business Central. Re-run the
query before adding shapes — customer traffic is the only honest source for what a block has
to survive. The three that seeded this file:

  - Alaan (UAE):               AED + RTRCurrencyFactorAPI 3.6725 + vatProdPostingGroup
  - floatcard (CRONUS Canada): taxAreaCode "ON" + taxGroupCode FULLTAX
  - Alternative Payments:      21-line bank deposit, sourceType, lowercase "G/L account"

Dimensions (FND-4180), harvested from the same query over the 30 days to 2026-12-02: 2,184
requests from 51 connections, 191 of them with dimensions, from 6 connections. Only line 0 (the
G/L line) ever carries them, never a bank line. Counts per line: 1 (86), 2 (16), 3 (32), 4 (57).
190 of the 191 also send vatProdPostingGroup; 67 add genPostingType Purchase, genBusPostingGroup
and vatBusPostingGroup; one sends taxLiable false. None carry RTRVATAmountAPI or a currency.
The customers' own dimension codes (BUSINESS PILLAR, PROJECT CODE, LOCAT, ...) are retargeted to
the sandbox's DEPARTMENT, AREA, CUSTOMERGROUP and BUSINESSGROUP.

The shapes send dimensionSetLines as [{code, valueCode}], the form the backend sends createLines
(it dedupes by code first, so no shape repeats a code). The legacy
half applies them the way setJournalLinesDimensions does, one standard-API POST per dimension
after the line exists, and the suite compares both lines' dimension sets as well as
dimensionSetId. Values come from fx["dim"], which resolve() checks against the company.
Rollback and validation for bad dimensions live in dim_checks.py, not in failure_payloads.

Shapes take (cfg, fx) — the company config and the fixtures resolved from the API — so the
same catalogue retargets to any sandbox company without edits.
"""
import datetime, uuid

from harness import line_no

# Differences we have accepted, keyed by shape name. Legacy applies Account No. through
# "Account Id" at the very end of page 6407, so its Account No. is still blank when the bal
# account validates — which is why BC overwrites the description there and the AL block does
# not. Matching it would mean reintroducing the mismatched in-between state the block removes.
# balanceLcy is the journal page's running-balance display field and is never posted.
# Add an entry only with the reason written down; an unexplained one is a hidden regression.
# The bal posting group shapes carry a G/L bal account too, so the same two fields differ.
# Conflicting DEPARTMENT (FND-4180, deliberate change from FND-3324): validating the account by
# number gives the line DEPARTMENT=ADM, BC rejects the legacy POST of a second DEPARTMENT ("The
# dimension set line already exists") and the backend logs it and moves on, so the customer's
# value is silently dropped. createLines replaces the default with the sent value, as FND-3324
# decided. The set, its id and the shortcut code that follows it all differ.
ACCEPTED = {
    "bal account pair": {"description", "balanceLcy"},
    "bal posting groups, VAT before Gen (VAT5)": {"description", "balanceLcy"},
    "bal posting groups, VAT before Gen (ZERO)": {"description", "balanceLcy"},
    "account with default dimension by id, G/L bal account": {"description", "balanceLcy"},
    "account with default dimension by number, G/L bal account": {"description", "balanceLcy"},
    "account with default dimension by number, conflicting DEPARTMENT sent":
        {"dimensionSetId", "dimensionSetLines", "shortcutDimension1Code"},
}


def base_line(cfg, fx, **over):
    doc = uuid.uuid4()
    gl = cfg["gl"][0]
    p = {
        "journalTemplateName": "GENERAL",
        "journalBatchName": cfg["batch_name"],
        "lineNumber": line_no(),
        "postingDate": datetime.date.today().isoformat(),
        "documentNumber": str(doc)[:8],
        "externalDocumentNumber": str(doc).replace("-", "")[:35],
        "comment": str(doc),
        "description": "Expense | Reference ID: parity | Memo: harness",
        "accountType": "G/L Account",
        "accountId": fx["gl_id"][gl],
        "amount": 700.0,
    }
    p.update(over)
    return {k: v for k, v in p.items() if v is not None}


def dl(*pairs):
    return [{"code": c, "valueCode": v} for c, v in pairs]


def shapes(cfg, fx):
    """One line per shape, as (name, payload). Company-specific shapes are skipped where the
    company lacks the setup — USA has tax areas, UAE 2 has VAT posting groups."""
    gl2 = cfg["gl"][1]
    dept, area, group = fx["dim"]["DEPARTMENT"], fx["dim"]["AREA"], fx["dim"]["CUSTOMERGROUP"]
    biz = fx["dim"]["BUSINESSGROUP"]
    classes = [("DEPARTMENT", dept[0]), ("AREA", area[0]), ("CUSTOMERGROUP", group[0]),
               ("BUSINESSGROUP", biz[0])]
    out = [
        ("expense pair: debit", base_line(cfg, fx)),
        ("expense pair: credit", base_line(cfg, fx, amount=-700.0,
                                           accountId=fx["gl_id"][gl2])),
        ("lowercase accountType (Alternative Payments)",
         base_line(cfg, fx, accountType="G/L account")),
        ("bank line, two-step PATCH case",
         base_line(cfg, fx, accountType="Bank Account", accountId=fx["bank_gl_id"],
                   _bankAccountNumber=cfg["bank"])),
        ("linked payment line (sourceType)",
         base_line(cfg, fx, amount=-234.47, sourceType="Bank Account",
                   accountType="G/L account",
                   description="INVOICE_PAYMENT:37c59bd0-2eb3-f111-aaa8-000d3a4d7296")),
        ("bal account pair", base_line(cfg, fx, balAccountType="G/L Account", balAccountNumber=gl2)),
        # The balancing side can be a bank account too, and the old path patches it separately
        # for the same reason it patches the account side.
        ("bal account is a bank",
         base_line(cfg, fx, balAccountType="Bank Account", _balBankAccountNumber=cfg["bank"])),
        ("custom field passthrough", base_line(cfg, fx, onHold="RTR")),
        ("custom field date formula", base_line(cfg, fx, recurringFrequency="1M")),
    ]
    if cfg["currency"]:
        out.append(("foreign currency + factor (Alaan)",
                    base_line(cfg, fx, amount=57.14, currencyCode=cfg["currency"],
                              RTRCurrencyFactorAPI=3.6725)))
    if cfg["vat"]:
        bus, prod = cfg["vat"]
        out += [
            ("VAT prod posting group (Alaan)",
             base_line(cfg, fx, vatProdPostingGroup=prod, genPostingType="Purchase")),
            ("VAT bus + prod override",
             base_line(cfg, fx, genPostingType="Purchase",
                       RTRVatBusPostingGroupAPI=bus, RTRVatProdPostingGroupAPI=prod)),
            ("VAT + tax amount override",
             base_line(cfg, fx, genPostingType="Purchase",
                       RTRVatBusPostingGroupAPI=bus, RTRVatProdPostingGroupAPI=prod,
                       RTRVATAmountAPI=1.5)),
            ("AED + factor + VAT group (full Alaan shape)",
             base_line(cfg, fx, amount=57.14, currencyCode=cfg["currency"],
                       RTRCurrencyFactorAPI=3.6725, vatProdPostingGroup=prod)),
        ]
        # Bal. VAT Prod. sent before Bal. Gen. Prod., which resets it to the group's default.
        # Two VAT groups, so at least one differs from MISC's default and the reset would show.
        for bal_vat in (prod, "ZERO"):
            out.append((f"bal posting groups, VAT before Gen ({bal_vat})",
                        base_line(cfg, fx, balAccountType="G/L Account", balAccountNumber=gl2,
                                  balVatBusPostingGroup=bus, balVatProdPostingGroup=bal_vat,
                                  balGenPostingType="Purchase", balGenBusPostingGroup=bus,
                                  balGenProdPostingGroup="MISC",
                                  _expect={"balVatProdPostingGroup": bal_vat})))
        # Real dimension traffic (see the docstring): the G/L line of a two-line expense, with
        # 1 to 4 classes and the VAT prod group; the counts are lines over 30 days.
        for n, seen in ((1, 19), (2, 15), (3, 32), (4, 57)):
            out.append((f"{n} class{'es' if n > 1 else ''} + VAT prod group ({seen} lines)",
                        base_line(cfg, fx, vatProdPostingGroup=prod,
                                  dimensionSetLines=dl(*classes[:n]))))
        out.append(("1 class + gen and VAT posting groups (67 lines)",
                    base_line(cfg, fx, genPostingType="Purchase", genBusPostingGroup=bus,
                              vatBusPostingGroup=bus, vatProdPostingGroup=prod,
                              dimensionSetLines=dl(classes[0]))))
    # The two restore paths: validating Account No. pulls the account's VAT setup
    # (Validate("VAT Prod. Posting Group") -> VAT %, VAT Amount, VAT Base Amount) and its
    # default dimensions (CreateDimFromDefaultDim). The old accountId path did neither, so
    # RestoreAccountDefaults has to put back whatever the caller did not send.
    if cfg.get("vat_default_account"):
        acct = cfg["vat_default_account"]
        out.append(("account with VAT posting groups, none sent",
                    base_line(cfg, fx, accountId=fx["gl_id"][acct])))
    if cfg.get("dim_default_account"):
        acct = cfg["dim_default_account"]
        out.append(("account with default dimension, none sent",
                    base_line(cfg, fx, accountId=fx["gl_id"][acct])))
        # The other side of the same rule: identified by number, the account's defaults are
        # BC's to apply and must survive on both paths.
        out.append(("account with default dimension, sent by number",
                    base_line(cfg, fx, accountId=None, accountNumber=acct)))
        # Synthetic, not from traffic: no connection in the harvest sends a class on an account
        # with a default dimension. These test FND-3324's merge rule (sent code wins).
        out += [
            ("account with default dimension by number, another code sent",
             base_line(cfg, fx, accountId=None, accountNumber=acct,
                       dimensionSetLines=dl(("AREA", area[0])))),
            ("account with default dimension by number, conflicting DEPARTMENT sent",
             base_line(cfg, fx, accountId=None, accountNumber=acct,
                       dimensionSetLines=dl(("DEPARTMENT", dept[0])),
                       _expect={"dimensionSetLines": [("DEPARTMENT", dept[0])],
                                "shortcutDimension1Code": dept[0]})),
            ("account with default dimension by id, DEPARTMENT sent",
             base_line(cfg, fx, accountId=fx["gl_id"][acct],
                       dimensionSetLines=dl(("DEPARTMENT", dept[0])))),
        ]
        # Validating the bal account rebuilds dimensions from both accounts. Legacy validated a G/L
        # bal while Account No. was blank (bal defaults only); a bank bal it PATCHes in afterwards.
        out += [
            ("account with default dimension by id, G/L bal account",
             base_line(cfg, fx, accountId=fx["gl_id"][acct], balAccountType="G/L Account",
                       balAccountNumber=gl2)),
            ("account with default dimension by number, G/L bal account",
             base_line(cfg, fx, accountId=None, accountNumber=acct, balAccountType="G/L Account",
                       balAccountNumber=gl2)),
            ("account with default dimension by id, bank bal account",
             base_line(cfg, fx, accountId=fx["gl_id"][acct], balAccountType="Bank Account",
                       _balBankAccountNumber=cfg["bank"])),
        ]
    # The backend's new path sends a bank line by number in the one call; legacy creates it as a
    # G/L line and PATCHes the number in, which is what left stale balTaxGroupCode on refunds.
    # The legacy half here is a plain by-number POST, so this checks AL matches BC's own validate.
    out.append(("bank account sent by number",
                base_line(cfg, fx, accountId=None, accountType="Bank Account",
                          accountNumber=cfg["bank"])))

    # An account with a source currency converts the line when its number is validated: a 700
    # line against an AED account posted 163.63 to the ledger before the currency restore.
    if cfg.get("source_currency_account"):
        acct = cfg["source_currency_account"]
        out.append(("account with a source currency, none sent",
                    base_line(cfg, fx, accountId=fx["gl_id"][acct])))

    if cfg["tax"]:
        area, group = cfg["tax"]
        out.append(("sales tax (floatcard)",
                    base_line(cfg, fx, amount=76.83, taxAreaCode=area, taxGroupCode=group,
                              taxLiable=True, genPostingType="Purchase")))
        # Real dimension traffic: the one sales-tax connection sending classes, 2 per line.
        out.append(("2 classes + taxLiable false (1 line)",
                    base_line(cfg, fx, taxLiable=False, dimensionSetLines=dl(*classes[:2]))))
    return out


def bank_deposit_lines(cfg, fx):
    """Alternative Payments' real shape: a pile of fee lines, the linked payments they settle,
    and one bank line — all in ONE call. The batch-atomicity stress case. The dimensions on the
    linked payments are synthetic (bank deposits never send any; the deposit mapper doesn't
    produce them): they test that each line in a many-line call gets its own set. They differ
    per line, and every G/L line's set is read back (empty
    where none was sent), so a set landing on the wrong line shows. The bank line is left out:
    it takes the bank account's default dimensions (UAE 2 CHECKING has DEPARTMENT=PROD), which
    the standard API doesn't expose; the bank shapes diff those against legacy instead."""
    doc = uuid.uuid4()
    common = dict(journalTemplateName="GENERAL", journalBatchName=cfg["batch_name"],
                  documentNumber=str(doc)[:8], externalDocumentNumber=str(doc).replace("-", "")[:35],
                  comment=str(doc), postingDate=datetime.date.today().isoformat())
    lines = [{**common, "lineNumber": line_no(), "accountType": "G/L account",
              "accountNumber": cfg["gl"][0], "amount": 0.5, "description": "Payment Fee"}
             for _ in range(11)]
    dept, area, group = fx["dim"]["DEPARTMENT"], fx["dim"]["AREA"], fx["dim"]["CUSTOMERGROUP"]
    payment_dims = [dl(("AREA", area[0])), dl(("AREA", area[1])),
                    dl(("DEPARTMENT", dept[0]), ("CUSTOMERGROUP", group[0])),
                    dl(("DEPARTMENT", dept[1]), ("CUSTOMERGROUP", group[1])), []]
    lines += [{**common, "lineNumber": line_no(), "accountType": "G/L account",
               "accountNumber": cfg["gl"][1], "amount": amt, "sourceType": "Bank Account",
               "description": f"INVOICE_PAYMENT:{uuid.uuid4()}",
               **({"dimensionSetLines": d} if d else {})}
              for amt, d in zip((-234.47, -150.0, -86.51, -450.0, -137.25), payment_dims)]
    lines.append({**common, "lineNumber": line_no(), "accountType": "Bank account",
                  "accountNumber": cfg["bank"], "amount": 111.76, "description": "ALT No2123"})
    return lines


def failure_payloads(cfg, fx):
    """Payloads the block must reject outright, leaving nothing behind."""
    return [
        ("bad accountType", [base_line(cfg, fx, accountType="Nonsense Account")]),
        ("unknown custom field", [base_line(cfg, fx, notAFieldAtAll="x")]),
        ("journalBatchId can't move the line", [base_line(cfg, fx, journalBatchId=str(uuid.uuid4()))]),
        ("id can't be set", [base_line(cfg, fx, id=str(uuid.uuid4()))]),
        # OData rejects over-length values; cutting an account number could land on another account.
        ("description longer than the field", [base_line(cfg, fx, description="D" * 120)]),
        ("account number longer than the field",
         [base_line(cfg, fx, accountId=None, accountNumber=cfg["gl"][0] + "X" * 20)]),
        ("bad date formula", [base_line(cfg, fx, recurringFrequency="garbage")]),
        ("mid-batch failure rolls back",
         [base_line(cfg, fx), base_line(cfg, fx),
          base_line(cfg, fx, accountId=None, accountNumber="NOPE")]),
    ]
