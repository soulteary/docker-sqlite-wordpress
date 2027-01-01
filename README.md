# Docker SQLite WordPress

![](.github/about.jpg)

Run WordPress with SQLite in one container. The image builds on the
[official WordPress image](https://hub.docker.com/_/wordpress) and keeps the
site and its SQLite database in a single mounted directory by default.

[Quick start](#quick-start) · [Local debugging](#local-debugging-with-xdebug) ·
[Upgrades and backups](#volume-and-upgrade-notes) · [Changelog](CHANGELOG.md)

> **Published release** [`2027.01.01-r1`](https://github.com/soulteary/docker-sqlite-wordpress/releases/tag/2027.01.01-r1)
> is available from Docker Hub and GHCR with the same five-platform index.
> Both registries passed [signature, SBOM and provenance verification](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/53017867285).
> Pin the index digest for reproducible deployments.
> `sha256:ae48b4c1c37917b119c373d25852ee38d6645464d5cb57f3a75509e35b92701c`

Get the image from [Docker Hub](https://hub.docker.com/r/soulteary/sqlite-wordpress)
or [GHCR](https://github.com/soulteary/docker-sqlite-wordpress/pkgs/container/sqlite-wordpress).

<!-- release-availability: pending -->
> **Next release** `soulteary/sqlite-wordpress:2027.01.01-r2` adds an optional
> [Xdebug setup](#local-debugging-with-xdebug) to the repository. The published
> images keep the same WordPress and SQLite versions and omit Xdebug.
> Run `docker compose up -d --build` in a fresh checkout to test the candidate.
> The examples below use the last verified release until both registries are ready.

> **Upgrading a legacy site?** If you have `.ht.sqlite.php`, read the
> [legacy database warning](#legacy-database-check) before starting this image.

## Quick Start

Start a new site with either Docker or Compose. If you already have a site,
[back up the full site and its database](#safe-backup-and-restore) before
changing images. [Migrating from MySQL](#deployment-suitability-and-migration-boundary)
requires a separate data migration.

Pull an exact release for reproducible deployments or use the rolling tag
to try the latest verified build.

```bash
# Docker Hub: use latest
docker pull soulteary/sqlite-wordpress
# Docker Hub: use an immutable release
docker pull soulteary/sqlite-wordpress:2027.01.01-r1
# GHCR: use latest
docker pull ghcr.io/soulteary/sqlite-wordpress:latest
# GHCR: use an immutable release
docker pull ghcr.io/soulteary/sqlite-wordpress:2027.01.01-r1
```

Run the published image on the loopback interface at port `8080`.

```bash
docker run --rm -it -p 127.0.0.1:8080:80 \
  -v "$(pwd)/wordpress:/var/www/html" \
  soulteary/sqlite-wordpress:2027.01.01-r1
```

For Docker Compose, use the following service definition.

```yaml
services:

  wordpress:
    image: soulteary/sqlite-wordpress:2027.01.01-r1
    restart: always
    ports:
      # Safe local default. Change this only when intentionally publishing the
      # site through a firewall or TLS reverse proxy.
      - 127.0.0.1:8080:80
    volumes:
      - ./wordpress:/var/www/html
```

Save this example as `docker-compose.yml` in an empty directory and run
`docker compose up -d`. Open [http://127.0.0.1:8080](http://127.0.0.1:8080)
to finish installation. Keep the `./wordpress` directory when recreating
the container. It holds your site files, configuration, uploads and database.

![](.github/ready-to-use.jpg)

## Local debugging with Xdebug

For local PHP breakpoints, build the optional development image from a
fresh checkout. The overlay needs `dev/xdebug/` and both Compose files.
Use a disposable site, since the overlay shares the checkout's entire
`./wordpress` directory. Stop any other container using port 8080 first.

```bash
git clone https://github.com/soulteary/docker-sqlite-wordpress.git
cd docker-sqlite-wordpress
SQLITE_WORDPRESS_BASE_IMAGE=soulteary/sqlite-wordpress:2027.01.01-r1 \
  docker compose -f docker-compose.yml -f docker-compose.xdebug.yml up -d --build
```

This builds `sqlite-wordpress-local:xdebug` with Xdebug 3.5.3. CI tests the
overlay on Linux amd64 and arm64. The five-platform release image omits Xdebug.

1. Finish the WordPress setup at [http://127.0.0.1:8080](http://127.0.0.1:8080).
2. Listen on port 9003 in your IDE. Map `/var/www/html` to the local
   `wordpress` directory and set a breakpoint in `wordpress/index.php`.
3. Add [`?XDEBUG_TRIGGER=1`](http://127.0.0.1:8080/?XDEBUG_TRIGGER=1) to the URL.
   Ordinary requests skip the debugger unless a debug cookie is set.

See the [developer guide](CONTRIBUTING.md#optional-local-debugging-with-xdebug)
for the VS Code example, local builds and switching back to the default image.

## MySQL Parser

The image bundles WordPress `7.2.0` on PHP 8.5/Apache and uses the PHP parser
on all five platforms. The native Rust extension was removed upstream in 3.1.2.

| Linux platform | SQLite Database Integration |
| --- | --- |
| amd64, arm64 | [`v3.2.1`](https://github.com/WordPress/sqlite-database-integration/releases/tag/v3.2.1) |
| arm/v5, arm/v6, arm/v7 | [`v3.1.3`](https://github.com/WordPress/sqlite-database-integration/releases/tag/v3.1.3) |

[Version 3.2 requires 64-bit PHP](https://github.com/WordPress/sqlite-database-integration/releases/tag/v3.2.0).
The 32-bit ARM images keep the previous driver so existing sites can open
their databases. Use a 64-bit image for the new regular expression functions
and the 3.2.1 fixes. Check the version inside your container with
`docker exec <container> printenv SQLITE_DATABASE_INTEGRATION_VERSION`.

## SQLite Diagnostics Page

The image bundles a read-only diagnostics must-use plugin, `sqlite-diagnostics.php`, dropped into `wp-content/mu-plugins/`. It adds a **Tools → SQLite Diagnostics** page (visible to administrators with the `manage_options` capability) that gathers the SQLite runtime state into one place: whether the native `wp_mysql_parser` extension is loaded and which parse path is active, the SQLite version and source id, PHP/architecture and `pdo_sqlite` details, the SQLite drop-in version and database file path/size, and the bundled `sqlite-database-integration` plugin version. It also detects the native lexer and parser independently, reads key PRAGMA values (journal mode, synchronous, page/cache sizes, foreign keys, etc.) from the live site connection, and breaks down on-disk storage into the main file plus its WAL and SHM sidecars and their combined total. The page performs no writes and probes the SQLite version through an in-memory database, so the live site database is never modified.

Check the installed driver and SQLite library with Compose. The expected
result is `wp_mysql_parser=absent` on every supported platform.

```bash
docker compose exec wordpress php -r '
require "/var/www/html/wp-content/mu-plugins/sqlite-database-integration/wp-includes/database/version.php";
printf("PHP=%d-bit driver=%s wp_mysql_parser=%s\n", PHP_INT_SIZE * 8, SQLITE_DRIVER_VERSION,
    extension_loaded("wp_mysql_parser") ? "loaded" : "absent");
$pdo = new PDO("sqlite::memory:");
echo $pdo->query("SELECT sqlite_version()")->fetchColumn(), PHP_EOL;
echo $pdo->query("SELECT sqlite_source_id()")->fetchColumn(), PHP_EOL;
'
```

## SELECT id Key Case Fix

The image also bundles a small companion must-use plugin, `sqlite-select-id-key-fix.php`, dropped into `wp-content/mu-plugins/`. WordPress auto-loads files in the mu-plugins root, so it is always active and cannot be accidentally disabled.

It works around a difference between MySQL and SQLite: MySQL echoes back the identifier casing written in the query (e.g. `SELECT P.id` yields the key `id`), while SQLite returns the real declared column name (e.g. `ID`) for an un-aliased column. That mismatch leaves `$item['id']` / `$row->id` empty in some code paths. The plugin conservatively restores the written casing for safe single-table `SELECT` results (`ARRAY_A` / `OBJECT`), leaving anything it cannot fully reason about untouched.

Verify it is present inside the container:

```bash
docker exec -it <container> ls -l /var/www/html/wp-content/mu-plugins/
```

## Articles

- [WordPress SQLite Docker image packaging details, two years later](https://soulteary.com/2026/08/08/wordpress-sqlite-docker-image-packaging-details-two-years-later.html)
- [WordPress SQLite Docker image packaging details](https://soulteary.com/2024/04/21/wordpress-sqlite-docker-image-packaging-details.html)
- [WordPress farewell to MySQL: Docker SQLite WordPress](https://soulteary.com/2024/04/17/say-goodbye-to-mysql-docker-sqlite-wordpress.html)

## PHP Upload Limits

The image sets `upload_max_filesize=32M` and `post_max_size=40M`. On a default
single-site installation, WordPress reports a 32 MiB upload limit. The larger
request limit leaves room for multipart form data.

To override these defaults, mount a PHP configuration file that loads after
`00-wordpress-uploads.ini`:

```yaml
services:
  wordpress:
    volumes:
      - ./php/uploads.ini:/usr/local/etc/php/conf.d/uploads.ini:ro
```

For example, `php/uploads.ini` can contain:

```ini
upload_max_filesize=64M
post_max_size=80M
```

Recreate the container after changing its mounts or restart it after changing
an existing configuration file. WordPress filters, multisite settings, plugins,
and reverse proxies can impose lower limits. Plugin-specific download limits
are independent of these defaults.

## Page Performance Information

The image includes a disabled-by-default `sqlite-wordpress-performance.php`
must-use plugin. Enable it under **Settings → Page Performance** to show the
server-side page generation time, current PHP memory usage, and peak PHP memory
usage in the WordPress toolbar on both front-end and administration pages. A
compact status row is also added to the bottom of normal public pages.

The footer is visible to public visitors while enabled; the toolbar value is
shown only when the WordPress toolbar itself is visible. Metrics are sampled
near the end of page output, so they describe PHP/WordPress generation work and
do not include network transfer, browser rendering, or later asynchronous
requests.

Container operators can override the administrator setting with the exact
lowercase boolean environment variable
`WORDPRESS_PAGE_PERFORMANCE_ENABLED=true` or
`WORDPRESS_PAGE_PERFORMANCE_ENABLED=false`. While the variable is present, the
setting is read-only in WordPress and its stored value is preserved. Remove the
variable and recreate the container to return control to the administration
page. Invalid values keep the display disabled and raise an administrator
notice.

```yaml
services:
  wordpress:
    environment:
      WORDPRESS_PAGE_PERFORMANCE_ENABLED: "true"
```

## SMTP and OwlMail Integration

The image includes a disabled-by-default `sqlite-wordpress-smtp.php` must-use
plugin. It routes WordPress `wp_mail()` calls through SMTP without requiring a
third-party mail plugin. Administrators can configure it under
**Settings → SMTP**. The page covers the transport state, host, port,
encryption, automatic TLS, authentication, username/password, forced From
identity, and connection timeout.

Each setting may instead be controlled by an environment variable. An
environment value overrides only its matching database-backed field; the page
shows the effective value as read-only and preserves the stored value for use
after the override is removed. Boolean environment values must use the exact
lowercase strings `true` or `false`. Invalid enabled SMTP configuration blocks
`wp_mail()` and emits `wp_mail_failed` instead of silently falling back to PHP
`mail()`.

| Setting | Environment variable | Default |
| --- | --- | --- |
| Enable transport | `WORDPRESS_SMTP_ENABLED` | `false` |
| Host | `WORDPRESS_SMTP_HOST` | `owlmail` |
| Port | `WORDPRESS_SMTP_PORT` | `1025` |
| Encryption | `WORDPRESS_SMTP_ENCRYPTION` (`none`, `tls`, `ssl`) | `none` |
| Automatic TLS | `WORDPRESS_SMTP_AUTO_TLS` | `false` |
| Authentication | `WORDPRESS_SMTP_AUTH` | `false` |
| Username | `WORDPRESS_SMTP_USERNAME` | empty |
| Password | `WORDPRESS_SMTP_PASSWORD` | empty |
| Password file | `WORDPRESS_SMTP_PASSWORD_FILE` | empty |
| From email | `WORDPRESS_SMTP_FROM_EMAIL` | empty |
| From name | `WORDPRESS_SMTP_FROM_NAME` | empty |
| Force From | `WORDPRESS_SMTP_FORCE_FROM` | `false` |
| Connection timeout | `WORDPRESS_SMTP_TIMEOUT` | `10` seconds |

Do not configure `WORDPRESS_SMTP_PASSWORD` and
`WORDPRESS_SMTP_PASSWORD_FILE` together. The file form is preferred for
deployments because a direct password is visible in container environment
metadata. A password entered in the administration page is stored in the
WordPress database and is never rendered back into the form.

### Start with OwlMail

The optional [`docker-compose.owlmail.yml`](./docker-compose.owlmail.yml)
overlay pins OwlMail 0.13.0 on the same private Compose network, persists its
complete `/app/mail`, and publishes only its Web inbox to the host. The SMTP
listener remains private. The overlay declares `owlmail healthcheck` explicitly
for its existing `service_healthy` startup dependency. Upgrading the old 0.5.0 overlay requires stopping
traffic, backing up the complete `owlmail-mail` volume and any external Relay
state, and rehearsing on an isolated copy with real outbound delivery disabled.
See [0.13.0 compatibility and rollback](https://github.com/soulteary/owlmail/blob/v0.13.0/docs/en/Release-0.13.0.md#upgrade-compatibility-and-rollback): delivery is at least once; rollback restores the old image and matching complete backup, not shared writable state. Verify readiness, an actual WordPress SMTP capture, attachment reads and container recreation after upgrading:

```bash
docker compose \
  -f docker-compose.yml \
  -f docker-compose.owlmail.yml \
  up -d
```

Open WordPress at `http://localhost:8080`, visit **Settings → SMTP**, and enable
SMTP. The stored defaults already target `owlmail:1025` with encryption,
automatic TLS, and authentication disabled. View captured messages at
`http://localhost:1080`.

For a fully environment-controlled OwlMail start, export the fields forwarded
by the overlay and recreate the WordPress container:

```bash
export WORDPRESS_SMTP_ENABLED=true
export WORDPRESS_SMTP_HOST=owlmail
export WORDPRESS_SMTP_PORT=1025
export WORDPRESS_SMTP_ENCRYPTION=none
export WORDPRESS_SMTP_AUTO_TLS=false
export WORDPRESS_SMTP_AUTH=false
docker compose \
  -f docker-compose.yml \
  -f docker-compose.owlmail.yml \
  up -d --force-recreate
```

Send a test message through the real WordPress mail path:

```bash
docker compose \
  -f docker-compose.yml \
  -f docker-compose.owlmail.yml \
  exec wordpress php -r \
  'require "/var/www/html/wp-load.php"; exit(wp_mail("test@example.com", "OwlMail test", "Hello from WordPress") ? 0 : 1);'
```

OwlMail's incoming SMTP username/password settings are not currently an access
control boundary. The overlay therefore does not publish port `1025` to the
host. Keep it on a trusted private network; protect the Web inbox separately
when it is exposed beyond loopback. For real delivery, configure a trusted
outbound SMTP service and TLS/authentication settings rather than exposing the
OwlMail listener publicly.

## Image Versions and Supply-chain Evidence

Image releases use CalVer such as `2026.11.11-r1`; WordPress and SQLite
Integration keep their own component versions. Exact `YYYY.MM.DD-rN` tags are
immutable, while the date-only tag and `latest` are verified mutable aliases.
Pin an exact tag or manifest digest in production. See
[VERSIONING.md](./VERSIONING.md) for the complete policy.

Every successfully published container release includes an SPDX SBOM,
maximum-mode SLSA provenance, the source commit in OCI
`org.opencontainers.image.revision`, and a keyless Sigstore signature on each
Docker Hub and GHCR manifest. Verification commands and the expected GitHub
Actions identity are documented in
[RELEASING.md](./RELEASING.md). The repository and bundled-component license
inventory is in [LICENSES.md](./LICENSES.md).

## Deployment Suitability and Migration Boundary

This image is intended for new WordPress installations and sites that already
use SQLite. It is **not** a MySQL or MariaDB migration tool. Pointing an existing
MySQL-backed WordPress volume at this image does not copy its database; the
SQLite integration starts from a separate SQLite database. Migrate the content
with a dedicated, verified migration workflow before switching images.

SQLite supports concurrent readers but only one writer at a time. It is a good
fit for local development and many small or read-heavy sites, but MySQL or
MariaDB may be more appropriate for workloads with sustained concurrent writes.
Before production use, test the expected traffic, themes, plugins, scheduled
jobs, and backup/restore procedure. See the upstream
[`sqlite-database-integration` production and migration guidance](https://github.com/WordPress/sqlite-database-integration/blob/v3.2.1/packages/plugin-sqlite-database-integration/readme.txt)
for the underlying compatibility boundary.

## Emergency Site URL Recovery Tool

The image includes `/tool-update-site-url.php` for recovering a site after an
incorrect domain, scheme, port, or subdirectory was saved in WordPress. The
standalone page remains reachable even when the normal site or `wp-admin`
redirects to the old address. It updates both settings in one SQLite
transaction:

- **WordPress Address (URL)** → the `siteurl` option (where WordPress core files
  are located).
- **Site Address (URL)** → the `home` option (the public visitor-facing URL).

This is an access-recovery tool, not a complete domain-migration utility. It
does not rewrite links in posts, serialized plugin data, media URLs, theme
settings, redirects, CDN configuration, or reverse-proxy rules. Complete those
changes separately after access to WordPress has been restored.

### Security model

The endpoint is disabled by default and returns `404 Not Found` unless both of
these independent conditions are met:

1. `WORDPRESS_SITE_URL_UPDATE_TOOL_ENABLED` is set to the exact lowercase value
   `true`.
2. Exactly one strong recovery credential is configured.

Values such as `1`, `yes`, or `TRUE` do not enable the tool. A Docker secret is
preferred for the token so it does not appear in `docker inspect` output.
Choose exactly one of these credential sources:

| Variable | Minimum length | Notes |
| --- | ---: | --- |
| `WORDPRESS_SITE_URL_UPDATE_TOKEN_FILE` | 32 characters | Preferred. Reads a Docker secret or mounted file. |
| `WORDPRESS_SITE_URL_UPDATE_PASSWORD` | 24 characters | Direct password; visible in container environment metadata. Use a generated value or long passphrase. |

The generic variable `PASSWORD` is intentionally ignored to avoid collisions
with unrelated software. Configure either TOKEN_FILE for a file-backed token or
PASSWORD for a direct environment value; do not configure both supported
sources at the same time.

Authentication is globally throttled across all PHP workers. Five failed
credentials within 15 minutes lock the endpoint for 15 minutes and return
`429 Too Many Requests`. A correct credential reserves one operation for five
minutes so concurrent requests cannot reuse it. Immediately before the SQLite
write, that authorization is permanently consumed: the current PHP worker sets
`WORDPRESS_SITE_URL_UPDATE_TOOL_ENABLED=false`, removes its credential values,
and writes a one-shot state file beside the SQLite database. Other workers and
container restarts continue returning `404`, even though an application cannot
rewrite Docker's configured environment.

The global lock prevents distributed guessing without trusting forwarded IP
headers, but an exposed attacker could deliberately trigger the temporary
lockout. Keep the endpoint on a private network or IP allowlist and add reverse
proxy rate limiting when it must be internet-reachable. Always use TLS outside
the local machine.

The examples below bind the recovery endpoint to `127.0.0.1`. If it must pass
through a reverse proxy, restrict this exact path by source IP, disable proxy
caching, preserve POST requests, and forward the original `Host` and
`X-Forwarded-Proto` headers. Do not publish the endpoint directly on every host
interface merely to complete a repair.

### Preferred TOKEN_FILE example

Create a random token file:

```bash
mkdir -p secrets
openssl rand -hex 32 > secrets/site-url-update-token
chmod 600 secrets/site-url-update-token
```

```yaml
services:

  wordpress:
    image: soulteary/sqlite-wordpress:2027.01.01-r1
    ports:
      - 127.0.0.1:8080:80
    environment:
      WORDPRESS_SITE_URL_UPDATE_TOOL_ENABLED: "true"
      WORDPRESS_SITE_URL_UPDATE_TOKEN_FILE: /run/secrets/site-url-update-token
    secrets:
      - site-url-update-token
    volumes:
      - ./wordpress:/var/www/html

secrets:
  site-url-update-token:
    file: ./secrets/site-url-update-token
```

### PASSWORD Compose example

`WORDPRESS_SITE_URL_UPDATE_PASSWORD` is intended only for short-lived local or
otherwise network-restricted recovery. Generate and export a fresh value rather
than committing it to Compose or `.env`:

```bash
export WORDPRESS_SITE_URL_UPDATE_PASSWORD="$(openssl rand -base64 24)"
```

```yaml
services:

  wordpress:
    image: soulteary/sqlite-wordpress:2027.01.01-r1
    ports:
      - 127.0.0.1:8080:80
    environment:
      WORDPRESS_SITE_URL_UPDATE_TOOL_ENABLED: "true"
      WORDPRESS_SITE_URL_UPDATE_PASSWORD: "${WORDPRESS_SITE_URL_UPDATE_PASSWORD:?export a recovery password first}"
    volumes:
      - ./wordpress:/var/www/html
```

The repository's [`docker-compose.yml`](./docker-compose.yml) contains the same
PASSWORD settings with safe disabled/empty defaults and commented TOKEN_FILE
alternatives. Because direct passwords appear in `docker inspect`, prefer the
TOKEN_FILE example for shared hosts.

### docker run examples

For TOKEN_FILE, mount the generated file read-only and publish the endpoint only
on the loopback interface:

```bash
docker run --rm -it \
  --name sqlite-wordpress-recovery \
  --publish 127.0.0.1:8080:80 \
  --volume "$(pwd)/wordpress:/var/www/html" \
  --volume "$(pwd)/secrets/site-url-update-token:/run/secrets/site-url-update-token:ro" \
  --env WORDPRESS_SITE_URL_UPDATE_TOOL_ENABLED=true \
  --env WORDPRESS_SITE_URL_UPDATE_TOKEN_FILE=/run/secrets/site-url-update-token \
  soulteary/sqlite-wordpress:2027.01.01-r1
```

For PASSWORD, export a fresh value and pass only the variable name so the shell
does not place the secret directly in the command arguments:

```bash
export WORDPRESS_SITE_URL_UPDATE_PASSWORD="$(openssl rand -base64 24)"
docker run --rm -it \
  --name sqlite-wordpress-recovery \
  --publish 127.0.0.1:8080:80 \
  --volume "$(pwd)/wordpress:/var/www/html" \
  --env WORDPRESS_SITE_URL_UPDATE_TOOL_ENABLED=true \
  --env WORDPRESS_SITE_URL_UPDATE_PASSWORD \
  soulteary/sqlite-wordpress:2027.01.01-r1
```

After the update, stop this temporary container and start the normal deployment
without the enable switch or recovery credential. That disabled start performs
the documented cleanup.

### Recovery workflow and automatic shutdown

1. Back up `wp-content/database/`.
2. Configure the exact enable value `true` and exactly one credential, then
   recreate the container.
3. Open `http://localhost:8080/tool-update-site-url.php`. Enter the credential
   and both new addresses. The credential is accepted only in the POST body;
   never append it to the URL.
4. Verify both the public site and `wp-admin` at their new addresses. The first
   authenticated write attempt consumes the authorization and automatically
   hides the endpoint. This remains true even if the database update reports an
   error, so inspect the container logs and current option values before doing
   anything else.
5. Remove `WORDPRESS_SITE_URL_UPDATE_TOOL_ENABLED` and the selected credential
   from Compose, then recreate the container. This disabled start clears the
   internal used-state file while keeping the endpoint disabled.

To deliberately rearm the tool later, first start the container once with the
enable setting removed or set to `false`. Then configure a new credential, set
the exact value `true`, and recreate it again. Merely restarting with the same
enabled configuration never clears a consumed authorization.

The managed authorization state consists of
`wp-content/database/.ht.site-url-update-tool-state` and its stable `.lock`
file. Do not delete, edit, replace, or restore either file while the endpoint is
enabled; the entrypoint removes both safely during the documented disabled
start. A missing or malformed member of an existing state pair fails closed.

### Accepted URL rules

| Rule | Accepted examples / behavior |
| --- | --- |
| Absolute HTTP(S) URL | `https://example.com`, `http://localhost:8080` |
| Maximum length | 2048 bytes per submitted address. |
| Optional port or subdirectory | `https://example.com:8443/wordpress`; explicit ports must be between 1 and 65535. |
| Local and private hosts | Localhost, private IPv4, and bracketed IPv6 addresses are accepted. |
| Internationalized hostnames | Use their ASCII/Punycode form. |
| Trailing slash | Removed before the option is stored. |
| Rejected components | Embedded username/password, query string, fragment, leading, trailing, or internal whitespace, control characters, backslash, or `.` / `..` path segments. |

Both fields are required even when their values are identical. Use different
values only when WordPress core is installed in a subdirectory, for example
`siteurl=https://example.com/wordpress` and `home=https://example.com`.

### Troubleshooting

Check detailed server-side errors with `docker compose logs wordpress`. The
endpoint intentionally avoids returning sensitive configuration details.

| HTTP status | Meaning | Action |
| ---: | --- | --- |
| `404` | Disabled, missing credential, or one-shot authorization already used. | Check the exact enable value and follow the deliberate rearm sequence if a previous attempt consumed it. |
| `403` | Invalid credential before the failure threshold. | Check the selected TOKEN_FILE or PASSWORD source; do not configure both sources. |
| `405` | Unsupported request method. | Open with GET and submit the form with POST. |
| `409` | Another authenticated request is active, Multisite is enabled, or `WP_HOME` / `WP_SITEURL` overrides the database. | Wait for the active request, or correct the unsupported WordPress configuration. |
| `422` | A submitted URL failed validation. | Apply the accepted URL rules above and submit both fields again. |
| `429` | Five failed credentials triggered the 15-minute global lockout. | Wait for `Retry-After`, inspect logs, and restrict network access before retrying. |
| `500` | The update or one-shot state transition failed; the authorization may already have been consumed. | Inspect logs and both option values, confirm whether the endpoint now returns 404, then deliberately rearm only if another attempt is required. |
| `503` | Invalid credential configuration, unreadable state/database directory, or missing WordPress runtime. | Check logs, file mounts, permissions, and mutually exclusive credential settings. |

The tool intentionally refuses WordPress Multisite installations. It also
refuses to write when `WP_HOME` or `WP_SITEURL` is defined in `wp-config.php`,
because those constants override the database values; update or remove the
constants instead.

If WordPress still redirects to the old address after a successful update,
check `WP_HOME` / `WP_SITEURL`, page and object caches, CDN or proxy redirects,
and forwarded `Host` / `X-Forwarded-Proto` headers. The recovery tool changes
only the two database options and cannot repair content URLs or external proxy
configuration.

## Emergency User Password Reset Tool

The image also includes `/tool-reset-user-password.php` for local account
recovery when no administrator can sign in. Once explicitly enabled, the page
loads the single-site WordPress user list into a dropdown (login name and
display name), accepts a new password plus confirmation, and resets the
selected account. It does not display email addresses or existing password
hashes.

The endpoint is disabled by default and returns `404 Not Found` unless
`WORDPRESS_USER_PASSWORD_RESET_TOOL_ENABLED` is exactly `true` and exactly one
independent recovery credential is configured:

| Variable | Minimum length | Notes |
| --- | ---: | --- |
| `WORDPRESS_USER_PASSWORD_RESET_TOKEN_FILE` | 32 characters | Preferred Docker secret or mounted token file. |
| `WORDPRESS_USER_PASSWORD_RESET_PASSWORD` | 24 characters | Direct recovery credential, visible in container metadata. |

It uses the same protection model as the site URL tool: five invalid recovery
credentials in 15 minutes cause a global 15-minute lockout, only one reset may
run at a time, and the first authenticated write attempt consumes the one-shot
authorization before changing SQLite. The user account's new password must be
12–4096 characters and invalidates its existing WordPress login sessions.

For a short-lived loopback-only reset using the direct credential mode:

```bash
export WORDPRESS_USER_PASSWORD_RESET_PASSWORD="$(openssl rand -base64 24)"
export WORDPRESS_USER_PASSWORD_RESET_TOOL_ENABLED=true
docker compose up -d --force-recreate
```

Then open `http://localhost:8080/tool-reset-user-password.php`, choose the user,
enter and confirm the new account password, and submit the recovery credential.
After verifying the new login, remove both environment variables and recreate
the container. This disabled start safely removes
`wp-content/database/.ht.user-password-reset-tool-state` and its `.lock` file,
rearming a future recovery cycle without exposing the endpoint.

For shared hosts, use a new file containing `openssl rand -hex 32`, mount it
read-only, and set `WORDPRESS_USER_PASSWORD_RESET_TOKEN_FILE` instead of the
direct recovery password. Keep the endpoint bound to loopback or restricted by
a TLS reverse proxy and source-IP allowlist while enabled. The tool intentionally
refuses Multisite installations.

## Volume and Upgrade Notes

Stop the site and back up the full document root and database volume before
changing images. The v3 integration
requires a non-empty `DB_NAME` in custom `wp-config.php` files and uses WAL
journaling by default, so the database's `-wal` and `-shm` sidecar files must
remain on the same persistent volume as the main SQLite file.

### Legacy database check

Before upgrading, stop the site and back up the complete document root and
database volume. Inspect `wp-content/database/` offline.
If the site uses default storage and the only legacy database is
`.ht.sqlite.php` with no valid `db-path.php` pointing to an existing database,
keep the last working installation intact. Both `2026.11.26-r1` and
`2026.12.26-r1` can create an empty `.ht.sqlite` that takes priority over
`.ht.sqlite.php` during migration. WordPress may then show the installation
screen even though the original data remains.

Starting with `2026.12.26-r2`, the image leaves database creation to the
driver. It can migrate either legacy filename when only one is present.
It does not pick a different database when a valid path record exists,
or merge previously diverged databases.

If the installation screen unexpectedly appears, stop the container.
**Do not rerun the installer or delete any files.** Preserve both databases, the path record and all sidecars. Check
where `db-path.php` points and verify the expected site data on an isolated
copy. Roll back with the last working image and its matching backup.

SQLite Integration 3.1 and later migrate a single default legacy database
into a randomized directory under `wp-content/database/`, recorded
in `wp-content/database/db-path.php`. Persist and back up the entire database
directory, including the path record and WAL/SHM sidecars. Backup tools should
read `DB_PATH` after WordPress loads instead of assuming a fixed filename.

For an explicit database location, define `DB_PATH` in `wp-config.php` as an
absolute file path outside the web root, on a persistent volume writable by
PHP. Changing `DB_PATH` does not move an existing database. `DB_DIR` and
`DB_FILE` are deprecated; conflicting legacy constants produce warnings,
and relative paths are rejected.

### Updating Core in a Persistent Document Root

Mounting all of `/var/www/html` persists WordPress core as well as content. The
official WordPress entrypoint seeds core only when that directory is empty, so
pulling a newer container image does **not** overwrite core in an initialized
volume.

This image keeps that non-destructive behavior. At build time it creates a
deterministic, no-content core ZIP from the exact pinned WordPress base and
stores it read-only under `/usr/src/wordpress-upgrades/`. The managed
`sqlite-local-core-update.php` must-use plugin validates the archive's embedded
SHA-256 and, when WordPress's normal update offer targets exactly that bundled
version, replaces its download package with a private temporary copy of the
local archive. The standard `Core_Upgrader` still performs the update and its
normal checks; `wp-content` is never included in the archive.

Stable versions that differ only by trailing
zero components are treated as equivalent. For the 7.2.0 image, an offer for `7.2.0` resolves to
`/usr/src/wordpress-upgrades/wordpress-7.2.0-no-content.zip`. Pre-release and
non-numeric version offers are never redirected to a local package.

After changing the image, back up the full site and database, recreate the
container, then run the usual update from **Dashboard → Updates** or WP-CLI.
The integration never downgrades a newer installation, never redirects rollback
packages, and leaves WordPress.org's package URL unchanged if the local archive
is missing or fails validation. To require remote packages instead, set the
exact value:

```yaml
environment:
  WORDPRESS_LOCAL_CORE_UPDATE_ENABLED: "false"
```

Any other explicit value fails closed. Merely starting the new container never
rewrites persisted core; the operator still initiates the normal WordPress
upgrade, keeping backups and maintenance timing under deployment control.

### Safe Backup and Restore

The commands below cover only `wp-content/database/` inside the document
root mount. Check **Tools → SQLite Diagnostics → Database file** on the
working site before stopping it. If `DB_PATH` points elsewhere or the
database has its own mount, back up and restore that volume separately,
including the active database and its `-wal` and `-shm` files. Keep a matching
copy of `wp-config.php` and the full site.

Do not copy only the main SQLite file while WordPress is running. Stop the
container first so the database and its WAL sidecars form one consistent
snapshot. Run the archive helper as container root: the entrypoint makes the
database and recovery state readable by `www-data`, so an unprivileged host
user cannot reliably archive every file from a bind mount. The helper reserves
the requested filename across containers, writes and verifies the archive in
that reservation, and publishes it with an atomic no-overwrite hard link.

For the repository's default `./wordpress` bind mount:

```bash
mkdir -p backups
backup_name="wordpress-database-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
docker compose stop wordpress &&
docker run --rm --user 0:0 \
  --entrypoint bash \
  --mount type=bind,source="$(pwd)/wordpress",target=/source,readonly \
  --mount type=bind,source="$(pwd)/backups",target=/backup \
  --env "BACKUP_NAME=${backup_name}" \
  soulteary/sqlite-wordpress:2027.01.01-r1 \
  -Eeuo pipefail -c '
    [[ -n "${BACKUP_NAME}" && "${BACKUP_NAME}" != */* ]]
    archive="/backup/${BACKUP_NAME}"
    reservation="/backup/.${BACKUP_NAME}.reserve"
    temporary="${reservation}/archive.tar.gz"
    mkdir -- "${reservation}"
    cleanup() {
      rm -f -- "${temporary}"
      rmdir -- "${reservation}" 2>/dev/null || true
    }
    trap cleanup EXIT
    test ! -e "${archive}" && test ! -L "${archive}"
    tar -C /source/wp-content -czf "${temporary}" database
    tar -tzf "${temporary}" >/dev/null
    ln -- "${temporary}" "${archive}"
    cleanup
    trap - EXIT
  ' &&
docker compose start wordpress
```

For a named volume, replace `<wordpress-volume>` with the volume mounted at
`/var/www/html`:

```bash
mkdir -p backups
wordpress_volume="replace-with-your-wordpress-volume-name"
backup_name="wordpress-database-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
docker compose stop wordpress &&
docker run --rm --user 0:0 \
  --entrypoint bash \
  --mount "type=volume,source=${wordpress_volume},target=/source,readonly" \
  --mount type=bind,source="$(pwd)/backups",target=/backup \
  --env "BACKUP_NAME=${backup_name}" \
  soulteary/sqlite-wordpress:2027.01.01-r1 \
  -Eeuo pipefail -c '
    [[ -n "${BACKUP_NAME}" && "${BACKUP_NAME}" != */* ]]
    archive="/backup/${BACKUP_NAME}"
    reservation="/backup/.${BACKUP_NAME}.reserve"
    temporary="${reservation}/archive.tar.gz"
    mkdir -- "${reservation}"
    cleanup() {
      rm -f -- "${temporary}"
      rmdir -- "${reservation}" 2>/dev/null || true
    }
    trap cleanup EXIT
    test ! -e "${archive}" && test ! -L "${archive}"
    tar -C /source/wp-content -czf "${temporary}" database
    tar -tzf "${temporary}" >/dev/null
    ln -- "${temporary}" "${archive}"
    cleanup
    trap - EXIT
  ' &&
docker compose start wordpress
```

Restore only while the container is stopped. Keep the current directory as a
recoverable rollback copy instead of deleting it:

```bash
backup_name="replace-with-your-backup.tar.gz"
docker compose stop wordpress &&
docker run --rm --user 0:0 \
  --entrypoint bash \
  --mount type=bind,source="$(pwd)/wordpress",target=/source \
  --mount type=bind,source="$(pwd)/backups",target=/backup,readonly \
  --env "BACKUP_NAME=${backup_name}" \
  soulteary/sqlite-wordpress:2027.01.01-r1 \
  -Eeuo pipefail -c '
    [[ -n "${BACKUP_NAME}" && "${BACKUP_NAME}" != */* ]]
    archive="/backup/${BACKUP_NAME}"
    content=/source/wp-content
    previous="${content}/database.before-restore"
    test -s "${archive}"
    tar -tzf "${archive}" >/dev/null
    test ! -e "${previous}"
    mv -- "${content}/database" "${previous}"
    restored=false
    rollback() {
      if [[ "${restored}" != true ]]; then
        rm -rf -- "${content}/database"
        mv -- "${previous}" "${content}/database"
      fi
    }
    trap rollback EXIT
    tar -C "${content}" -xzf "${archive}"
    test -d "${content}/database"
    restored=true
    trap - EXIT
  ' &&
docker compose up -d
```

For a named volume, use the same image to retain the current database as a
rollback directory before extracting the archive:

```bash
wordpress_volume="replace-with-your-wordpress-volume-name"
backup_name="replace-with-your-backup.tar.gz"
docker compose stop wordpress &&
docker run --rm --user 0:0 \
  --entrypoint bash \
  --mount "type=volume,source=${wordpress_volume},target=/source" \
  --mount type=bind,source="$(pwd)/backups",target=/backup,readonly \
  --env "BACKUP_NAME=${backup_name}" \
  soulteary/sqlite-wordpress:2027.01.01-r1 \
  -Eeuo pipefail -c '
    [[ -n "${BACKUP_NAME}" && "${BACKUP_NAME}" != */* ]]
    archive="/backup/${BACKUP_NAME}"
    content=/source/wp-content
    previous="${content}/database.before-restore"
    test -s "${archive}"
    tar -tzf "${archive}" >/dev/null
    test ! -e "${previous}"
    mv -- "${content}/database" "${previous}"
    restored=false
    rollback() {
      if [[ "${restored}" != true ]]; then
        rm -rf -- "${content}/database"
        mv -- "${previous}" "${content}/database"
      fi
    }
    trap rollback EXIT
    tar -C "${content}" -xzf "${archive}"
    test -d "${content}/database"
    restored=true
    trap - EXIT
  ' &&
docker compose up -d
```

After a restore, verify the database through the active WordPress SQLite driver:

```bash
docker compose exec wordpress php -r '
require "/var/www/html/wp-load.php";
$pdo = $GLOBALS["wpdb"]->get_driver()->get_sqlite_pdo();
$result = $pdo->query("PRAGMA integrity_check")->fetchColumn();
fwrite(STDOUT, $result . PHP_EOL);
exit("ok" === $result ? 0 : 1);
'
```

Backups include the recovery tool's internal state files. After restoring or
cloning a volume, keep the tool disabled during the first container start so its
one-shot state is safely reset before any future recovery session.

These examples protect the SQLite database only. Back up uploads, themes,
plugins, and custom configuration separately when a full site restore is
required.

### SQLite Database Integration 3.0 Compatibility

Custom configurations should also review the upstream
[`3.0.0` breaking changes](https://github.com/WordPress/sqlite-database-integration/blob/v3.0.0/packages/plugin-sqlite-database-integration/readme.txt).
In particular, `WP_SQLITE_AST_DRIVER` and `DATABASE_ENGINE` were removed;
`DATABASE_TYPE`, `FQDBDIR`, and `FQDB` are deprecated; and integrations that
used the old driver classes or `$GLOBALS['@pdo']` must move to the public v3
driver APIs. These considerations apply to custom `wp-config.php` files and
plugins; the image's bundled defaults already use the v3 layout.

This image is **self-healing**: its entrypoint reconciles the SQLite drop-in
(`wp-content/db.php`) and the SQLite must-use plugins into the live document
root on **every** container start, regardless of the mounted volume's state.

This matters because the stock WordPress entrypoint only seeds a mounted volume
from the image's `/usr/src/wordpress` when the volume looks empty (missing
`index.php` / `wp-includes/version.php`). An **old, already-initialized**
`./wordpress` volume (for example one created by a previous image version, or a
reused named volume) would otherwise **never** receive the SQLite drop-in, so
WordPress would fall back to MySQL and show "Error establishing a database
connection". The bundled entrypoint fixes this by copying `db.php` and the
SQLite mu-plugins in on start when they are missing or stale — no manual volume
reset is required when upgrading.

Verify the SQLite drop-in is present inside the container:

```bash
docker exec -it <container> ls -l /var/www/html/wp-content/db.php
```

## Contributing

Contributions are welcome! Please read the [Contributing Guide](./CONTRIBUTING.md) and the [Code of Conduct](./CODE_OF_CONDUCT.md) before getting started.

## Security

Found a security issue? Please review our [Security Policy](./SECURITY.md) and report it privately instead of opening a public issue.
