# plugin: https://github.com/WordPress/sqlite-database-integration
ARG IMAGE_VERSION=2026.12.26-r1
ARG IMAGE_REVISION=unknown
ARG WORDPRESS_VERSION=7.1.5
# Official multi-architecture digest; its image configuration identifies PHP 8.5.13.
ARG WORDPRESS_IMAGE=wordpress:7.1.5-php8.5-apache@sha256:d06359ad3dd77b89e3f49f4ab633222b5367a81d63d4bdf02013b94442147674
ARG SQLITE_DATABASE_INTEGRATION_VERSION=3.2.1
ARG SQLITE_DATABASE_INTEGRATION_COMMIT=6f2eb496b557901d0da05dc8403e6a0e7fd3a944
ARG SQLITE_DATABASE_INTEGRATION_32BIT_VERSION=3.1.3
ARG SQLITE_DATABASE_INTEGRATION_32BIT_COMMIT=f05c1f9eecf13ff2f387c4be8acf1ae3befaa537
# Compatibility metadata for the pinned ci-recipes validator, which requires
# this field. No Rust toolchain is installed or used by this image.
ARG RUST_TOOLCHAIN_VERSION=1.98.0

# Select the same pins for the builder, image metadata and runtime. BuildKit
# sets TARGETARCH=arm for all three 32-bit ARM variants (v5, v6 and v7).
FROM ${WORDPRESS_IMAGE} AS sqlite-amd64
ARG SQLITE_DATABASE_INTEGRATION_VERSION
ARG SQLITE_DATABASE_INTEGRATION_COMMIT
ENV SQLITE_DATABASE_INTEGRATION_VERSION=${SQLITE_DATABASE_INTEGRATION_VERSION} \
    SQLITE_DATABASE_INTEGRATION_COMMIT=${SQLITE_DATABASE_INTEGRATION_COMMIT}

FROM sqlite-amd64 AS sqlite-arm64

# Upstream 3.2+ rejects 32-bit PHP before opening the database.
FROM ${WORDPRESS_IMAGE} AS sqlite-arm
ARG SQLITE_DATABASE_INTEGRATION_32BIT_VERSION
ARG SQLITE_DATABASE_INTEGRATION_32BIT_COMMIT
ENV SQLITE_DATABASE_INTEGRATION_VERSION=${SQLITE_DATABASE_INTEGRATION_32BIT_VERSION} \
    SQLITE_DATABASE_INTEGRATION_COMMIT=${SQLITE_DATABASE_INTEGRATION_32BIT_COMMIT}

# ---------- Assemble plugin + resolve database symlink ----------
FROM sqlite-${TARGETARCH} AS ext-builder
# Fail closed on vulnerable upstream PHP images.
RUN php -r 'if (PHP_MAJOR_VERSION !== 8 || PHP_MINOR_VERSION !== 5 || version_compare(PHP_VERSION, "8.5.12", "<")) { fwrite(STDERR, "PHP 8.5.12+ required for CVE-2026-109618/109619\n"); exit(1); }'
ARG WORDPRESS_VERSION
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates git zip unzip \
    && rm -rf /var/lib/apt/lists/*

# Build a deterministic no-content WordPress core archive from the exact pinned
# base image. Existing full-docroot volumes can use WordPress's normal updater
# without downloading a second, potentially different core package. User
# plugins, themes, uploads, and SQLite data are deliberately excluded.
RUN package_root="$(mktemp -d)" && \
    mkdir -p "${package_root}/wordpress" && \
    cp -a /usr/src/wordpress/. "${package_root}/wordpress/" && \
    rm -rf "${package_root}/wordpress/wp-content" && \
    find "${package_root}/wordpress" -exec touch -h -d '1980-01-01 00:00:00 UTC' {} + && \
    (cd "${package_root}" && zip -X -9 -q -r /wordpress-core-no-content.zip wordpress) && \
    test -s /wordpress-core-no-content.zip && \
    unzip -Z1 /wordpress-core-no-content.zip > /wordpress-core-no-content.files && \
    grep -Fxq 'wordpress/wp-admin/includes/update-core.php' /wordpress-core-no-content.files && \
    grep -Fxq 'wordpress/wp-includes/version.php' /wordpress-core-no-content.files && \
    if grep -q '^wordpress/wp-content/' /wordpress-core-no-content.files; then \
      echo 'The local core update archive must not contain wp-content.' >&2; \
      exit 1; \
    fi && \
    sha256sum /wordpress-core-no-content.zip | awk '{print $1}' > /wordpress-core-no-content.zip.sha256 && \
    rm -f /wordpress-core-no-content.files && \
    rm -rf "${package_root}"

# Fetch the pinned monorepo and materialize the plugin database symlink.
RUN test -n "${SQLITE_DATABASE_INTEGRATION_COMMIT}" && \
    git init /src && \
    git -C /src remote add origin https://github.com/WordPress/sqlite-database-integration.git && \
    git -C /src fetch --depth 1 origin "${SQLITE_DATABASE_INTEGRATION_COMMIT}" && \
    git -C /src checkout --detach FETCH_HEAD && \
    test "$(git -C /src rev-parse HEAD)" = "${SQLITE_DATABASE_INTEGRATION_COMMIT}" && \
    test "$(awk '/^Stable tag:/ {print $3}' /src/packages/plugin-sqlite-database-integration/readme.txt)" = "${SQLITE_DATABASE_INTEGRATION_VERSION}" && \
    cp -R /src/packages/plugin-sqlite-database-integration /plugin && \
    rm /plugin/wp-includes/database && \
    cp -R /src/packages/mysql-on-sqlite/src /plugin/wp-includes/database && \
    rm -rf /plugin/composer.json /plugin/vendor /plugin/node_modules

# ---------- Final WordPress + SQLite runtime image ----------
FROM sqlite-${TARGETARCH}
# Verify the actual final runtime version.
RUN php -r 'if (PHP_MAJOR_VERSION !== 8 || PHP_MINOR_VERSION !== 5 || version_compare(PHP_VERSION, "8.5.12", "<")) { fwrite(STDERR, "PHP 8.5.12+ required for CVE-2026-109618/109619\n"); exit(1); }'
# Defense in depth; not a substitute for the PHP patch.
RUN printf '%s\n' 'session.upload_progress.enabled=Off' 'session.use_strict_mode=1' > /usr/local/etc/php/conf.d/zz-session-security.ini
RUN printf '%s\n' 'upload_max_filesize=32M' 'post_max_size=40M' > /usr/local/etc/php/conf.d/00-wordpress-uploads.ini
ARG IMAGE_VERSION
ARG IMAGE_REVISION
ARG WORDPRESS_VERSION
LABEL org.opencontainers.image.authors="soulteary@gmail.com" \
      org.opencontainers.image.source="https://github.com/soulteary/docker-sqlite-wordpress" \
      org.opencontainers.image.title="Docker SQLite WordPress" \
      org.opencontainers.image.description="WordPress with SQLite, ready to use out of the box" \
      org.opencontainers.image.version="${IMAGE_VERSION}" \
      org.opencontainers.image.revision="${IMAGE_REVISION}" \
      org.opencontainers.image.licenses="Apache-2.0 AND GPL-2.0-or-later" \
      org.opencontainers.image.base.name="docker.io/library/wordpress:7.1.5-php8.5-apache" \
      org.opencontainers.image.base.digest="sha256:d06359ad3dd77b89e3f49f4ab633222b5367a81d63d4bdf02013b94442147674" \
      io.soulteary.wordpress.version="${WORDPRESS_VERSION}" \
      io.soulteary.sqlite-integration.version="${SQLITE_DATABASE_INTEGRATION_VERSION}"

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV WORDPRESS_PREPARE_DIR=/usr/src/wordpress

# details: https://soulteary.com/2024/04/21/wordpress-sqlite-docker-image-packaging-details.html
COPY --from=ext-builder /plugin ${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-database-integration

# Companion must-use plugin: normalizes SELECT column-name casing (e.g. "P.id")
# that SQLite otherwise returns as the declared column name (e.g. "ID"). Files
# in the mu-plugins root are auto-loaded and cannot be deactivated.
COPY plugins/sqlite-select-id-key-fix.php ${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-select-id-key-fix.php

# Companion must-use plugin: read-only diagnostics page under the Tools menu
# that surfaces the native parser / SQLite / environment / integration state.
# Auto-loaded from the mu-plugins root and cannot be deactivated.
COPY plugins/sqlite-diagnostics.php ${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-diagnostics.php

# Optional SMTP transport with an administrator settings page and per-field
# environment overrides. It is disabled by default and includes OwlMail-safe
# defaults for the optional Compose integration.
COPY plugins/sqlite-wordpress-smtp.php ${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-wordpress-smtp.php

# Optional, disabled-by-default server performance display. Administrators or
# an exact boolean environment override can expose generation time and PHP
# memory usage in the toolbar and public page footer.
COPY plugins/sqlite-wordpress-performance.php ${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-wordpress-performance.php

# WordPress's official entrypoint intentionally leaves an initialized docroot
# untouched. Bundle the exact pinned core as a no-content archive and let this
# MU plugin replace only matching WordPress.org update offers with a verified
# temporary copy of that local package.
COPY --from=ext-builder /wordpress-core-no-content.zip /usr/src/wordpress-upgrades/wordpress-${WORDPRESS_VERSION}-no-content.zip
COPY --from=ext-builder /wordpress-core-no-content.zip.sha256 /usr/src/wordpress-upgrades/wordpress-${WORDPRESS_VERSION}-no-content.zip.sha256
COPY plugins/sqlite-local-core-update.php ${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-local-core-update.php

# mu-plugins only auto-loads .php files in the mu-plugins root; it does NOT
# recurse into subdirectories, so the plugin's own
# sqlite-database-integration/load.php is never executed on its own. This
# root-level loader requires that load.php to mount its admin UI (the SQLite
# health-check / settings page under Settings). The SQLite driver itself loads
# via wp-content/db.php and does not depend on this loader.
COPY plugins/sqlite-database-integration-loader.php ${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-database-integration-loader.php

# Disabled-by-default emergency endpoint for repairing the database-backed
# WordPress Address (`siteurl`) and Site Address (`home`) after a domain change.
# It returns 404 unless explicitly enabled with one strong credential.
COPY tool-update-site-url.php ${WORDPRESS_PREPARE_DIR}/tool-update-site-url.php

# Disabled-by-default emergency endpoint for selecting a local WordPress user
# and resetting its password. It has its own enable switch, credential, and
# persistent one-shot authorization state.
COPY tool-reset-user-password.php ${WORDPRESS_PREPARE_DIR}/tool-reset-user-password.php

# Self-healing entrypoint: the stock WordPress entrypoint only seeds a mounted
# volume when it is empty, so an already-initialized/old volume never receives
# the SQLite drop-in (wp-content/db.php) and WordPress falls back to MySQL
# ("Error establishing a database connection"). This wrapper reconciles the
# SQLite drop-in + mu-plugins into the live docroot on every start.
COPY docker-entrypoint-sqlite.sh /usr/local/bin/docker-entrypoint-sqlite.sh
RUN chmod +x /usr/local/bin/docker-entrypoint-sqlite.sh

RUN mv "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-database-integration/db.copy" "${WORDPRESS_PREPARE_DIR}/wp-content/db.php" && \
    sed -i 's#{SQLITE_IMPLEMENTATION_FOLDER_PATH}#/var/www/html/wp-content/mu-plugins/sqlite-database-integration#' "${WORDPRESS_PREPARE_DIR}/wp-content/db.php" && \
    sed -i 's#{SQLITE_PLUGIN}#sqlite-database-integration/load.php#' "${WORDPRESS_PREPARE_DIR}/wp-content/db.php" && \
    mkdir -p "${WORDPRESS_PREPARE_DIR}/wp-content/database" \
             "${WORDPRESS_PREPARE_DIR}/wp-content/plugins" \
             "${WORDPRESS_PREPARE_DIR}/wp-content/themes" \
             "${WORDPRESS_PREPARE_DIR}/wp-content/uploads" \
             "${WORDPRESS_PREPARE_DIR}/wp-content/upgrade" && \
    touch "${WORDPRESS_PREPARE_DIR}/wp-content/database/.ht.sqlite" && \
    chown -R www-data:www-data "${WORDPRESS_PREPARE_DIR}/wp-content" && \
    find "${WORDPRESS_PREPARE_DIR}/wp-content" -type d -exec chmod 755 {} + && \
    chmod 640 "${WORDPRESS_PREPARE_DIR}/wp-content/database/.ht.sqlite" && \
    core_package="/usr/src/wordpress-upgrades/wordpress-${WORDPRESS_VERSION}-no-content.zip" && \
    core_package_sha256="$(cat "${core_package}.sha256")" && \
    test "$(printf '%s' "${core_package_sha256}" | wc -c)" -eq 64 && \
    sed -i \
      -e "s/{WORDPRESS_VERSION}/${WORDPRESS_VERSION}/g" \
      -e "s/{WORDPRESS_CORE_PACKAGE_SHA256}/${core_package_sha256}/g" \
      "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-local-core-update.php" && \
    ! grep -Eq '\{WORDPRESS_(VERSION|CORE_PACKAGE_SHA256)\}' \
      "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-local-core-update.php" && \
    chown -R root:root /usr/src/wordpress-upgrades && \
    chmod 0555 /usr/src/wordpress-upgrades && \
    chmod 0444 /usr/src/wordpress-upgrades/*

# Fail the build (instead of silently shipping a broken drop-in) if the upstream
# layout changes: the SQLite loader must be present, its `../database` sibling
# (a symlink upstream) must be materialized, the query-monitor integration
# boot.php required by wp-includes/sqlite/db.php must exist, the generated
# db.php must define SQLITE_DB_DROPIN_VERSION (so constants.php selects the
# sqlite engine and activate.php never overwrites it), and the db.php
# placeholder must have been replaced so it never falls back to the wrong
# `plugins/` path (see #478).
RUN test -f "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-database-integration/wp-includes/sqlite/db.php" && \
    php -r 'require "/usr/src/wordpress/wp-content/mu-plugins/sqlite-database-integration/wp-includes/database/version.php"; if (SQLITE_DRIVER_VERSION !== getenv("SQLITE_DATABASE_INTEGRATION_VERSION") || (PHP_INT_SIZE < 8 && version_compare(SQLITE_DRIVER_VERSION, "3.2.0", ">="))) { throw new RuntimeException("Incompatible SQLite driver " . SQLITE_DRIVER_VERSION); }' && \
    test -f "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-database-integration/wp-includes/database/load.php" && \
    test -f "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-database-integration/integrations/query-monitor/boot.php" && \
    test -f "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-local-core-update.php" && \
    test -f "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-wordpress-performance.php" && \
    test -f "${WORDPRESS_PREPARE_DIR}/wp-content/mu-plugins/sqlite-wordpress-smtp.php" && \
    test -s "/usr/src/wordpress-upgrades/wordpress-${WORDPRESS_VERSION}-no-content.zip" && \
    test -f "${WORDPRESS_PREPARE_DIR}/tool-update-site-url.php" && \
    test -f "${WORDPRESS_PREPARE_DIR}/tool-reset-user-password.php" && \
    grep -q 'SQLITE_DB_DROPIN_VERSION' "${WORDPRESS_PREPARE_DIR}/wp-content/db.php" && \
    ! grep -q '{SQLITE_IMPLEMENTATION_FOLDER_PATH}' "${WORDPRESS_PREPARE_DIR}/wp-content/db.php"

# Wrap the stock entrypoint so the SQLite drop-in is (re)installed on any volume
# state; CMD stays the base image's apache2-foreground.
ENTRYPOINT ["docker-entrypoint-sqlite.sh"]
CMD ["apache2-foreground"]
