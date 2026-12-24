#!/bin/sh
# מריץ את כל הבדיקות, כל אחת מול מסד חדש
node db.test.mjs || exit 1
for t in app_test events_test plan_test quotes_test money_test; do node shim.mjs >/tmp/shim.log 2>&1 & P=$!; sleep 4; echo "== $t"; timeout 240 python3 $t.py; kill $P; done
