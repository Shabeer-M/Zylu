#!/bin/sh
# Container start-up for the Zylu EMS (TEMPLATE, never run in a container: Docker was unavailable
# when it was written). It never runs migrations or seeders: those change the database and are an
# explicit operator action (docs/DEPLOYMENT.md, "Database setup").
set -eu

cd /var/www/html

# The directories Laravel writes to must exist even if the build context excluded them.
mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache

# Cache configuration, routes and events from the real environment (production only).
if [ "${APP_ENV:-}" = "production" ]; then
  php artisan config:cache
  php artisan route:cache
  php artisan event:cache
fi

# artisan ran as root: hand the writable directories (and anything it just created) to the web user.
chown -R www-data:www-data storage bootstrap/cache

exec "$@"
