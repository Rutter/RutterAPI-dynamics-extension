#!/usr/bin/env python3
"""importBankTransactions checks (FND-4598) on a declared test company (default usa).

Each run uses fresh transaction ids, so lines from earlier runs stay in the Rutter journal and
never collide. Posting the journal and resending is checked by hand in the BC UI.

Usage: bank_feed_checks.py [usa|uae]
"""
import json, os, sys, urllib.parse, uuid

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "journal-lines"))
import harness  # noqa: E402
from harness import CONFIG, Client, check_version  # noqa: E402

harness.MIN_EXTENSION_VERSION = (22, 5, 0, 62)


def check(name, ok, detail=""):
    print(f"  {'PASS' if ok else 'FAIL'}  {name}{': ' + str(detail) if detail and not ok else ''}")
    return bool(ok)


def txn(amount=100.0, **over):
    return dict({"transactionId": f"rtr-test-{uuid.uuid4()}", "date": "2026-12-01", "amount": amount,
                 "description": "Bank feed check", "payee": "Rutter Test", "memo": "memo"}, **over)


def run(key):
    cfg = CONFIG[key]
    print(f"\n{cfg['label']}")
    client = Client(cfg)
    check_version(client)
    banks = client.call("GET", urllib.parse.quote(
        f"{client.rutter}/bankAccounts?$filter=number eq '{cfg['bank']}'", safe=":/?&=$'"))["value"]
    url = f"{client.rutter}/bankAccounts({banks[0]['id']})/Microsoft.NAV.importBankTransactions"

    def send(*txns):
        return json.loads(client.call("POST", url, {"transactionsJson": json.dumps(list(txns))})["value"])

    def error(*txns):
        try:
            send(*txns)
            return None
        except RuntimeError as e:
            return str(e).replace('\\"', '"')

    ok = True
    a, b = txn(250.5), txn(-80, description="x" * 200)
    first = send(a, b)
    ok &= check("new transactions are imported", [r["duplicate"] for r in first] == [False, False], first)
    ok &= check("both land in one journal", first[0]["statementNo"] == first[1]["statementNo"], first)
    ok &= check("lines are numbered in order", first[1]["lineNo"] > first[0]["lineNo"], first)

    again = send(a, b)
    ok &= check("resent transactions are skipped", [r["duplicate"] for r in again] == [True, True], again)
    ok &= check("a duplicate returns the existing line",
                (again[0]["statementNo"], again[0]["lineNo"], again[0]["date"], again[0]["amount"], again[0]["payee"])
                == (first[0]["statementNo"], first[0]["lineNo"], "2026-12-01", 250.5, "Rutter Test"), again)

    c = txn(10)
    mixed = send(a, c)
    ok &= check("mixed batch: old skipped, new imported", [r["duplicate"] for r in mixed] == [True, False], mixed)
    ok &= check("open Rutter journal is reused", mixed[1]["statementNo"] == first[0]["statementNo"], mixed)

    d = txn(5)
    err = error(d, txn(5, date="not a date"))
    ok &= check("bad transaction fails the call", err and '"date"' in err, err)
    ok &= check("and rolls back the good one", send(d)[0]["duplicate"] is False)

    err = error(txn(transactionId="x" * 51))
    ok &= check("transactionId over 50 characters is rejected", err and "transactionId" in err, err)
    err = error(txn(amount="abc"))
    ok &= check("non-numeric amount is rejected", err and '"amount"' in err, err)
    err = error()
    ok &= check("empty list is rejected", err and "At least one" in err, err)
    return ok


if __name__ == "__main__":
    key = sys.argv[1] if len(sys.argv) > 1 else "usa"
    if key not in CONFIG:
        sys.exit(f"usage: bank_feed_checks.py [{'|'.join(CONFIG)}]")
    passed = run(key)
    print("\n" + "=" * 70)
    print(f"{CONFIG[key]['label']}: {'PASS' if passed else 'FAIL'}")
    sys.exit(0 if passed else 1)
