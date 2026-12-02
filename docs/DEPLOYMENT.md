# Deployment guide and free-hosting assessment

| | |
|---|---|
| Status | Draft. **Nothing described here has been deployed.** No hosting account was created, no credentials were entered anywhere, and no production database exists. |
| Written | 2026-12-03 |
| Research method | Web searches against each provider's own pages and documentation. Where a provider's pages disagreed with each other, or only marketing and community posts were found, this document says so. **Free tiers change often: re-check every limit on the linked page before relying on it.** |

## 1. Bottom line

**A zero-cost, always-on, persistent-MySQL deployment is not available in a form I can recommend without caveats.** Every free option trades one of: sleeping when idle, a short expiry, a monthly cap, a credit card on file, or manual server administration.

The **closest viable zero-cost combination** is:

| Part | Choice | Why |
|---|---|---|
| API + Flutter web app (one origin) | **Render** free *web service* (Docker) | Runs a container (so Laravel/PHP works), gives HTTPS on a `*.onrender.com` host, no card is mentioned for the free web service. |
| Database | **TiDB Cloud Starter** (MySQL-compatible) | Persistent, free usage quota, no expiry stated, MySQL wire protocol. |
| Mobile apps | Same API over HTTPS (token mode) | No hosting needed. |

Known costs of that choice, all of them real:

1. **Cold starts.** A free Render web service spins down after 15 minutes without traffic and takes about a minute to wake ([Render](https://render.com/articles/platforms-with-a-real-free-tier-for-developers-in-2026)). The first request after a pause is slow.
2. **A monthly hour cap.** 750 free instance hours per workspace per month; when they run out the free service stays suspended until the next month (same source).
3. **TiDB is MySQL-*compatible*, not MySQL.** The migrations use `utf8mb4_0900_ai_ci`; TiDB honours that collation from v7.4 ([TiDB docs](https://docs.pingcap.com/tidb/stable/character-set-and-collation/)), but **the project's migrations and the ~650-test suite have not been run against TiDB**. This must be verified (section 7) before real data is trusted to it.
4. **Free-tier limits can stop the database.** TiDB's free quota is 5 GiB row storage and 50 million Request Units per instance; the docs describe exceeding it as throttling or restricting new connections ([TiDB limits](https://docs.pingcap.com/tidbcloud/serverless-limitations/)).
5. **No SLA, no backups guaranteed.** Treat it as a demo or review environment, not production for a business.

If always-on matters more than zero effort, the **Oracle Cloud Always Free** route (section 3, option B) is the only free option that is genuinely always-on with a real MySQL service, at the price of a payment card for verification, possible capacity shortages, and self-managed servers.

## 2. Comparison

"Free" below means **permanently free tier**, not a trial or credit, unless marked.

| Provider | Service | Free limits | Limitations | Fits this project? | Official source |
|---|---|---|---|---|---|
| **Render** | Web service (Docker) | 750 instance-hours/month per workspace. 512 MB RAM (one source) | Sleeps after 15 min idle (~1 min wake); may restart at any time; suspended when hours run out | **Yes** (API + web app) | [Free-tier overview](https://render.com/articles/platforms-with-a-real-free-tier-for-developers-in-2026), [Laravel + Docker guide](https://render.com/docs/deploy-php-laravel-docker) |
| **Render** | Postgres | 1 GB | **Expires 30 days after creation** (+14 days grace). PostgreSQL, not MySQL | No (expiry; the schema is MySQL-specific) | same overview |
| **TiDB Cloud Starter** | MySQL-compatible database | Per instance: 5 GiB row storage, 5 GiB columnar, 50M Request Units; up to 5 free instances per organisation; 400 connections | Not MySQL; throttles or blocks connections at the quota; free tier details differ between TiDB pages | **Yes** (database) | [Plans](https://docs.pingcap.com/tidbcloud/select-cluster-tier), [Limits](https://docs.pingcap.com/tidbcloud/serverless-limitations/) |
| **Aiven** | MySQL | Free MySQL tier **retired**: no new free services after 6 Nov 2026; existing ones powered off and deleted on 21 Dec 2026 | Cheapest paid: Developer $5/month | **No** | [Aiven notice](https://aiven.io/free-mysql-database) |
| **Oracle Cloud** | Always Free: Ampere A1 VM + MySQL HeatWave | Compute equal to 2 OCPUs/12 GB (one or split); one HeatWave DB system with 50 GB storage + 50 GB backup | Needs a payment card to sign up; idle instances can be reclaimed (<20% CPU, network and memory over 7 days); regional capacity; you administer the OS, web server, TLS and updates | **Yes, but high effort** (option B) | [Always Free resources](https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm) |
| **Cloudflare Pages** | Static hosting | Unlimited requests and bandwidth for static sites (their blog); fair-use terms apply | Static only (no PHP). A `*.pages.dev` site is a different site from the API: cross-site cookies (section 4) | Only for the Flutter build, with caveats | [Cloudflare blog](https://blog.cloudflare.com/big-ideas-on-pages/) |
| **Railway** | App hosting | One-time $5 trial credit (30 days); a "Free" plan with $1/month usage whose services sleep; Hobby is $5/month | Docs and community threads disagree on what happens when the trial ends | No (trial/near-zero credit) | [Free plan](https://docs.railway.com/pricing/free-plan), [Plans](https://docs.railway.com/pricing/plans) |
| **Fly.io** | Machines | $1 one-time credit (7 days) without a card; $5/month of usage once a card is added, then pay-as-you-go automatically | Pricing pages contradict each other about whether a free tier exists | No (credits, and a card moves you to pay-as-you-go) | [Free plan](https://docs.fly.io/about/free-plan), [Free trial](https://fly.io/docs/about/free-trial/) |
| **Koyeb** | Web service | One free instance: 512 MB RAM, 0.1 vCPU, 2 GB disk; scales to zero after 1 hour idle | No persistent volumes; free database is PostgreSQL, not MySQL | No (no MySQL, 0.1 vCPU) | [Instances](https://www.koyeb.com/docs/reference/instances) |
| **Google Cloud Run** | Containers | Free per month: 2M requests, 180,000 vCPU-seconds, 360,000 GB-seconds (request-based billing), per billing account | Needs a billing account (card); a database is not included | Possible, not free of a card | [Pricing](https://cloud.google.com/run/pricing) |
| **Vercel** | Hobby | Personal, **non-commercial** use only; limits on deployments/functions; site paused when over | PHP is not a first-party runtime (a community runtime existed); no MySQL | No | [Limits](https://vercel.com/docs/limits), [Terms](https://vercel.com/legal/terms) |
| **Netlify** | Free plan | 300 credits/month, hard cap; projects pause when credits run out | No PHP runtime; static/serverless only | Static Flutter build only | [Credit plans](https://docs.netlify.com/manage/accounts-and-billing/billing/billing-for-credit-based-plans/credit-based-pricing-plans/) |
| **InfinityFree** | Shared PHP hosting | 5 GB disk, MySQL databases, free SSL, custom domains | **No SSH, no `php artisan`, no cron, no symlinks**; strict CPU/inode limits; no way to run this project's migrations or its scheduled token pruning | No | [InfinityFree guide](https://forum.infinityfree.com/t/how-to-install-a-laravel-site-on-infinityfree/118578) |

SQLite is **not** recommended as the production database: the application relies on MySQL behaviour (collation-based case/accent-insensitive search and uniqueness, `utf8mb4_0900_ai_ci`), and a container's filesystem is ephemeral on every host above, so SQLite data would be lost on each restart or redeploy.

## 3. Recommended architectures

### Option A: Render + TiDB, one origin (lowest cost, cold starts)

```text
Browser / mobile app
        │ HTTPS
        ▼
Render free web service (Docker, one container)
  ├─ /                → Flutter web build (index.html, assets)   [WEB_APP_PATH]
  ├─ /api/v1/*        → Laravel API
  ├─ /api/documentation, /api/openapi.json → Swagger UI
  └─ /up              → health check
        │ TLS (MYSQL_ATTR_SSL_CA)
        ▼
TiDB Cloud Starter (MySQL-compatible, persistent)
```

Why **one origin**: the web client authenticates with an HttpOnly session cookie plus CSRF ([SECURITY_DESIGN §2](SECURITY_DESIGN.md)). That design assumes the app and API share a registrable domain. Free hosts hand out sub-domains of shared domains (`*.onrender.com`, `*.pages.dev`), which browsers are expected to treat as different sites from each other (they are shared-suffix domains), so a static site on one host and an API on another would need cross-site cookies. Browsers are restricting third-party cookies, so that setup is fragile. Serving the Flutter build from Laravel makes the cookie first-party, needs no CORS, and removes a whole class of failures. (This reasoning is mine; the Public Suffix List status of those domains was not re-checked in this assessment.)

### Option B: Oracle Cloud Always Free VM + HeatWave (always-on, high effort)

A single Ampere A1 VM running the same container (or Nginx + PHP-FPM) and a HeatWave MySQL DB system, both inside Oracle's free allowance. Pros: always on, real MySQL, no sleep. Cons: card verification, possible capacity shortage, reclaim of idle instances, you maintain the OS, TLS certificates (for example Caddy or Let's Encrypt) and patches. Use the same environment variables as section 5.

### Options not recommended

Render's free Postgres (expires in 30 days, wrong database), Aiven (free MySQL retired), InfinityFree (no `artisan`/cron), Vercel/Netlify/Cloudflare for the API (no PHP), Railway/Fly (credits, not a free tier).

## 4. Security configuration for a hosted deployment

| Concern | Setting | Notes |
|---|---|---|
| HTTPS only | Use the host's HTTPS URL for `APP_URL`, `SANCTUM_STATEFUL_DOMAINS` and the Flutter `API_BASE_URL`. | The Flutter **release** build refuses an `http` API URL by design; do not weaken it. |
| Secure cookies | `SESSION_SECURE_COOKIE=true`, `SESSION_SAME_SITE=lax`, `SESSION_DOMAIN=` (empty = host-only) | HttpOnly is always on. |
| Sanctum | `SANCTUM_STATEFUL_DOMAINS=<your-app-host>` (host only, with `:port` if non-standard) | Requests from this origin use the session; others use tokens. |
| CORS | `CORS_ALLOWED_ORIGINS=` **empty** for the single-origin setup | Only set it if the web app is hosted on another origin. |
| Reverse proxy | `TRUSTED_PROXIES=*` (or the proxy addresses) as a **real environment variable** | Without it the login throttle sees the proxy's IP for everyone, and HTTPS is not detected. |
| Debug | `APP_DEBUG=false`, `APP_ENV=production` | |
| Secrets | Set them in the host's secret manager. Never commit them. | Render: secret environment variables or Secret Files (`/etc/secrets/`), see [Render docs](https://render.com/docs/configure-environment-variables). Keep secret-file names in `.dockerignore`. |
| Public documentation | Leave `API_DOCS_ENABLED=true` (the spec has no secrets) or set it `false` to return 404. | |

## 5. Backend production environment checklist

The complete annotated template is [`backend/.env.production.example`](../backend/.env.production.example). Checklist (all values are placeholders):

- [ ] `APP_KEY` generated once with `php artisan key:generate --show`, stored only in the host's secret manager
- [ ] `APP_ENV=production`, `APP_DEBUG=false`, `APP_URL=https://<your-app-host>`
- [ ] `BUSINESS_TIMEZONE=Asia/Kolkata`
- [ ] `DB_CONNECTION=mysql`, `DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD` (from the database provider)
- [ ] `DB_COLLATION=utf8mb4_0900_ai_ci`, `DB_TIMEZONE=+00:00`
- [ ] `MYSQL_ATTR_SSL_CA=/etc/ssl/certs/ca-certificates.crt` (managed databases require TLS)
- [ ] `SESSION_DRIVER=database`, `SESSION_SECURE_COOKIE=true`, `SESSION_SAME_SITE=lax`, `SESSION_DOMAIN` empty
- [ ] `SANCTUM_STATEFUL_DOMAINS=<your-app-host>`, `CORS_ALLOWED_ORIGINS` empty (single origin)
- [ ] `TRUSTED_PROXIES=*` (real environment variable)
- [ ] `CACHE_STORE=database`, `QUEUE_CONNECTION=sync`
- [ ] `WEB_APP_PATH=/var/www/html/web-app` (serves the Flutter build)
- [ ] `LOG_CHANNEL=stderr`, `LOG_LEVEL=warning`
- [ ] Administrator provisioning variables set **only** for the one-time seed, then removed (section 7)

## 6. Frontend production configuration

1. Copy `frontend/config/prod.example.json` to `frontend/config/prod.json`. It is git-ignored; do not commit it.
2. Set the two values:

   ```json
   { "APP_ENV": "prod", "API_BASE_URL": "https://<your-app-host>/api/v1" }
   ```
3. Build the web app. With the single-origin architecture the build is produced **inside the Docker image** (`deploy/Dockerfile`); to build it yourself:

   ```bash
   cd frontend
   flutter build web --release --dart-define-from-file=config/prod.json
   ```
4. Mobile builds use the same file (`flutter build apk/ipa --release --dart-define-from-file=config/prod.json`). **Android and iOS builds were not performed or verified in this assessment.**
5. If the URL is missing or not `https`, the release app shows a configuration error screen instead of starting. That is intended.

## 7. Database setup (requires your approval)

**Nothing below was run.** Creating a production database, running migrations and seeding are changes you must approve and perform (or explicitly delegate).

1. **Create the database** with the provider (for TiDB Cloud Starter: a new Starter instance; note host, port, user, password, and download nothing secret into the repository).
2. **Test compatibility first** (TiDB only): point a *throw-away* environment at the new instance and run the migrations and the application's database tests against it. Specifically check `utf8mb4_0900_ai_ci` columns, the case/accent-insensitive search, the unique constraints and the `joining_date` cutoff query. Do not use real data until this passes.
3. **Create the schema.** From a machine that can reach the database, with the production variables exported (do not use the development database's credentials):

   ```bash
   cd backend
   php artisan migrate --force        # additive: creates users, sessions, cache, tokens, departments, employees
   ```

   The repository's safety guard refuses `migrate:fresh`, `migrate:refresh`, `migrate:reset`, `migrate:rollback` and `db:wipe` outside the testing schema, so the schema cannot be dropped by accident.
4. **Provision the administrator** (the only way an account is created; there is no registration endpoint):

   ```bash
   export SEED_ADMIN_NAME="<administrator-name>"
   export SEED_ADMIN_EMAIL="<administrator-email>"
   export SEED_ADMIN_PASSWORD="<at-least-12-characters-no-common-words>"
   php artisan db:seed --class=AdminUserSeeder --force
   unset SEED_ADMIN_PASSWORD
   ```

   Do **not** run the full `db:seed` on a production database: it also inserts demo departments and employees. Remove the `SEED_*` variables from the host afterwards.
5. The token-pruning schedule (`sanctum:prune-expired`) needs a scheduler. On a host without cron, run `php artisan schedule:run` from the host's cron feature, or accept that expired tokens are only cleaned up when you run the prune command by hand (expired tokens are rejected either way).

## 8. Build and deploy

The Docker image (`deploy/Dockerfile`, **an untested template**: Docker was not available when it was written) has three stages: Flutter web build, Composer install (no dev dependencies), and a PHP 8.4 + Apache runtime. The entrypoint caches config and routes and **never** runs migrations or seeders.

```bash
# from the repository root
docker build -f deploy/Dockerfile \
  --secret id=prodconfig,src=frontend/config/prod.json \
  -t zylu-ems .
docker run --rm -p 8080:80 --env-file <your-local-prod-test.env> zylu-ems
```

Render: `deploy/render.yaml` is a Blueprint template (secrets are `sync: false`, so you enter them in the dashboard). Because the Dockerfile needs `prod.json` at build time, give Render the file as a **Secret File** and adapt the Dockerfile's `--mount=type=secret` source to `/etc/secrets/prod.json`, as described in [Render's secrets-with-Docker page](https://docs.render.com/docker-secrets). Create the service **manually in the Render dashboard**; this assessment did not create any account or resource.

## 9. Health checks

| Check | Expected |
|---|---|
| `GET https://<host>/up` | `200` |
| `GET https://<host>/api/openapi.json` | `200`, valid OpenAPI document |
| `GET https://<host>/api/documentation` | Swagger UI |
| `GET https://<host>/api/v1/auth/me` (no credentials) | `401` with `{"code":"UNAUTHENTICATED"}` |
| `GET https://<host>/` and `https://<host>/employees/5` | Flutter app shell (deep links work) |
| Sign in through the web app | Cookie `…-session` is `HttpOnly; Secure; SameSite=Lax`; no token in the login response |
| `GET https://<host>/dashboard` after sign-in and a refresh | Still signed in |

On Render set the service's health-check path to `/up`.

## 10. Backups and restore

Free tiers give **no guaranteed backups**. Take your own logical backups:

```bash
# backup (run from a trusted machine; the password comes from the environment, not the command line)
MYSQL_PWD="$DB_PASSWORD" mysqldump --single-transaction --ssl-mode=VERIFY_IDENTITY \
  -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USERNAME" "$DB_DATABASE" > zylu-ems-$(date +%F).sql

# restore into an EMPTY database you have created for the purpose
MYSQL_PWD="$DB_PASSWORD" mysql --ssl-mode=VERIFY_IDENTITY \
  -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USERNAME" "$DB_DATABASE" < zylu-ems-YYYY-MM-DD.sql
```

Store dumps somewhere private and encrypted: they contain personal data and the administrator's password hash. Restore a dump into a scratch database at least once to prove it works. (`--ssl-mode=VERIFY_IDENTITY` may need `--ssl-ca` on some systems; mysqldump flags were not tested against a hosted database in this assessment.)

## 11. Rollback

- **Application:** redeploy the previous image or commit. On Render, use the service's *Deploys* list to roll back to an earlier deploy. Keep `autoDeploy: false` so production only changes when you decide.
- **Database:** migrations in this project are additive and the guard blocks `migrate:rollback` outside testing. To go back, **restore the pre-deployment dump** (section 10) into a fresh database and repoint `DB_*`. Take a dump before every deployment that includes a migration.
- **A bad release that already ran a migration:** restore the dump, redeploy the previous version, then fix forward.

## 12. What was and was not verified

| Item | Status |
|---|---|
| Provider facts in section 2 | Gathered from provider pages and documentation via web search on 2026-12-03; several sources were marketing pages, community posts or contradicted other pages. **Re-verify before use.** |
| Single-origin serving of the Flutter build by Laravel | **Implemented and tested** (`WebAppTest`: shell for deep links, assets, traversal, API paths untouched) and the Flutter app was exercised in Chrome against the API on a different local port. It was **not** run behind a real HTTPS host. |
| `TRUSTED_PROXIES` | Implemented and unit-tested. |
| Dockerfile, entrypoint, `render.yaml` | **Untested templates.** Docker is not installed on the development machine. |
| TiDB compatibility with the migrations and tests | **Not tested.** No TiDB account exists. |
| Any deployment, account, domain or credential | **None created.** |
| Android / iOS | Not built, not run. |
