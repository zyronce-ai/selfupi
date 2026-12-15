#!/bin/sh
set -e
APP=/var/www/html
DATA=/data
echo "== MPM before =="
ls -l /etc/apache2/mods-enabled | grep -i mpm || true
grep -rn "LoadModule mpm" /etc/apache2 || true
rm -f /etc/apache2/mods-enabled/mpm_event.load /etc/apache2/mods-enabled/mpm_event.conf
rm -f /etc/apache2/mods-enabled/mpm_worker.load /etc/apache2/mods-enabled/mpm_worker.conf
[ -e /etc/apache2/mods-enabled/mpm_prefork.load ] || ln -s ../mods-available/mpm_prefork.load /etc/apache2/mods-enabled/mpm_prefork.load
[ -e /etc/apache2/mods-enabled/mpm_prefork.conf ] || ln -s ../mods-available/mpm_prefork.conf /etc/apache2/mods-enabled/mpm_prefork.conf
echo "== MPM after =="
ls -l /etc/apache2/mods-enabled | grep -i mpm || true


mkdir -p "$DATA/db" "$DATA/uploads" "$DATA/logs"
for d in db uploads logs; do
  rm -rf "$APP/storage/$d"
  ln -sfn "$DATA/$d" "$APP/storage/$d"
done
chown -R www-data:www-data "$DATA" 2>/dev/null || true

chown www-data:www-data "$APP"

echo "== DATA perms =="
ls -ld /data /data/db /data/uploads /data/logs "$APP/storage" "$APP/storage/db" || true
ls -la /data/db /data/logs || true
(
  sleep 15
  for f in /data/logs/*; do
    [ -f "$f" ] && { echo "== $f =="; tail -n 40 "$f"; }
  done
) &



if [ -f "$DATA/.env" ]; then
  cp "$DATA/.env" "$APP/.env"
  chown www-data:www-data "$APP/.env"
fi

apply_overrides() {
  [ -f "$APP/.env" ] || return 0
  [ -n "$ENV_OVERRIDES" ] || return 0
  echo "$ENV_OVERRIDES" | tr ';' '\n' | while IFS='=' read -r k v; do
    [ -n "$k" ] || continue
    if grep -q "^$k=" "$APP/.env"; then
      sed -i "s|^$k=.*|$k=$v|" "$APP/.env"
    else
      echo "$k=$v" >> "$APP/.env"
    fi
  done
  chown www-data:www-data "$APP/.env"
}
apply_overrides

(
  while true; do
    sleep 10
    apply_overrides
    if [ -f "$APP/.env" ] && ! cmp -s "$APP/.env" "$DATA/.env"; then
      cp "$APP/.env" "$DATA/.env"
    fi
  done
) &

(
  while true; do
    su -s /bin/sh www-data -c "cd $APP && php bin/selfupi worker --once" >/dev/null 2>&1 || true
    sleep 60
  done
) &

sed -ri "s/^Listen [0-9]+/Listen ${PORT:-80}/" /etc/apache2/ports.conf
sed -ri "s/<VirtualHost \*:[0-9]+>/<VirtualHost *:${PORT:-80}>/" /etc/apache2/sites-available/000-default.conf

exec apache2-foreground
