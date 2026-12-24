# ETL ניהול ציוד

אפליקציית ווב לניהול ציוד ואירועים של ETL productions.

- `public/`: האפליקציה. אין שלב בנייה.
- `supabase/migrations/`: מסד הנתונים, כבר מותקן בפרויקט `etl-demo`.
- `tests/`: בדיקות שרצות מול Postgres מקומי (`cd tests && npm i && node db.test.mjs`; בדיקת המסכים: `node shim.mjs` ואז `python3 app_test.py`).
- כל דחיפה ל-`main` עולה אוטומטית דרך Cloudflare Workers Builds, לפי `wrangler.jsonc`.
