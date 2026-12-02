# Zylu EMS: Laravel API + Flutter web build served from one origin.
# TEMPLATE, UNTESTED: written without Docker available. Build from the repository root:
#   docker build -f deploy/Dockerfile -t zylu-ems .
# The release web build needs an https API_BASE_URL in frontend/config/prod.json (copy of
# prod.example.json, kept out of git). See docs/DEPLOYMENT.md.

# ---- 1. Flutter web build --------------------------------------------------------------------
# Pin a tag matching the project's Flutter version (3.47.x) that exists in the registry you use.
ARG FLUTTER_IMAGE=ghcr.io/cirruslabs/flutter:stable
FROM ${FLUTTER_IMAGE} AS web
WORKDIR /app/frontend
COPY frontend/pubspec.yaml frontend/pubspec.lock ./
RUN flutter pub get
COPY frontend/ ./
# prod.json must exist at build time. Pass its content as a BuildKit secret, never as a build arg:
#   docker build --secret id=prodconfig,src=frontend/config/prod.json ...
RUN --mount=type=secret,id=prodconfig,target=/app/frontend/config/prod.json \
    flutter build web --release --dart-define-from-file=config/prod.json --output /app/web-out

# ---- 2. PHP dependencies -----------------------------------------------------------------------
FROM composer:2 AS vendor
WORKDIR /app
COPY backend/composer.json backend/composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction
COPY backend/ ./
RUN composer dump-autoload --no-dev --optimize --classmap-authoritative

# ---- 3. Runtime -------------------------------------------------------------------------------
FROM php:8.4-apache
RUN apt-get update && apt-get install -y --no-install-recommends libicu-dev libzip-dev ca-certificates \
    && docker-php-ext-install pdo_mysql intl bcmath zip opcache \
    && a2enmod rewrite headers \
    && rm -rf /var/lib/apt/lists/*
ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri "s#/var/www/html#${APACHE_DOCUMENT_ROOT}#g" /etc/apache2/sites-available/*.conf /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf \
    && sed -ri "s#DocumentRoot /var/www/html/public/public#DocumentRoot /var/www/html/public#g" /etc/apache2/sites-available/*.conf
WORKDIR /var/www/html
COPY --from=vendor /app/ ./
COPY --from=web /app/web-out ./web-app
COPY deploy/docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chown -R www-data:www-data storage bootstrap/cache \
    && chmod -R ug+rwX storage bootstrap/cache
ENV WEB_APP_PATH=/var/www/html/web-app
EXPOSE 80
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["apache2-foreground"]
