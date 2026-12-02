---
name: journal-line-parity
description: Run the journal-line parity suites against both sandbox companies to verify the CreateLines and UpdateLines AL blocks behave exactly like the endpoints they replace. MANDATORY after any change to CreateLines, UpdateLines or the field logic they share in the RTR Journal Line Mgt codeunit. Use when testing or verifying either block, after building and installing a new AccountLink version, or when asked whether a journal-line change is safe to ship. DeleteLines and PostLines have no suite yet.
argument-hint: "[usa|uae|both]"
allowed-tools: Bash(python3 testing/journal-lines/*) Bash(testing/journal-lines/run_all.sh *) Bash(yarn dev:web) Bash(ps *) Read Glob Grep
---

# Journal-line parity suite

Creates every payload twice in the same journal batch — once the way the backend does it
today (POST `workflowGenJournalLines`, then the bank / VAT-posting-group / tax-amount
PATCHes), once through the AL action — reads both lines back off page 6407 and compares
**all 174 fields**, plus each line's `dimensionSetLines` as `(code, valueCode)` pairs. A difference is either a deliberate fix or a regression; there is no
third option.

On FND-3323 it caught five real bugs that code review did not, two of which appeared on only
one of the two companies.

## Caveat: this measures against a moving target

The "old way" half is a **hand-written replica** of rutter-backend's
`src/platformization/platforms/dynamics_365/strategies/createJournalLines.ts` as it stands
*before* the swap to the AL block. It is not that code, it mirrors it. Two consequences:

- **If that file's POST/PATCH sequence changes, the replica drifts** and the comparison
  quietly stops meaning anything while still reporting green. Re-read `legacy_create` against
  the real strategy whenever the backend side moves.
- **Once the swap rolls out (FND-3325 onward) the legacy path stops being production**, and
  A/B against it is measuring against a fossil. The suite is at its most useful right now,
  while both paths are live and the AL block is new. After the swap, convert it to golden
  snapshots — record the fields per shape once and assert against them — so it survives as a
  plain regression test instead of quietly rotting.

## The rule

**Any change to `CreateLines`, `UpdateLines`, or the procedures they call in
`src/codeunits/JournalLineManagement.al` requires a full green run of both suites on both
companies before the build ships.** Not a subset, not one company. The two blocks share
`ApplyLineFields`, so a change made for one can break the other. If you changed it and have
not run both, the change is not verified.

## The declared test connections

`CONFIG` in `harness.py` is the allowlist. These are the connections currently declared:

| Key | Company | Environment | Company id | Rutter item |
|---|---|---|---|---|
| `usa` | CRONUS USA, Inc. | `Production` | `2887748d-9c8e-ee11-be3f-6045bde9b4bf` | `1912f593-6087-4c8d-aaf0-3615cbdd414e` |
| `uae` | CRONUS UAE 2 | `taxes_test` | `af651e34-b68a-f111-8072-6045bd7a8d46` | **varies per machine — see below** |

**The UAE item id is not the same for everyone.** That connection was made by logging in on
one person's machine, so the item row lives in *their* local dev DB. On another machine that
id does not exist and the token mint will fail. To get your own, either connect CRONUS UAE 2
through Rutter Link locally, or take the item id from prod if a connection to that company
already exists there. Then record it in `CLAUDE.local.md` at the repo root:

```markdown
uae item: <item-id>
```

The harness reads it from there (or from `RUTTER_ITEM_ID`) and prints instructions if it is
missing. The company id above does not vary — that is the Business Central company, which is
the same for everyone; only the Rutter connection to it is local.

**Run against declared connections only. Never a customer connection.** The suite writes
journal lines into a live Business Central company; on a customer's tenant that is their
data, not test data. Anything not in `CONFIG` is assumed to be a customer connection.

Adding an entry to `CONFIG` is the act of declaring a connection safe to write to — do it
only for a company we own, and confirm with the user before adding one. Company names are
not evidence: several customer realms carry CRONUS-style demo names.

**Both companies, every time.** They are not redundant: `taxGroupCode` diverged only on USA,
`vatCalculationType` only on the VAT company, and a bank account carrying a currency (USA's
`B010`) rejects lines that one without a currency accepts.

## Before running

1. **The build under test must be installed on both environments.** The suite checks the
   installed version and refuses to run below `MIN_EXTENSION_VERSION` in `harness.py`
   (bump it when a new block ships). It cannot tell you whether *your*
   build is the one installed, only that something recent enough is. Installing is manual: build in
   VS Code, upload through Extension Management on each environment.
2. **rutter-backend's dev server must be running**, so the suite can mint its own BC tokens
   from `/admin-ops/blessed-postman-platform-setup/<item_id>`. BC tokens expire after about
   an hour, so this is the difference between running the suite and hand-refreshing tokens.

   The path to that repo is not hardcoded anywhere. If you do not already know it, **ask the
   user, then record it in `CLAUDE.local.md` at the root of this repo** so the next session
   does not ask again:

   ```markdown
   # Local paths
   rutter-backend: /path/to/rutter-backend
   ```

   Then:
   ```bash
   cd <rutter-backend> && yarn dev:web        # wait for http://localhost:$PORT/health
   ```
   Stop the server afterwards if you started it. There is **no token fallback** — a BC token
   lasts about an hour, so a saved one is a stale one. Without the server the suite exits and
   tells you to start it. If it listens on a non-default port, pass `PORT=<port>`.

## Run

```bash
testing/journal-lines/run_all.sh <log dir>             # every suite, both companies
python3 testing/journal-lines/parity.py usa            # CreateLines, one company
python3 testing/journal-lines/update_parity.py usa     # UpdateLines, one company
python3 testing/journal-lines/replace_checks.py usa    # ReplaceLines, one company
python3 testing/journal-lines/dim_checks.py usa        # dimensions, one company
```

`run_all.sh` runs the two companies in parallel and the suites one after the other (they
share a batch), writing `update_`, `create_` and `replace_<company>.log`. Cases run on 4
threads (`WORKERS` in `harness.py`; keep it low, BC Online throttles concurrent requests per
user). It exits non-zero unless every suite passes. Run it in the background and read the
logs rather than blocking.

The UpdateLines suite ends with a **sweep**: each page 6407 field sent back with the value the
line already holds, through both paths. PATCH leaves the line alone, so `updateLines` must too.

## The UpdateLines suite

Each case creates two identical lines with `createLines`, updates one the way
`updateTopLevelJournalLine` in rutter-backend's `strategies/updateJournalLines.ts` does (one
PATCH, or with a type change: the other fields first, then the account numbers with the
currency fields resent) and the other through `updateLines`, then compares the two. The same
drift caveat as above applies to that replica, `legacy_update`.

- **Shapes are not harvested.** Dynamics had no PATCH /expenses or /journal_entries traffic to
  sample (checked 2026-10-28: zero in `production_logged_requests`, zero `updateJournalLines`
  logs in 90 days of Datadog). The updates are what the expense update mapper can send for the
  top-level line; the starting lines follow the real expense creates. See `update_shapes.py`.
- **BC rules** compare single PATCHes against `updateLines`: read-only controls, system
  fields, `journalBatchId`, `lineNumber` renames, and moving a line to another batch (the
  first other batch on the company; the move cases are skipped if there is none).
- **Known gap**, reported as `PASS … (known gap …)`: page-only controls such as `rtrTestVar`,
  in the rules and in the sweep.
  BC accepts them through a page trigger; AL cannot run one, so `updateLines` refuses them.
- **Cleanup** uses one `deleteLines` call for the lines still in the batch, then deletes the
  moved ones by id over OData, since they have left the batch `deleteLines` is bound to.

## Reading the output

| Line | Meaning | Action |
|---|---|---|
| `PASS  <shape>` | identical across all 174 fields | none |
| `PASS  <shape>  (known: …)` | only accepted differences | none — see below |
| `DIFF  <shape>` | unexpected field difference | **a finding.** Diagnose before shipping |
| `ERROR <shape>` | one of the two paths threw | read the BC message; usually a real rejection |
| `FAIL  <failure case>` | a payload that must be rejected was accepted, or left rows behind | **a finding** — the transaction guarantee is broken |

The run ends with a `PASS`/`FAIL` per company and exits non-zero on any failure.

## Accepted differences — do not "fix" these

`ACCEPTED` in `shapes.py` lists fields allowed to differ per shape. All but one entry are shapes with a
G/L balancing account (`bal account pair`, the two `bal posting groups, VAT before Gen` shapes and
the default-dimension shapes with a G/L bal account), and they share one cause:

- **`description`** — the old path overwrites it with the balancing account's name; the AL
  block keeps what the caller sent. Page 6407 applies `accountId` near the end, so the old
  path's `Account No.` is still blank when the bal account validates, and BC's
  `ReplaceDescription()` only overwrites in that state. Reproducing it means reintroducing
  the mismatched in-between state the block exists to remove.
- **`balanceLcy`** — same cause; a display-only running balance that is never posted.

One entry has a different cause: `account with default dimension by number, conflicting
DEPARTMENT sent` (UAE 2 only) accepts `dimensionSetId`, `dimensionSetLines` and
`shortcutDimension1Code`. The account's default gives the line `DEPARTMENT=ADM`; BC rejects the
legacy POST of a second `DEPARTMENT` with "The dimension set line already exists" and the
backend swallows it, so the customer's value is silently lost. `createLines` applies the sent
value instead. That is the FND-3324 merge rule (sent code wins), a deliberate fix, accepted in
FND-4180.

Add an entry only with the reason written down. An unexplained entry is a hidden regression.

## Dimension shapes

Harvested with the query under "Extending it", 30 days to 2026-12-02: 2,184 requests from 51
connections, 191 with dimensions, from 6. Only line 0 (the G/L line) ever carries them, never a
bank line. None combine them with `RTRVATAmountAPI` or a currency. Customer dimension codes are
retargeted to `DEPARTMENT`, `AREA`, `CUSTOMERGROUP`, `BUSINESSGROUP` (`DIMENSION_VALUES`).

| Shape | Companies | Source |
|---|---|---|
| `N class(es) + VAT prod group`, N = 1..4 | UAE 2 | real: 19 / 15 / 32 / 57 lines |
| `1 class + gen and VAT posting groups` | UAE 2 | real: 67 lines, `genPostingType=Purchase` + gen bus + VAT bus/prod |
| `2 classes + taxLiable false` | USA | real: 1 line, the one sales-tax connection sending classes |
| `account with default dimension by number, another code sent` | UAE 2 | synthetic: `DEPARTMENT=ADM` default merged with a sent `AREA` |
| `account with default dimension by number, conflicting DEPARTMENT sent` | UAE 2 | synthetic: sent `DEPARTMENT` against the default `ADM` (accepted, see above) |
| `account with default dimension by id, DEPARTMENT sent` | UAE 2 | synthetic: no default by id on either path |
| bank deposit batch | both | synthetic: deposits never send dimensions; checks each line of a many-line call gets its own set (every G/L line exact, bank line skipped) |

Synthetic shapes test FND-3324's merge rule and line placement; no observed traffic sends them.

## Traps

- **BC tokens last about an hour.** `Client.call` mints a fresh one on a 401 and retries once.
- **A crashed run leaves lines behind** — cleanup is the last step. Before re-running, list
  the batch and delete them, or the failure-case row counts are meaningless:
  ```bash
  # list, then feed the ids to Microsoft.NAV.deleteLines on the same journalBatchActions id
  GET {odata}/workflowGenJournalLines?$filter=journalBatchName eq 'DEFAULT' and journalTemplateName eq 'GENERAL'
  ```
- **One run per company at a time.** Failure cases diff the batch's line ids before and after
  each call, so a second run writing to the same batch shows up as leftovers, and its cleanup
  deletes the other run's lines. That is why failure cases stay sequential and run after the
  threaded sections, and why `run_all.sh` never runs two suites on one company at once.
- **`resolve()` needs the dimension values in `DIMENSION_VALUES`** (`harness.py`): two of each
  of `DEPARTMENT`, `AREA`, `CUSTOMERGROUP`. Both CRONUS companies have them. A company without
  them stops the CreateLines suite and `dim_checks.py` at setup with the missing values named;
  adjust `DIMENSION_VALUES` to values that company has (postable, not totals) before adding it.
- **Every dimension shape also checks the AL line holds what was sent**, so a shape where both
  paths silently drop a dimension still fails. The bank deposit batch checks every G/L line's
  set, including the lines sent none, which must stay empty. It skips the bank line: bank
  accounts carry their own default dimensions (UAE 2 `CHECKING` has `DEPARTMENT=PROD`) and the
  standard API has no `defaultDimensions` on `bankAccounts` to read them from.
- **`pkill -f "yarn dev:web"` leaves the `ts-node src/index.ts` child holding the port.** Kill
  that pid too, and confirm with `curl localhost:$PORT/health`. Stopping the server is not in
  this skill's allowed tools — ask before killing processes.

## Extending it

- **New shapes** come from real traffic, never invention. The Datadog query:
  ```
  env:production "Creating dimensionSetLines for journalLines"
  extra_fields: ["journalLinesRequest"]
  ```
  That attribute holds the complete request body the backend sent. Retarget it to the sandbox
  accounts and add it to `shapes()` with a comment naming its source.
- **A new operation** (ReplaceLines only composes the others, so `replace_checks.py` tests
  the composition, not fields) is a sibling of `parity.py` and `update_parity.py`
  importing `harness`: supply its own "old way" / "new way" pair and its own shapes file.
  The CreateLines suite compares the `dimensionSetLines` sub-collection too (FND-4180): the
  legacy half POSTs each dimension to the standard API's `journals(<batch>)/journalLines(<id>)/dimensionSetLines`
  after the bank PATCH, as `setJournalLinesDimensions` does, and like the backend it logs a
  failed POST (`note  <shape>: legacy dimension … skipped`) and carries on. Dimension values
  come from `DIMENSION_VALUES` in `harness.py`, checked against the company by `resolve()`.
  The UpdateLines suite does not compare dimensions; `dim_checks.py` covers them on every block,
  including rollback and validation, which is why the CreateLines failure cases have none. It posts one balanced pair per company to check the G/L entries, so each
  run leaves two small posted entries (document `DIM…`) in the sandbox ledger.
- **When the swaps roll out** the legacy OData path stops being production, and A/B against it
  stops meaning much. At that point record the fields per shape once and assert against the
  snapshot instead, keeping the suite alive as a plain regression test.

## What this is not

Not CI, and not a unit test. It needs a live tenant and real credentials. AL test apps are no
help either — they need BC Docker symbols that only exist on Windows CI runners. This is a
hand-run pre-deploy gate: build → install on both environments → run the suite.
