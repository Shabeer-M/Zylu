# Zylu EMS: Laravel API + Flutter web build served from one origin.
#
# STATUS: NOT BUILT. Docker was unavailable when this was written, so the image has never been built
# or run. What was verified without Docker is listed in docs/DEPLOYMENT.md section 12 (the Apache
# configuration against a real Apache 2.4, the build-argument validation script, the Laravel
# behaviour behind it). Build from the repository root:
#
#   docker build -f deploy/Dockerfile \
#     --build-arg API_BASE_URL=https://<your-app-host>/api/v1 \
#     -t zylu-ems .
#
# API_BASE_URL is NOT a secret (it is compiled into the public web app); it must be https. No secret
# is used at build time. Runtime secrets (APP_KEY, DB_*) are plain environment variables of the
# running container and never enter an image layer.

# ---- Pinned versions (keep in step with the project; see docs/DEPLOYMENT.md "Runtime versions") ----
# PHP: composer.json requires ^8.4.1; the test suite was run on PHP 8.6.0. If your registry has no
# php:8.6-apache yet, use --build-arg PHP_VERSION=8.4 (supported by composer.lock, but not tested).
ARG PHP_VERSION=8.6
ARG COMPOSER_VERSION=2.11
ARG FLUTTER_VERSION=3.47.9

# ---- 1. Flutter web build ----------------------------------------------------------------------
FROM debian:bookworm-slim AS web
ARG FLUTTER_VERSION
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils zip \
    && rm -rf /var/lib/apt/lists/*
# The Flutter SDK is checked out at the exact release tag, so the version is pinned without relying
# on a third-party image. The build fails if the SDK reports another version.
RUN git clone --depth 1 --branch "${FLUTTER_VERSION}" https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}" CI=true FLUTTER_SUPPRESS_ANALYTICS=true
RUN git config --global --add safe.directory /opt/flutter \
    && flutter config --no-analytics --enable-web \
    && flutter --version | grep -q "Flutter ${FLUTTER_VERSION}" \
    && flutter precache --web
WORKDIR /app/frontend
COPY frontend/pubspec.yaml frontend/pubspec.lock ./
RUN flutter pub get
COPY frontend/ ./
# The API URL is public configuration, validated here and again by the app at start-up
# (a release build rejects anything but https). Declared late so changing it only rebuilds the app.
ARG API_BASE_URL
RUN set -eu; \
    test -n "${API_BASE_URL:-}" || { echo "ERROR: build argument API_BASE_URL is required (https://<host>/api/v1)" >&2; exit 1; }; \
    printf '%s' "${API_BASE_URL}" | grep -Eq '^https://[A-Za-z0-9._-]+(:[0-9]+)?(/[A-Za-z0-9._/-]*)?$' \
      || { echo "ERROR: API_BASE_URL must be an https:// URL without spaces or quotes" >&2; exit 1; }; \
    printf '{"APP_ENV":"prod","API_BASE_URL":"%s"}\n' "${API_BASE_URL}" > config/prod.json; \
    flutter build web --release --dart-define-from-file=config/prod.json --output /app/web-out

# ---- 2. Composer binary ------------------------------------------------------------------------
# A named stage, because `COPY --from=` does not expand variables: `--from=composer:${COMPOSER_VERSION}`
# is rejected by Docker. `FROM` does expand a global ARG, so the version is still pinned above.
FROM composer:${COMPOSER_VERSION} AS composer

# ---- 3. Runtime: PHP + Apache ------------------------------------------------------------------
FROM php:${PHP_VERSION}-apache
# Extensions beyond the image's defaults: pdo_mysql, and mbstring (the php:8.6-apache image does not
# compile it in: the first GitHub Actions run reported it missing on PHP 8.6.0). OPcache is built in
# from PHP 8.5 and a separate extension before that.
#   - mbstring needs oniguruma: libonig-dev (headers) only while compiling, libonig5 (the shared
#     library) at run time. The dev package is purged afterwards; libonig5 is marked manually
#     installed so nothing can remove it, and the last command fails the build if the extensions
#     cannot load (for example because the runtime library went missing).
RUN apt-get update \
    && apt-get install -y --no-install-recommends unzip ca-certificates libonig-dev \
    && docker-php-ext-install -j"$(nproc)" pdo_mysql mbstring \
    && { php -m | grep -qi opcache || docker-php-ext-install opcache; } \
    && a2enmod rewrite headers \
    && apt-mark manual libonig5 \
    && apt-get purge -y libonig-dev \
    && php -r 'exit(extension_loaded("mbstring") && extension_loaded("pdo_mysql") ? 0 : 1);' \
    && rm -rf /var/lib/apt/lists/*
COPY --from=composer /usr/bin/composer /usr/bin/composer

# Apache: DocumentRoot = Laravel's public/, AllowOverride All so public/.htaccess is honoured,
# listening on $PORT. These two files replace the image defaults.
ENV PORT=80
COPY deploy/apache/ports.conf /etc/apache2/ports.conf
COPY deploy/apache/000-default.conf /etc/apache2/sites-available/000-default.conf

WORKDIR /var/www/html
COPY backend/composer.json backend/composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction
COPY backend/ ./
RUN composer dump-autoload --no-dev --optimize --classmap-authoritative \
    && rm -f /usr/bin/composer

# Directories Laravel writes to. They are created here (not copied) because .dockerignore removes
# storage/framework and storage/logs from the build context. Owned by the web user with group
# access only: no world-writable paths.
RUN mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && chown -R www-data:www-data storage bootstrap/cache \
    && chmod -R u=rwX,g=rwX,o= storage bootstrap/cache

COPY --from=web /app/web-out ./web-app
ENV WEB_APP_PATH=/var/www/html/web-app
COPY deploy/docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

EXPOSE 80
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["apache2-foreground"]
