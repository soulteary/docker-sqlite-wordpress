# Defaults to the local image built in CONTRIBUTING.md.
ARG SQLITE_WORDPRESS_BASE_IMAGE=soulteary/sqlite-wordpress:dev
FROM ${SQLITE_WORDPRESS_BASE_IMAGE}

ARG XDEBUG_VERSION=3.5.3
ARG XDEBUG_SHA256=f073de91bea046106abf4d6071c963ea71e58571df6ce58948ceca89d121cb2d
RUN set -eu; \
    curl -fsSL --retry 3 "https://xdebug.org/files/xdebug-${XDEBUG_VERSION}.tgz" -o /tmp/xdebug.tgz; \
    echo "${XDEBUG_SHA256}  /tmp/xdebug.tgz" | sha256sum -c -; \
    pecl install /tmp/xdebug.tgz; \
    docker-php-ext-enable xdebug; \
    rm /tmp/xdebug.tgz

COPY xdebug.ini /usr/local/etc/php/conf.d/zz-xdebug.ini
RUN php -r 'exit(phpversion("xdebug") === getenv("XDEBUG_VERSION") && ini_get("xdebug.start_with_request") === "trigger" ? 0 : 1);'
