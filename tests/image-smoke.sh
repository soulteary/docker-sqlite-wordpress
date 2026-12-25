#!/usr/bin/env bash

set -euo pipefail

image="${1:-}"
platform="${2:-}"
parser_mode="${3:-}"
expected_debian_arch="${4:-}"
if [[ -z "${image}" || -z "${platform}" || ! "${parser_mode}" =~ ^(native|fallback)$ || -z "${expected_debian_arch}" ]]; then
	echo "usage: $0 IMAGE PLATFORM native|fallback EXPECTED_DEBIAN_ARCH" >&2
	exit 1
fi

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
wordpress_version="$(sed -nE 's/^ARG WORDPRESS_VERSION=([^[:space:]]+)$/\1/p' "${repo_root}/Dockerfile")"
core_package="/usr/src/wordpress-upgrades/wordpress-${wordpress_version}-no-content.zip"

actual_debian_arch="$(docker run --rm --platform "${platform}" --entrypoint dpkg "${image}" --print-architecture)"
if [[ "${actual_debian_arch}" != "${expected_debian_arch}" ]]; then
	echo "expected ${expected_debian_arch}, got ${actual_debian_arch} for ${platform}" >&2
	exit 1
fi

# Make sure the manifest's platform selects the matching driver and metadata.
version_arg=SQLITE_DATABASE_INTEGRATION_VERSION
if [[ "${platform}" == linux/arm/* ]]; then
	version_arg=SQLITE_DATABASE_INTEGRATION_32BIT_VERSION
fi
expected_driver="$(awk -F= -v key="ARG ${version_arg}" '$1 == key {print $2}' "${repo_root}/Dockerfile")"
commit_arg="${version_arg%_VERSION}_COMMIT"
expected_commit="$(awk -F= -v key="ARG ${commit_arg}" '$1 == key {print $2}' "${repo_root}/Dockerfile")"
[[ "${expected_commit}" =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid ${commit_arg}" >&2; exit 1; }
driver_label="$(docker image inspect --format '{{ index .Config.Labels "io.soulteary.sqlite-integration.version" }}' "${image}")"
if [[ -z "${expected_driver}" || "${driver_label}" != "${expected_driver}" ]]; then
	echo "expected SQLite Integration ${expected_driver}, got ${driver_label} for ${platform}" >&2
	exit 1
fi

docker run --rm -i --platform "${platform}" --entrypoint php \
	--env "EXPECTED_COMMIT=${expected_commit}" --env "EXPECTED_DRIVER=${expected_driver}" "${image}" <<'PHP'
<?php
require '/usr/src/wordpress/wp-content/mu-plugins/sqlite-database-integration/wp-includes/database/load.php';
if (getenv('EXPECTED_COMMIT') !== getenv('SQLITE_DATABASE_INTEGRATION_COMMIT')
    || SQLITE_DRIVER_VERSION !== getenv('EXPECTED_DRIVER') || SQLITE_DRIVER_VERSION !== getenv('SQLITE_DATABASE_INTEGRATION_VERSION')) {
    throw new RuntimeException('Packaged SQLite driver and image metadata differ');
}
$db = new WP_MySQL_On_SQLite('mysql-on-sqlite:path=:memory:;dbname=wp');
$db->exec('CREATE TABLE sample (id INT PRIMARY KEY, value VARCHAR(20))');
$db->exec("INSERT INTO sample VALUES (1, 'original')");
$db->exec("UPDATE sample SET value = 'updated' WHERE id = 1");
if ($db->query('SELECT value FROM sample WHERE id = 1')->fetchColumn() !== 'updated') {
    throw new RuntimeException('SQLite update failed');
}
$db->exec('DELETE FROM sample WHERE id = 1');
if ((int) $db->query('SELECT COUNT(*) FROM sample')->fetchColumn() !== 0) {
    throw new RuntimeException('SQLite delete failed');
}
if (PHP_INT_SIZE === 8) {
    if ((int) $db->query("SELECT 'a[b]' LIKE BINARY 'a[b]'")->fetchColumn() !== 1
        || $db->query("SELECT REGEXP_SUBSTR('abc123', '[0-9]+')")->fetchColumn() !== '123') {
        throw new RuntimeException('SQLite 3.2 pattern matching failed');
    }
}
printf("Verified SQLite Database Integration %s on %d-bit PHP\n", SQLITE_DRIVER_VERSION, PHP_INT_SIZE * 8);
PHP

# Verify the packaged runtime rather than relying only on the build guard.
docker run --rm --platform "${platform}" --entrypoint php "${image}" -r '
  if (PHP_MAJOR_VERSION !== 8 || PHP_MINOR_VERSION !== 5 || version_compare(PHP_VERSION, "8.5.12", "<")) {
    throw new RuntimeException("PHP 8.5.12+ required");
  }
  if (ini_get("session.upload_progress.enabled") !== "0" && ini_get("session.upload_progress.enabled") !== "") {
    throw new RuntimeException("Session upload progress must be disabled");
  }
  if (ini_get("session.use_strict_mode") !== "1") {
    throw new RuntimeException("Strict session mode must be enabled");
  }
  if (ini_parse_quantity(ini_get("upload_max_filesize")) !== 32 * 1024 * 1024) {
    throw new RuntimeException("Default upload_max_filesize must be 32M");
  }
  if (ini_parse_quantity(ini_get("post_max_size")) !== 40 * 1024 * 1024) {
    throw new RuntimeException("Default post_max_size must be 40M");
  }
  printf("Verified PHP %s, session controls, and upload limits\n", PHP_VERSION);
'

# A conventional operator-supplied INI file must override the image defaults.
docker run --rm -i --platform "${platform}" --entrypoint sh "${image}" -s <<'SH'
set -eu
printf '%s\n' 'upload_max_filesize=64M' 'post_max_size=80M' > /usr/local/etc/php/conf.d/uploads.ini
php <<'PHP'
<?php
if (ini_parse_quantity(ini_get('upload_max_filesize')) !== 64 * 1024 * 1024
    || ini_parse_quantity(ini_get('post_max_size')) !== 80 * 1024 * 1024) {
    throw new RuntimeException('Operator upload configuration did not override the defaults');
}
echo "Verified operator upload configuration override\n";
PHP
SH

modules="$(docker run --rm --platform "${platform}" --entrypoint php "${image}" -m)"
if [[ "${parser_mode}" == "native" ]]; then
	grep -Fxq wp_mysql_parser <<< "${modules}"
else
	if grep -Fxq wp_mysql_parser <<< "${modules}"; then
		echo "wp_mysql_parser must not load for ${platform}" >&2
		exit 1
	fi
fi

# Variables in this block are expanded by the container's Bash process.
# shellcheck disable=SC2016
docker run --rm --platform "${platform}" --entrypoint bash "${image}" -ceu '
  package="$1"
  expected_parser="$2"
  test -f /usr/src/wordpress/wp-content/db.php
  test -f /usr/src/wordpress/wp-content/mu-plugins/sqlite-database-integration/load.php
  test -f /usr/src/wordpress/wp-content/mu-plugins/sqlite-database-integration-loader.php
  test -f /usr/src/wordpress/wp-content/mu-plugins/sqlite-diagnostics.php
  test -f /usr/src/wordpress/wp-content/mu-plugins/sqlite-local-core-update.php
  test -f /usr/src/wordpress/wp-content/mu-plugins/sqlite-select-id-key-fix.php
  test -f /usr/src/wordpress/wp-content/mu-plugins/sqlite-wordpress-performance.php
  test -f /usr/src/wordpress/wp-content/mu-plugins/sqlite-wordpress-smtp.php
  test -f /usr/src/wordpress/tool-update-site-url.php
  test -f /usr/src/wordpress/tool-reset-user-password.php
  test -s "${package}"
  test -s "${package}.sha256"
  test "$(sha256sum "${package}" | awk "{print \$1}")" = "$(cat "${package}.sha256")"
  test "$(stat -c %u "${package}")" = 0
  test "$(stat -c %u "$(dirname "${package}")")" = 0
  test "$(stat -c %a "${package}")" = 444
  test "$(stat -c %a "$(dirname "${package}")")" = 555
  ! grep -Eq "\{WORDPRESS_(VERSION|CORE_PACKAGE_SHA256)\}" /usr/src/wordpress/wp-content/mu-plugins/sqlite-local-core-update.php
  php -l /usr/src/wordpress/wp-content/db.php
  php -l /usr/src/wordpress/wp-content/mu-plugins/sqlite-local-core-update.php
  php -l /usr/src/wordpress/wp-content/mu-plugins/sqlite-wordpress-performance.php
  php -l /usr/src/wordpress/wp-content/mu-plugins/sqlite-wordpress-smtp.php
  php -l /usr/src/wordpress/tool-update-site-url.php
  php -l /usr/src/wordpress/tool-reset-user-password.php
  if [[ "${expected_parser}" == native ]]; then
    test -s /usr/local/lib/php/extensions/wp_mysql_parser.so
  else
    test ! -e /usr/local/lib/php/extensions/wp_mysql_parser.so
  fi
' -- "${core_package}" "${parser_mode}"

package_copy="$(mktemp)"
container_id="$(docker create --platform "${platform}" "${image}")"
cleanup() {
	docker rm -fv "${container_id}" >/dev/null 2>&1 || true
	rm -f "${package_copy}" "${package_copy}.files"
}
trap cleanup EXIT
docker cp "${container_id}:${core_package}" "${package_copy}"
unzip -Z1 "${package_copy}" > "${package_copy}.files"
grep -Fxq 'wordpress/wp-admin/includes/update-core.php' "${package_copy}.files"
grep -Fxq 'wordpress/wp-includes/version.php' "${package_copy}.files"
if grep -q '^wordpress/wp-content/' "${package_copy}.files"; then
	echo "bundled core archive unexpectedly contains wp-content" >&2
	exit 1
fi

# Exercise the rendered plugin against the archive actually packaged in this
# platform image; source-level unit tests cannot catch a failed build-time
# placeholder substitution.
# shellcheck disable=SC2016
docker run --rm --platform "${platform}" \
	--env "EXPECTED_WORDPRESS_VERSION=${wordpress_version}" \
	--entrypoint php "${image}" -r '
  define("ABSPATH", "/tmp/");
  function add_filter($hook, $callback, $priority = 10, $accepted_args = 1) {}
  require "/usr/src/wordpress/wp-content/mu-plugins/sqlite-local-core-update.php";
  if (SQLITE_WORDPRESS_LOCAL_CORE_VERSION !== getenv("EXPECTED_WORDPRESS_VERSION")) {
    fwrite(STDERR, "Rendered local core target does not match the image.\n");
    exit(1);
  }
  if (!sqlite_wordpress_local_core_package_is_valid()) {
    fwrite(STDERR, "Packaged local core archive failed runtime validation.\n");
    exit(1);
  }
  require "/usr/src/wordpress/wp-includes/version.php";
  $bundled_wordpress_version = $wp_version;
  $GLOBALS["wp_version"] = "0.0.0";
  $remote = "https://downloads.wordpress.org/release/wordpress.zip";
  $update = (object) [
    "current" => $bundled_wordpress_version,
    "packages" => (object) ["full" => $remote, "rollback" => $remote],
  ];
  $filtered = sqlite_wordpress_local_core_update_offer((object) ["updates" => [$update]]);
  if ($filtered->updates[0]->packages->full !== SQLITE_WORDPRESS_LOCAL_CORE_PACKAGE
      || $filtered->updates[0]->packages->rollback !== $remote) {
    fwrite(STDERR, "Rendered local core offer did not preserve its package boundary.\n");
    exit(1);
  }
'

# Test the actual entrypoint, including the initial copy and the next startup.
# Do not mount an existing site. Each legacy filename gets a fresh container.
for legacy in .ht.sqlite .ht.sqlite.php; do
	docker run --rm -i --network none --platform "${platform}" \
		--entrypoint bash "${image}" -s -- "${legacy}" <<'MIGRATE'
set -euo pipefail
cd /var/www/html
docker-ensure-installed.sh true
test ! -e wp-content/database/.ht.sqlite
php -r '
  $db = new PDO("sqlite:wp-content/database/" . $argv[1]);
  $db->exec("CREATE TABLE original_site (id INTEGER PRIMARY KEY)");
  $db->exec("INSERT INTO original_site VALUES (42)");
' "$1"
for pass in first restart; do
  current="$(docker-entrypoint-sqlite.sh php -r '
    define("WP_INSTALLING", true);
    $_SERVER["HTTP_HOST"] = "test.invalid";
    require "/var/www/html/wp-load.php";
    $db = $wpdb->get_driver()->get_sqlite_pdo();
    if ((int) $db->query("SELECT id FROM original_site")->fetchColumn() !== 42) {
        throw new RuntimeException("Entrypoint lost the legacy database");
    }
    echo DB_PATH;
  ')"
  test -f "${current}"
  test -f wp-content/database/db-path.php
  test ! -e wp-content/database/.ht.sqlite
  test ! -e "wp-content/database/$1"
  if [[ "${pass}" == first ]]; then
    original="${current}"
  else
    test "${current}" = "${original}"
  fi
done
echo "Entrypoint migration and restart passed for $1"
MIGRATE
done

# wp-load.php redirects an uninstalled site and exits successfully. Install a
# disposable site first, then require an explicit completion line from each
# fresh PHP process. Send fixtures over stdin so remote engines work as well.
# shellcheck disable=SC2016
tar -C "${repo_root}/tests" -cf - image-smoke-install.php image-smoke-wordpress.php \
	image-smoke-site-url.php image-smoke-user-password.php image-smoke-storage.php |
	docker run --rm -i --network none --platform "${platform}" \
		--env HTTP_HOST=test.invalid --env REQUEST_URI=/ --env SERVER_PROTOCOL=HTTP/1.1 \
		"${image}" bash -euo pipefail -c '
  tar -C /tmp -xf -
  run_check() {
    php "/tmp/image-smoke-$1.php" | tee /tmp/smoke-result
    grep -Fxq "$2" /tmp/smoke-result || { echo "$1 did not finish" >&2; exit 1; }
  }
  run_check install "WordPress installation passed"
  run_check wordpress "WordPress runtime passed"
  run_check site-url "site URL recovery image smoke passed"
  run_check user-password "user password reset image smoke passed"
  run_check storage "SQLite storage migration and restart tests passed"
'
