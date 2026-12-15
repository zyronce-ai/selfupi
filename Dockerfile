FROM php:8.3-apache

RUN (a2dismod -f mpm_event mpm_worker || true) \
 && a2enmod mpm_prefork rewrite headers \
 && sed -ri 's!/var/www/html!/var/www/html/public!g' /etc/apache2/sites-available/000-default.conf \
 && sed -ri 's!<Directory /var/www/>!<Directory /var/www/html/public/>!' /etc/apache2/apache2.conf \
 && sed -ri 's!AllowOverride None!AllowOverride All!' /etc/apache2/apache2.conf \
 && printf 'ServerName localhost\n' > /etc/apache2/conf-available/servername.conf \
 && printf 'SetEnvIf X-Forwarded-Proto "https" HTTPS=on\n' > /etc/apache2/conf-available/railway-proxy.conf \
 && a2enconf servername railway-proxy

WORKDIR /var/www/html
COPY . .
RUN chown -R www-data:www-data /var/www/html \
 && cp docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh \
 && chmod +x /usr/local/bin/docker-entrypoint.sh

CMD ["/usr/local/bin/docker-entrypoint.sh"]
