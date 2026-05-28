# syntax=docker/dockerfile:1.7

ARG UPSTREAM_REPOSITORY=shyamsitaula/samarium
ARG UPSTREAM_REF=master

FROM alpine/git:2.49.0 AS source
ARG UPSTREAM_REPOSITORY
ARG UPSTREAM_REF
WORKDIR /src
RUN git clone --depth 1 --branch "${UPSTREAM_REF}" "https://github.com/${UPSTREAM_REPOSITORY}.git" samarium

FROM node:20-bookworm-slim AS assets
WORKDIR /app
COPY --from=source /src/samarium/package*.json ./
RUN npm ci
COPY --from=source /src/samarium/resources ./resources
COPY --from=source /src/samarium/webpack.mix.js ./webpack.mix.js
RUN npx mix --production

FROM composer:2.8 AS vendor
WORKDIR /app
COPY --from=source /src/samarium/composer.json /src/samarium/composer.lock ./
RUN composer install \
    --no-dev \
    --prefer-dist \
    --no-interaction \
    --no-progress \
    --no-scripts \
    --no-autoloader \
    --ignore-platform-req=php
COPY --from=source /src/samarium ./
RUN composer dump-autoload --optimize --no-dev --no-interaction --ignore-platform-req=php

FROM php:8.2-apache-bookworm AS runtime

ENV APACHE_DOCUMENT_ROOT=/var/www/html/public \
    APP_ENV=production \
    APP_DEBUG=false \
    LOG_CHANNEL=stderr \
    CACHE_DRIVER=file \
    SESSION_DRIVER=file \
    QUEUE_CONNECTION=sync

WORKDIR /var/www/html

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl \
        default-mysql-client \
        libfreetype6-dev \
        libjpeg62-turbo-dev \
        libonig-dev \
        libpng-dev \
        libxml2-dev \
        libzip-dev \
        unzip \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j"$(nproc)" bcmath dom exif gd mbstring pdo_mysql zip \
    && a2enmod rewrite headers \
    && sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf \
    && sed -ri -e 's!/var/www/!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf \
    && rm -rf /var/lib/apt/lists/*

COPY --from=vendor --chown=www-data:www-data /app ./
COPY --from=assets --chown=www-data:www-data /app/public/js/app.js ./public/js/app.js
COPY --from=assets --chown=www-data:www-data /app/public/css/app.css ./public/css/app.css
COPY --chown=root:root docker-entrypoint.sh /usr/local/bin/samarium-entrypoint

RUN chmod +x /usr/local/bin/samarium-entrypoint \
    && mkdir -p storage/app/public storage/framework/cache storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && chown -R www-data:www-data storage bootstrap/cache \
    && find storage bootstrap/cache -type d -exec chmod 775 {} \; \
    && find storage bootstrap/cache -type f -exec chmod 664 {} \;

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
    CMD curl -fsS http://127.0.0.1/ >/dev/null || exit 1

ENTRYPOINT ["samarium-entrypoint"]
CMD ["apache2-foreground"]
