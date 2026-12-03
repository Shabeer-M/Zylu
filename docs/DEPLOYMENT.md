# Deployment guide and free-hosting assessment

| | |
|---|---|
| Status | Draft. **Nothing described here has been deployed.** No hosting account was created, no credentials were entered anywhere, and no production database exists. The Docker image **has been built and smoke-tested in GitHub Actions** (section 8.1); that is CI validation, not a deployment. Hosting, database and production configuration remain **unverified** (section 12). |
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
| Reverse proxy | `TRUSTED_PROXIES=private` as a **real environment variable** (see 4.1) | Without it the login throttle sees the proxy's IP for everyone, and HTTPS is not detected. `*` is not recommended. |
| Debug | `APP_DEBUG=false`, `APP_ENV=production` | |
| Secrets | Set them in the host's secret manager. Never commit them. | Render: secret environment variables or Secret Files (`/etc/secrets/`), see [Render docs](https://render.com/docs/configure-environment-variables). Keep secret-file names in `.dockerignore`. |
| Public documentation | Leave `API_DOCS_ENABLED=true` (the spec has no secrets) or set it `false` to return 404. | With the single-origin setup Swagger UI is on a stateful origin, so its bearer-token *Try it out* is refused by design; see [API_DOCUMENTATION.md](API_DOCUMENTATION.md#trying-requests-try-it-out-what-works-where). |

### 4.1 Trusted proxies and the login throttle

The failed-login limit is **per email + client IP** (5 failures a minute). Behind a managed host's proxy the application only sees the proxy as its TCP peer; the real client is in `X-Forwarded-For`. `TRUSTED_PROXIES` says which peers may set that header:

| Value | Meaning | Use |
|---|---|---|
| *(empty)* | Nobody: forwarded headers are ignored | Local development |
| `private` | Only private-network peers (loopback, `10/8`, `172.16/12`, `192.168/16`, ...) | **Recommended behind a host's proxy** |
| `REMOTE_ADDR` | The one connected peer | Only if nothing else can reach the container |
| `10.1.0.0/16,...` | Explicit addresses or CIDR ranges from the host's documentation | When the host publishes its proxy ranges |
| `*` | Every peer | Avoid |

Why not `*`: anyone who can reach the container directly could send their own `X-Forwarded-For` and pick any IP, sidestepping the throttle. With `private`, a request from a public address is not a proxy and its forwarded headers are ignored; behind a trusted proxy the application reads the right-most address the proxy appended, so a client cannot dodge the limit by prepending fake addresses. Tests prove this (`TrustedProxiesTest`, `LoginThrottleBehindProxyTest`): one client's failures do not lock out another, a forged leftmost `X-Forwarded-For` does not evade the limit, and a direct public peer cannot choose its IP.

**What was not verified: Render's actual network path.** I could not find Render's own documentation of the proxy address your container sees, and the sources I found disagree on which forwarded header to trust (one Render article says the leftmost `X-Forwarded-For` entry is spoofable behind Cloudflare and recommends `CF-Connecting-IP`). `private` assumes Render's proxy connects from a private address. **After the first deployment, check it:** make one failed login and read the log line `Login failed.`; its `ip` must be your own public address. If it shows an internal address or an edge address shared by many users, the throttle still limits each email (it does not weaken), but it is less granular; widen `TRUSTED_PROXIES` to the host's documented range instead of switching to `*`.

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
- [ ] `TRUSTED_PROXIES=private` (real environment variable; see section 4.1)
- [ ] `CACHE_STORE=database`, `QUEUE_CONNECTION=sync`
- [ ] `WEB_APP_PATH=/var/www/html/web-app` (serves the Flutter build)
- [ ] `LOG_CHANNEL=stderr`, `LOG_LEVEL=warning`
- [ ] Administrator provisioning variables set **only** for the one-time seed, then removed (section 7)

## 6. Frontend production configuration

The web app learns the API's address at **build time**. For the single-origin architecture that is `https://<your-app-host>/api/v1`.

* This value is **not a secret**: it is compiled into a public web app. It is passed to the Docker build as the build argument `API_BASE_URL`, which the Dockerfile validates (it must be an `https://` URL without spaces or quotes) and turns into the app's `config/prod.json` inside the build. The app validates it again when it starts, and a release build refuses a non-`https` URL with a configuration screen.
* **No secret is used at build time and no secret enters an image layer.** Runtime secrets (`APP_KEY`, `DB_*`) are plain environment variables of the running container.
* To build the web app yourself without Docker, copy `frontend/config/prod.example.json` to `frontend/config/prod.json` (git-ignored) and run:

  ```bash
  cd frontend
  flutter build web --release --dart-define-from-file=config/prod.json
  ```
* Mobile builds use the same file (`flutter build apk/ipa --release --dart-define-from-file=config/prod.json`). **Android and iOS builds were not performed or verified.**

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

**Status: the image builds and runs in CI (verified, section 8.1). Nothing has been deployed.** Docker is still not installed on the maintainer's machine, so the build was validated by GitHub Actions. Section 12 lists exactly what was and was not checked.

### Runtime versions

| Component | Pinned to | Where | Notes |
|---|---|---|---|
| PHP | `PHP_VERSION=8.6` (image `php:8.6-apache`) | `deploy/Dockerfile` | `composer.json` requires `^8.4.1`; the test suite was run on PHP 8.6.0. **Verified in CI:** the official `php:8.6-apache` tag exists and the image runs PHP 8.6.0 (ZTS) on Apache 2.4.71 (Debian). `--build-arg PHP_VERSION=8.4` remains an untested fallback that `composer.lock` allows. |
| PHP extensions | `pdo_mysql` and `mbstring` are built in the Dockerfile | `deploy/Dockerfile` | The `php:8.6-apache` image does **not** include `mbstring` (an early CI run reported it missing). The Dockerfile installs `libonig-dev`, builds `mbstring` with `pdo_mysql`, purges the dev package and keeps `libonig5` for run time. CI asserts `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `ctype`, `dom` and `fileinfo` are loaded. |
| Flutter | `FLUTTER_VERSION=3.47.9` | `deploy/Dockerfile` | The SDK is checked out from the `3.47.9` git tag and the build fails if `flutter --version` reports anything else. Third-party Flutter images were not used: no `3.47.9` tag could be confirmed and one source reports the popular image stopped updating in May 2026. **Verified in CI:** the Flutter web build inside the image succeeded. |
| Composer | `COMPOSER_VERSION=2.11` | `deploy/Dockerfile` | The version the project was developed with (2.11.3). It is pulled through a named build stage (`FROM composer:${COMPOSER_VERSION} AS composer`) because `COPY --from` does not expand variables. **Verified in CI:** `composer:2.11` resolves and the install succeeds. |
| Base OS for the Flutter build | `debian:bookworm-slim` | `deploy/Dockerfile` | |

`deploy/Dockerfile` has **three stages**: (1) `web`, the Flutter web build; (2) `composer`, which only supplies the pinned Composer binary; and (3) the final, unnamed PHP + Apache runtime stage, which installs Composer dependencies (`--no-dev`, platform requirements checked against the real runtime), recreates the Laravel directories and serves everything from `public/` (the Flutter build is served by Laravel from `web-app/`). The entrypoint caches configuration and routes and **never** runs migrations or seeders.

### 8.1 CI validation of the image (verified)

The image is built and run on a GitHub-hosted runner by `.github/workflows/docker-build-validation.yml` (merged in PR #6). It runs on pull requests to `main` that change `deploy/**`, `.dockerignore`, `backend/**`, `frontend/**` or the workflow itself, and on demand (`workflow_dispatch`, available once the file is on the default branch). Merging to `main` does not trigger it by itself. It uses no registry, no deployment, no repository secret and no database: the container runs with a throw-away `APP_KEY` generated inside the job, array session and cache drivers, and no database host.

**Verified result: GitHub Actions run [47045575690](https://github.com/Shabeer-M/Zylu/actions/runs/47045575690), commit `ff65ed9` (the final head of PR #6), conclusion `success`.**

| Check | Result |
|---|---|
| Docker image build from the repository root with `deploy/Dockerfile` and `API_BASE_URL=https://api.example.com/api/v1` (a public placeholder) | Succeeded (image size 622,744,022 bytes) |
| Runtime | PHP 8.6.0 (ZTS), Apache 2.4.71 (Debian) |
| PHP extensions loaded | `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `ctype`, `dom`, `fileinfo` |
| Secret and environment-file scans | No secret names in the image history; no `.env*` file other than `*.example` templates; no private-key material outside `vendor/` |
| Container startup | Succeeded; `/up` answered about 2 seconds after the start step began |
| Laravel and Swagger | `/up`, `/api/documentation` and `/api/openapi.json` returned 200 |
| Flutter web routes | `/`, the deep link `/employees/5`, `flutter_bootstrap.js` and `main.dart.js` returned 200 |
| Authentication-protected API | `/api/v1/employees` and `/api/v1/dashboard/summary` returned 401 without credentials; an unknown API route and an unknown `POST` on a web path returned 404 |
| Dotfile protection | `/.env`, `/.git/config`, `/.htaccess` and the encoded `/%2eenv` were blocked: all returned **403** from Apache (Laravel would answer 404; the check accepts either) and no response body exposed a secret |
| Apache and filesystem | `apache2ctl -t` passed; `mod_rewrite` loaded; `AllowOverride All` configured; `storage/framework/{cache,sessions,views}`, `storage/logs` and `bootstrap/cache` exist and are writable by `www-data`; nothing under `storage/` or `bootstrap/cache` is world-writable |

The first two CI runs failed and were fixed before this one: Docker rejected `COPY --from=composer:${COMPOSER_VERSION}` (hence the `composer` stage), and the `php:8.6-apache` image lacked `mbstring` (hence the extra build step).

**What this validation is, and is not.** It proves the image builds, starts and serves Laravel, Swagger, the Flutter app and the dotfile and permission rules **inside a CI container**. It is **not a deployment** and it does not prove anything about a hosting provider, a database, HTTPS, a proxy or production configuration. In particular it did **not** test: a database connection from the container (none is configured in CI), migrations or seeders, TLS or a reverse proxy, `TRUSTED_PROXIES` behind a real host, Render, Google Cloud Run or Firebase Hosting, TiDB, the production environment variables, or a real custom domain. Those stay marked **unverified** in section 12.

### Local build and smoke test (when Docker is available)

```bash
docker build -f deploy/Dockerfile \
  --build-arg API_BASE_URL=https://<your-app-host>/api/v1 \
  -t zylu-ems .
docker run --rm -p 8080:80 --env-file <your-local-test.env> zylu-ems
# then: /up, /api/documentation, /, /employees/5, and /.env (must be blocked: 403 from Apache in CI)
```

### Render

`deploy/render.yaml` is a Blueprint **template and has not been used or tested on Render**. (The Dockerfile it points to is the one validated in CI, section 8.1; the blueprint itself and Render's build and runtime behaviour are unverified.) How its pieces fit together:

1. **Build-time input.** Render passes a service's environment variables to `docker build` as build arguments, but only for names the Dockerfile declares with `ARG` ([Render: Docker secrets](https://docs.render.com/docker-secrets)). The Dockerfile declares exactly one build input without a default, `API_BASE_URL`, and the blueprint supplies it as an environment variable. There is no BuildKit secret any more; the earlier `prodconfig` mismatch is gone.
2. **The first-deployment ordering problem.** The service's host name is only certain once Render has created it, but `API_BASE_URL`, `APP_URL` and `SANCTUM_STATEFUL_DOMAINS` all contain it. Procedure: create the service in the dashboard with the name you want (the default host is `https://<service-name>.onrender.com`; confirm the real one), set those three values, then deploy. If Render appended characters to your name, fix the values and redeploy (the API URL is compiled in, so changing it needs a rebuild).
3. **Secrets.** `APP_KEY` and `DB_*` are `sync: false`: enter them in the dashboard. They are not build arguments (the Dockerfile does not declare them), so they never reach an image layer.
4. **Limitation.** Because the API URL is baked in at build time, a custom domain added later also needs a rebuild with the new `API_BASE_URL`. Render's free tier sleeps when idle and has a monthly hour cap (section 2).

Create the service **manually in the Render dashboard**; this assessment created no account or resource, and `autoDeploy` is `false` so production only changes when you decide.

### Browser caching of the Flutter app

Laravel serves the build with a policy designed so a new release never leaves users on stale application code:

| Files | `Cache-Control` | Why |
|---|---|---|
| `index.html` (and every deep-link response), `flutter_bootstrap.js`, `flutter_service_worker.js`, `version.json`, `manifest.json` | `no-cache` | They decide which code runs; the browser keeps a copy but revalidates on every use (ETag / Last-Modified, `304` when unchanged) |
| Files whose name carries a content hash (`name.<8+ hex>.ext`) | `public, max-age=31536000, immutable` | The name changes when the content changes |
| Everything else (`main.dart.js`, `canvaskit/`, `assets/`: Flutter does not hash these names) | `no-cache` | Revalidated, so a redeploy is picked up; cheap when nothing changed |

The current Flutter build contains no content-hashed filenames, so in practice everything is revalidated; the immutable rule is there for files that are hashed. The Flutter service worker adds its own cache keyed to the build, which is why `flutter_service_worker.js` itself must never be cached blindly.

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
| **Docker image build and container run** | **Verified in CI** (section 8.1): GitHub Actions run 47045575690 on commit `ff65ed9`, success. The image was built and run on a GitHub-hosted runner with throw-away configuration and no database. **Not verified:** a build on the maintainer's own machine (Docker is not installed there; not required), and anything about running the image on a hosting provider. |
| Apache configuration (`deploy/apache/`) | **Verified twice.** (1) Against a real Apache 2.4.67 (macOS `httpd`) with Laravel's real `public/.htaccess`: pretty URLs reach `index.php`, `/.env` and `/.htaccess` return 403, listing is off, and a control run with `AllowOverride None` (the original defect) returns 404 for every non-root route. (2) **In the CI container** (Apache 2.4.71, Debian, PHP 8.6.0): `apache2ctl -t` passes, `mod_rewrite` is loaded, `AllowOverride All` is configured, Laravel routes, Swagger and the Flutter deep link answer, and dotfiles return 403. **Not verified:** behaviour behind HTTPS or a reverse proxy. |
| Dockerfile static properties | **Tested** (`DeploymentConfigurationTest`): every Laravel directory is created in the image and the entrypoint, no world-writable paths, Apache files installed and `rewrite` enabled, Flutter/PHP/Composer pinned and consistent with the project, no secret as a build argument, the `API_BASE_URL` validation (the Dockerfile's own `grep` pattern, run in a shell: https accepted; http, empty, quotes, spaces, shell metacharacters and query strings refused), every build argument supplied by `render.yaml`, no real secrets in the templates. These static tests complement, and do not replace, the CI build and run above. |
| Single-origin serving of the Flutter build by Laravel | **Implemented and tested** (`WebAppTest`, `WebRoutingTest`) and exercised in Chrome with the web app served from the API's origin on `localhost` (sign-in, deep-link reload, zero cross-origin API requests). **Not** run behind a real HTTPS host. |
| Dotfile, traversal and symlink protection of the web app | **Tested** (`.env`, `.git`, `.htaccess`, hidden files, encoded dots, `..`, symlinks leaving the build directory). |
| Cache headers | **Tested** (no-cache entry points, immutable hashed files, 304 on ETag). Real browser behaviour after a redeploy was not observed. |
| `TRUSTED_PROXIES` and the login throttle behind a proxy | **Tested** for `private`, `REMOTE_ADDR`, CIDR and `*`, forged `X-Forwarded-For`, and direct public peers. **Not verified: what address Render's proxy actually presents** (section 4.1). |
| Swagger "Try it out" authentication | Behaviour **verified with `curl`** against a stateful origin (bearer rejected 401 on `Origin`/`Referer` of a stateful host, accepted otherwise; session flow with CSRF). Not exercised through Swagger UI in a browser. |
| **Database connectivity from the container** | **Not verified.** CI runs the container without a database. No migration or seeder has been run against any hosted database. |
| TiDB compatibility with the migrations and tests | **Not tested.** No TiDB account exists. |
| **Render, Google Cloud Run, Firebase Hosting** | **Not deployed and not tested.** `deploy/render.yaml` is an unused template; Google Cloud Run appears only in the comparison (section 2), and Firebase Hosting is not assessed in this document at all. |
| Production environment variables, HTTPS, custom domain, `TRUSTED_PROXIES` behind a real proxy | **Not verified.** |
| Any deployment, account, domain or credential | **None created.** |
| Android / iOS | Not built, not run. |
