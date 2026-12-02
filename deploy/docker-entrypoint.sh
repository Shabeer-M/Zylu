#!/bin/sh
# Container start-up for the Zylu EMS (TEMPLATE, untested: docker was not available when written).
# It never runs migrations or seeders: those change the database and are an explicit operator
# action (docs/DEPLOYMENT.md, "Database setup").
set -eu

# Managed hosts tell the container which port to listen on.
PORT="${PORT:-80}"
sed -ri "s/Listen 80/Listen ${PORT}/" /etc/apache2/ports.conf
sed -ri "s/<VirtualHost \*:80>/<VirtualHost *:${PORT}>/" /etc/apache2/sites-available/000-default.conf

cd /var/www/html
# Cache configuration, routes and events from the real environment (production only).
if [ "${APP_ENV:-}" = "production" ]; then
  php artisan config:cache
  php artisan route:cache
  php artisan event:cache
fi

exec "$@"
