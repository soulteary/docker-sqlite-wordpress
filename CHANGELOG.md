# Changelog

## [Unreleased]

## [2027.01.01-r2] - 2027-01-01

### Local development

- Add an optional Xdebug 3.5.3 Compose overlay for PHP breakpoints. Thanks to
  [@kingma-sbw](https://github.com/kingma-sbw) for the proposal in
  [#70](https://github.com/soulteary/docker-sqlite-wordpress/pull/70).
  [#73](https://github.com/soulteary/docker-sqlite-wordpress/pull/73) builds a
  separate local image, verifies the Xdebug download and tests the overlay
  on Linux amd64 and arm64.
- Trigger a debugging session with `?XDEBUG_TRIGGER=1`. The IDE listens on
  port 9003. Switching modes preserves the full `./wordpress` mount.
  See the [setup guide](https://github.com/soulteary/docker-sqlite-wordpress/blob/2027.01.01-r2/CONTRIBUTING.md#optional-local-debugging-with-xdebug).

### Compatibility and upgrades

The published images omit Xdebug. WordPress 7.2.0, PHP 8.5/Apache and SQLite
Database Integration 3.2.1 on 64-bit PHP and 3.1.3 on 32-bit ARM are unchanged
from `2027.01.01-r1`. This revision requires no database migration from r1.

For a live site, stop writes and back up the full site and active database
directory, including `db-path.php`, WAL/SHM files and any external mounts.
To roll back, restore the matching snapshot with the previous image.

### Release status

- Docker Hub and GHCR share the five-platform index
  `sha256:548e869c65b3deb63593ce0355f046fc157515b27c1b6580b8af078f7fcca00e`.
- [Release verification](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/53132348838)
  checked both signatures and the SPDX SBOM and SLSA provenance for each platform.
  [Alias promotion](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/53132817220)
  updated `2027.01.01` and `latest` in both registries.
- Image source [`d2a2923a4cbf`](https://github.com/soulteary/docker-sqlite-wordpress/commit/d2a2923a4cbfd0404c26dc29f6cd5f882d129bd6).

## [2027.01.01-r1] - 2027-01-01

### Changes

- Upgrade WordPress to 7.2.0 on the official PHP 8.5 Apache image and refresh
  the pinned multi-platform digest. Keep SQLite Database Integration 3.2.1 for
  64-bit PHP and 3.1.3 for 32-bit ARM.
- Refresh CI recipes and pin the Docker and signing Actions to verified
  upstream commits. Validate the release with Go 1.27.5.

### Upgrade and rollback

Stop writes and back up the full site, active database directory and any
external mounts, including db-path.php and WAL/SHM files. Keep a consistent
copy of the old image and data before upgrading WordPress core. To roll back,
restore the full matching snapshot with the previous image.

### Release status

- Docker Hub and GHCR share the five-platform index
  `sha256:ae48b4c1c37917b119c373d25852ee38d6645464d5cb57f3a75509e35b92701c`.
- [Release verification](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/53017867285)
  checked the signatures, SBOM and provenance.
  [Alias promotion](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/53018461505)
  updated the date and `latest` tags at publication.
- Image source [`f24bcea9f0fe`](https://github.com/soulteary/docker-sqlite-wordpress/commit/f24bcea9f0fe9e0114b21977c81016852556006a).

## [2026.12.26-r2] - 2026-12-26

### Fixed

- Stop creating an empty `.ht.sqlite` in the image and on startup. During
  first migration this file could take precedence over a site's existing
  `.ht.sqlite.php` and make WordPress show the installer.
- Exercise both legacy filenames through the actual entrypoint twice.
  Install an isolated WordPress site for runtime and recovery checks and
  require explicit completion markers. An installation redirect can otherwise
  end a PHP test early with a successful exit code.
- Check the driver pins for both PHP widths, run image tests when any smoke
  fixture changes, and clarify diagnostics, external database backups and
  Compose recovery examples.

### Upgrade

- Stop the site and back up the full document root, the active database
  directory, `db-path.php` and WAL/SHM files, including any external mounts.
- If an earlier upgrade already opened an empty database, preserve all files.
  Do not run the installer. Check the path record and site content on a copy.
  This update prevents the initial conflict and does not merge databases or
  override an existing valid path. Roll back only with a known working image
  and its matching backup.
- WordPress 7.1.5, PHP 8.5.13 and the SQLite integration versions are unchanged
  from r1 (3.2.1 on amd64/arm64, 3.1.3 on ARMv5/v6/v7).

### Release status

- Docker Hub and GHCR publish the same five-platform index at
  `sha256:783668c3c6586e00cd310599d912b6dfc8cfb0cec6b88d3ff13beaf48020d87e`.
- [Release verification](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/51842237880) checked the SPDX SBOM and SLSA provenance for each platform and verified both signatures.
- [Alias promotion](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/51842741932) updated `2026.12.26` and `latest` in both registries.
- Image source [`d4febde74549`](https://github.com/soulteary/docker-sqlite-wordpress/commit/d4febde7454936b87e14a57271c3221c3958df23).

## [2026.12.26-r1] - 2026-12-26

### Changed

- Update amd64 and arm64 from SQLite Database Integration 3.1.3 to
  [3.2.1](https://github.com/WordPress/sqlite-database-integration/releases/tag/v3.2.1).
  This adds MySQL regular expression functions, improves binary dump imports,
  and fixes literal `[` in `LIKE BINARY` and multi-table deletes with outer joins.
  WordPress setup now skips SQLite storage initialization on `setup-config.php`.
- Keep ARMv5, ARMv6 and ARMv7 on 3.1.3 because
  [3.2 requires 64-bit PHP](https://github.com/WordPress/sqlite-database-integration/releases/tag/v3.2.0).
  These images do not include the 3.2 features or fixes.
- Refresh the official WordPress 7.1.5 / PHP 8.5.13 Apache image digest.
  Verify the driver version, metadata and SQL behavior in platform smoke tests.

### Upgrade

- Back up the complete document root and SQLite directory, including
  `db-path.php`, WAL and SHM files, before recreating the container.
- The entrypoint refreshes the SQLite integration in existing volumes.
  This release does not change the bundled WordPress core version.
- For rollback, restore the matching backup and previous exact image.

### Release status

- Docker Hub and GHCR publish the same five-platform index at
  `sha256:18fbb505736ac73e83022d3aa3fa8b813f4de277cba2cc917d763ccd4aaccb40`.
- [Release verification](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/51839103782) checked each platform's SPDX SBOM and SLSA provenance and verified both signatures.
- [Alias promotion](https://github.com/soulteary/docker-sqlite-wordpress/actions/runs/51839576219) updated `2026.12.26` and `latest` in both registries.
- Image source [`ae83b8fb3ba7`](https://github.com/soulteary/docker-sqlite-wordpress/commit/ae83b8fb3ba762204c97b2483493b7720671b62c).

## [2026.11.26-r1] - 2026-11-26

### Changed

- Rebuild against the pinned official PHP 8.5.13 Apache base digest.
- Keep WordPress 7.1.5, SQLite Database Integration 3.1.3 and all five runtime platforms.
- Refresh CI and release Actions dependencies.

### Upgrade

- Back up the document root and SQLite database with WAL/SHM sidecars, then recreate the container.
- Existing full-docroot volumes need a separate WordPress core update through the standard updater.
- Restore the previous exact image and backup to roll back.

### Release status

- Published matching Docker Hub and GHCR indexes at `sha256:622f0892a27f9fbe3f458de229e6fd2b4dcc45e6528d409377d7978e796b4991`.
- Verified Linux amd64, arm64, ARMv5, ARMv6 and ARMv7, source annotations,
  per-platform SBOM/provenance and both registry signatures.
- Date and latest alias promotion passed. Image source: `3f33a9185265243c57fcc3f12a099da20d6a55f3`.


## [2026.11.19-r1] - 2026-11-19

### Security

- Update the source image to WordPress 7.1.5, including the November 18
  security fixes, while retaining PHP 8.5 and SQLite Database Integration 3.1.3.
- Refresh the pinned official WordPress 7.1.5 / PHP 8.5 Apache base manifest.
- Inspect upstream Apache modules in CI and reject an enabled HTTP/2 module
  in the default Apache configuration.

### Upgrade notes

- The GitHub Release exists for this historical version; verify its registry artifacts before deployment.
- Back up the complete site and SQLite database directory, including WAL/SHM
  sidecars, then recreate the container.
- An existing full-docroot volume retains its installed WordPress core until
  the normal updater applies the matching bundled 7.1.5 package.
- CVE-2026-119618 affects Apache mod_http2; the default PHP Apache prefork
  image does not enable that module. Verify custom Apache configurations.


## [2026.11.11-r1] - 2026-11-11

### Fixed

- Set PHP defaults to `upload_max_filesize=32M` and `post_max_size=40M`, replacing
  the inherited 2 MiB upload limit. WordPress reports 32 MiB on a default
  single-site installation.
- Check both PHP settings and the effective WordPress upload limit in the
  existing multi-platform image smoke tests.

### Upgrade notes

- Recreate the container with the new image to apply the PHP defaults. No
  WordPress content or database changes are required.
- Custom PHP configuration, WordPress filters, multisite settings, plugins, or
  reverse proxies may impose lower limits. A file mounted after
  `00-wordpress-uploads.ini` can override the image defaults.
- WordPress, PHP base image, and SQLite Database Integration pins are unchanged.

### Release status

- Published matching five-platform indexes to Docker Hub and GHCR at
  `sha256:3081fea3813932baeef817fea17c360b86f24e78ae16074ec90638b8211276bf`.
  Per-platform SBOM, provenance, both registry signatures, and date/latest alias
  promotion passed verification.

## [2026.11.03-r1] - 2026-11-03

### Release status

- Published matching five-platform indexes to Docker Hub and GHCR at
  `sha256:a0bd965cdfcfd48d882375652a7457630dc6bc39cd2b762623199f2b866918e6`. SBOM, provenance, signatures,
  and date/latest alias promotion passed verification.

### Changed

- Upgrade SQLite Database Integration from 3.1.2 to 3.1.3, pinned to upstream
  commit `f05c1f9eecf13ff2f387c4be8acf1ae3befaa537`.
- Include upstream fixes for binary column defaults, identifier quoting, lexer
  correctness, and reserved-prefix checks.

- Pin the optional OwlMail SMTP overlay to 0.13.0, add an explicit native healthcheck for the existing service_healthy dependency, retaining private SMTP networking, the complete mail volume and configuration precedence. Document backup, durable Relay recovery and rollback requirements from the old 0.5.0 overlay.

## [2026.10.29-r1] - 2026-10-29

### Changed

- Upgrade SQLite Database Integration from 3.1.0 to 3.1.2, pinned to upstream
  commit `dd0bcd6f1a52b79c934b33ec6a3dc4b20811225a`.
- Remove the Rust parser toolchain and extension packaging following upstream's
  removal; use the PHP parser on every supported platform and verify this in CI.
  Retain only the unused Rust version argument required by the pinned release
  validator until that shared validator supports extension-free builds.
- Refresh the official WordPress 7.1.3/PHP 8.5 base manifest digest after
  verifying the upstream PHP security gate.
- Include configurable `SQLITE_BUSY_TIMEOUT`, transaction preservation after
  failed statements, table rebuild and AUTO_INCREMENT fixes, and improved SQL
  defaults, ALTER COLUMN, hexadecimal literal, and timestamp handling.

### Release status

- Published to Docker Hub and GHCR as matching five-platform indexes at
  `sha256:422486f00ff1a53bbb8245a18341d91337d608b69521c893e7c5d5fba9b31500`.
  Per-platform SPDX SBOM, max-mode SLSA provenance, and both registry signatures
  passed verification.

### Upgrade notes

- Back up the complete site and SQLite database, including WAL/SHM sidecars,
  before recreating the container. Preserve the persistent database path files.
- The native `wp_mysql_parser` extension is no longer bundled on amd64 or arm64.

## [2026.10.22-r1] - 2026-10-22

### Security

- Require PHP 8.5.12 or newer in both build and runtime stages.
- Pin WordPress 7.1.3 / PHP 8.5 Apache to multi-platform digest
  `sha256:ce31904fa1e51b73543fa2e35cc8f1747589b2abf48dc747b422749b88b77e9e`.
- Disable session upload progress and enable strict session mode.
- Check the PHP version and session controls in every platform smoke test.

### Upgrade notes

- Back up the complete site and database, including WAL/SHM sidecars, then
  recreate the container using the new exact image tag. Updating WordPress
  files alone does not update the PHP runtime.
### Release status

- Published to Docker Hub and GHCR for amd64, arm64, arm/v7, arm/v6 and arm/v5
  with matching manifest digest `sha256:f76f3017be7f860278b9006b5deb7d60e7a14975a257e418a1690fd0ecab5cd1`.
- Per-platform SPDX SBOM, max-mode SLSA provenance and both registry keyless
  signatures passed verification. The `2026.10.22` and `latest` aliases were
  promoted without rebuilding.

## [2026.10.12-r1] - 2026-10-12

### Changed

- Upgraded SQLite Database Integration from `3.0.2` to `3.1.0`, pinned to
  upstream commit `6546e4538b708a1d8a565a1d31688bd63b610fa3`.
- Refreshed the pinned WordPress 7.1.0/PHP 8.5 Apache base manifest digest
  to match the current official image required by the upstream release gate.
- Included randomized default database storage, the `DB_PATH` configuration
  constant, SQL `IF()` and `TRADITIONAL` mode fixes, and improved table
  collation defaults for MariaDB exports.
- Updated SQLite Diagnostics to prefer the runtime `DB_PATH` while retaining
  compatibility with the legacy `FQDB` constant.

### Release status

- Published to Docker Hub and GHCR as matching five-platform indexes at
  `sha256:e060cc1abb7940bb2e50c4e54ded85b6dbd7fd66d7361f249180d36125e9e373`.
  Per-platform SBOM, provenance, and both registry signatures passed verification.

### Upgrade notes

- Back up the entire `wp-content/database/` directory before upgrading.
  Default legacy databases migrate automatically to a randomized directory;
  preserve `db-path.php` and the database's WAL/SHM sidecars on the same volume.
- Read `DB_PATH` after WordPress loads for backup and migration integrations.
  Explicit paths remain unchanged. Configure an absolute persistent path
  outside the web root; changing `DB_PATH` does not move existing data.
- `DB_DIR` and `DB_FILE` are deprecated, conflicting legacy constants warn,
  and relative database paths are rejected.

## [2026.09.10-r1] - 2026-09-10

### Changed

- Upgraded SQLite Database Integration from `3.0.1` to `3.0.2`, pinned to
  upstream commit `085ea60b16c648d40464654afa667f0812c040de`.
- Included upstream fixes for native numeric schema reconstruction, lexer edge
  cases and string handling, primary-key prefix lengths and order in `SHOW
  CREATE TABLE`, and MySQL-compatible savepoint handling.

### Release status

- Published successfully to Docker Hub and GHCR with verified release evidence
  and signatures; the `2026.09.10` and `latest` aliases were promoted.

### Upgrade notes

- Back up `wp-content/database/` before recreating an existing container. The
  entrypoint reconciles the updated SQLite drop-in and managed must-use plugin
  files into persistent document-root volumes without removing site content.

## [2026.09.03-r1] - 2026-09-03

### Fixed

- Refreshed the pinned `wordpress:7.1.0-php8.5-apache` manifest digest after
  the official mutable tag changed, restoring the fail-closed upstream image
  check required by image-building pull requests and releases.
- Updated CI image-change detection to track the consolidated `plugins/`
  directory so future project-owned plugin changes cannot skip image smoke
  tests or upstream base-image verification.

### Changed

- Consolidated all project-owned must-use plugin source files under the
  repository's `plugins/` directory while preserving their flat
  `wp-content/mu-plugins/` installation paths and runtime behavior.
- Replaced repository-local CI validation Bash scripts with the SHA-pinned
  `ci-recipes` Go CLI and moved the architecture-independent upstream image
  check out of the three-platform smoke-test matrix. Updated the pinned recipe
  to recognize both the consolidated and legacy MU-plugin source layouts.
- Marked `2026.09.02-r2` as published after both registries, supply-chain
  evidence, signatures, and mutable aliases passed verification; switched the
  Quick Start and Compose example from a local `main` build to the immutable
  release image.
- Corrected the release and contribution guides to consistently describe
  protected lightweight and annotated tag support and the GitHub Release
  publication order.

### Release status

- Published to Docker Hub and GHCR as matching five-platform indexes at
  `sha256:61c3ac9fa44c28a36dd77415e1563281711134dcb9a9a4979ed601d6039a3812`.
  Per-platform SBOM and provenance evidence and both registry signatures were
  verified before the `2026.09.03` and `latest` aliases were promoted.

### Compatibility notes

- The source-tree cleanup does not change runtime plugin paths or behavior.
  Existing document-root volumes continue to receive the same managed files in
  the flat `wp-content/mu-plugins/` directory during entrypoint reconciliation.

## [2026.09.02-r2] - 2026-09-02

### Fixed

- Prepared a new immutable revision after the GitHub Releases web form created
  `2026.09.02-r1` as a lightweight tag. The release workflow rejected that tag
  during annotated-tag preflight, before registry login or image construction.
- Aligned the image version, validation examples, deployment examples, and
  release documentation on the same `2026.09.02-r2` release.

### Changed

- Simplified fresh publication to one GitHub web action: publishing a Release
  now creates or selects its protected tag and automatically starts the image
  workflow.
- Accepted protected lightweight and annotated CalVer tags under the same
  immutable-tag, `main` ancestry, version, and registry preflight checks.
- Kept manual workflow dispatch for explicit recovery while removing the tag
  push trigger, preventing duplicate runs when an existing annotated tag is
  later attached to a GitHub Release.

### Release status

- Published to Docker Hub and GHCR as matching five-platform indexes at
  `sha256:9a5ceb20d80485de3e71bfe4a454f913408c6cdc995df17c2805e90fea5a049a`.
  Per-platform SBOM and provenance evidence and both registry signatures were
  verified before the `2026.09.02` and `latest` aliases were promoted.

### Release notes

- This revision contains the SMTP, OwlMail, user password reset, page
  performance, and project-owned MU plugin metadata changes recorded in the
  `2026.09.02-r1` entry below.

## [2026.09.02-r1] - 2026-09-02

### Added

- Added a disabled-by-default page performance must-use plugin. It can be
  enabled under Settings → Page Performance or with
  `WORDPRESS_PAGE_PERFORMANCE_ENABLED=true`, and reports server-side generation
  time plus current/peak PHP memory in the front-end/admin toolbar and public
  page footer.
- Added a disabled-by-default SMTP must-use plugin with a Settings → SMTP page,
  per-field environment overrides, password-file support, forced From options,
  and fail-closed handling for invalid enabled configurations.
- Added an optional OwlMail Compose overlay that keeps SMTP private on the
  Compose network, publishes the local Web inbox, and persists captured mail.
- Added a disabled-by-default `/tool-reset-user-password.php` recovery page.
  When explicitly enabled, it lists all single-site WordPress users in a
  dropdown and resets the selected account to a confirmed new password.
- Gave the password reset endpoint independent TOKEN_FILE/PASSWORD credentials,
  persistent global throttling, concurrent-operation exclusion, and one-shot
  state. A consumed reset remains closed across PHP workers and container
  restarts until the tool is deliberately disabled once.

### Changed

- Added consistent WordPress plugin metadata to every project-owned must-use
  plugin: author `soulteary`, author URL `https://soulteary.com`, and this
  repository as the plugin URL.
- Extended the MU plugin metadata regression test so future project-owned
  plugins cannot omit or change those attribution fields unnoticed.

### Release status

- The GitHub source release was created with a lightweight tag. The protected
  release workflow rejected it during annotated-tag preflight, before registry
  login or image construction. Do not use `2026.09.02-r1` as a deployable image
  release.

### Upgrade notes

- Existing whole-document-root volumes receive the new and updated
  project-owned MU plugins when the container is recreated; the entrypoint
  reconciles managed MU plugin files without removing custom plugins.

## [2026.09.01-r1] - 2026-09-01

### Fixed

- Match WordPress core update offers by semantic version so the WordPress 7.1
  API version (`7.1`) resolves to the bundled image package version (`7.1.0`)
  instead of downloading `wordpress-7.1-no-content.zip` from WordPress.org.
- Refresh the pinned `wordpress:7.1.0-php8.5-apache` manifest digest after the
  official tag changed, restoring the multi-architecture image preflight.
- Retry only the transient `no signatures found` result after signing, allowing
  Docker Hub and GHCR time to expose the newly pushed OCI Sigstore referrer
  without producing another image or moving the immutable CalVer manifest.
- Pin Cosign `v3.1.3` explicitly instead of inheriting the install action's
  older default release.

### Release status

- Published to Docker Hub and GHCR as matching five-platform indexes at
  `sha256:a2ab943b2f9c9818528153e5b9ac70f9f84625a1f58a24d14a0bb35b91387666`.
  Per-platform SBOM and provenance evidence and both registry signatures were
  verified before the date alias and `latest` were promoted.

### Upgrade notes

- Recreating a container does not overwrite a persistent `/var/www/html`.
  Back up the site and database, recreate the container, then initiate the
  normal core update from **Dashboard → Updates** or WP-CLI. The WordPress 7.1
  offer uses the bundled `wordpress-7.1.0-no-content.zip` package locally.

## [2026.08.31-r3] - 2026-08-31

### Fixed

- Corrected multi-platform Buildx evidence inspection to read the platform map
  from `.Provenance` before validating each `SLSA` object. The previous
  `.Provenance.SLSA` template failed after publishing the final `r2` indexes.
- Require one non-empty SPDX SBOM and SLSA provenance object for every runtime
  platform, with regression tests for missing platforms and empty evidence.
- Added an explicit resumable publication mode. If both immutable registry
  manifests already exist with the expected source, version, and matching
  digest, a manual tag dispatch can skip rebuilding and finish verification and
  signing without overwriting them.

### Release status

- Published to Docker Hub and GHCR as matching five-platform indexes at
  `sha256:9716786a5213d89f0d77bbad5bd04723aad8791018d5a8811c5974df73eb40c1`.
  Per-platform SBOM and provenance evidence and both registry signatures were
  verified before the date alias and `latest` were promoted.
- `2026.08.31-r2` remains an incomplete, unsigned release and was not promoted.

## [2026.08.31-r2] - 2026-08-31

### Release status

- The tag push built all five platforms and created matching Docker Hub and
  GHCR indexes at
  `sha256:5b8f17f86f88887f0ad765030ee564317ba7ae3dde09b97685eaf230c696a18c`.
  Multi-platform provenance verification then failed before signing, so this
  image must not be deployed or promoted.

### Fixed

- Prepared a new immutable release revision after `2026.08.31-r1` stopped in
  release preflight before any container image was built. The existing `r1`
  tag and GitHub source release remain in place for audit history and are not
  moved, deleted, or reused.
- Aligned the image version, validation examples, deployment examples, and
  release documentation on the same `2026.08.31-r2` candidate.

### Release notes

- This revision contains the CalVer, SQLite Database Integration 3.0.1,
  persistent-volume core updater, supply-chain evidence, and ARM test changes
  recorded in the retained `2026.08.31-r1` source release below.

## [2026.08.31-r1] - 2026-08-31

### Release status

- The GitHub source release was created with a lightweight tag while its source
  still declared `2026.08.30-r1`. The protected release workflow rejected it
  during preflight and produced no container image for this exact tag. Do not
  use `2026.08.31-r1` as a deployable image release.

### Added

- Adopted immutable CalVer image releases in the form `YYYY.MM.DD-rN`, with
  separately versioned WordPress and SQLite Integration components.
- Bundled a checksummed, no-content WordPress 7.1.0 core update archive and a
  must-use plugin that routes the matching standard core update through the
  image-local package. This lets sites with a persistent `/var/www/html` volume
  update core without downloading the package again.
- Added SPDX SBOM and maximum-mode SLSA provenance attestations, keyless Sigstore
  signatures for both registry manifests, and OCI source revision metadata.
- Added native arm64 image/runtime coverage on a GitHub-hosted ARM runner and a
  32-bit ARM test for the pure-PHP parser fallback.

### Changed

- Upgraded SQLite Database Integration from `3.0.0` to `3.0.1`, including its
  WordPress 7.1 and Multisite compatibility fixes.
- Made exact release tags immutable and moved `latest` plus the date-only alias
  to a separately verified promotion workflow.
- Corrected the image license annotation to `Apache-2.0 AND
  GPL-2.0-or-later`, documented repository and bundled-component ownership, and
  removed the unsupported top-level `MIT` claim.

### Compatibility notes

- Replacing a container image still does not overwrite WordPress core in an
  already initialized whole-document-root volume. Back up the site and use the
  normal WordPress core updater after starting the new image; it will select the
  verified local package only for its exact bundled target version.
- The local core package excludes `wp-content`, will not downgrade a site, and
  can be disabled with `WORDPRESS_LOCAL_CORE_UPDATE_ENABLED=false`.

## [7.1.0] - 2026-08-29

### Added

- Added a disabled-by-default `/tool-update-site-url.php` recovery page that
  requires both an explicit environment enable switch and one strong credential
  supplied through a token file or direct password, then atomically
  updates the WordPress `siteurl` and `home` options after a domain, scheme,
  port, or path change.

### Security

- Added a persistent global authentication throttle: five failed recovery
  credentials in 15 minutes lock the endpoint for 15 minutes.
- Made each enabled recovery authorization one-shot. It is consumed before the
  SQLite write, disables the current PHP worker, and remains locked for every
  worker and container restart until an explicit disabled start rearms it.
- Persisted throttle and one-shot state with a stable file lock, synchronized
  same-directory temporary file, atomic replacement, and directory sync;
  interrupted, empty, missing, or malformed existing state now fails closed.
- Increased the direct recovery password minimum from 16 to 24 characters and
  documented generated credentials, private-network exposure, TLS, IP
  allowlists, and reverse-proxy rate limiting.
- Made the documented URL contract strict at the server boundary: leading,
  trailing, and internal whitespace are rejected, and the 2048-byte and valid
  port-range limits are explicitly documented and tested.
- Removed the redundant direct `WORDPRESS_SITE_URL_UPDATE_TOKEN` mode before
  release. TOKEN_FILE remains the file-backed secret option and PASSWORD remains
  the single direct environment-value option.
- Ignored the documented local `.env` file and `secrets/` directory so recovery
  credentials are not accidentally committed.

### Changed

- Upgraded the runtime to WordPress 7.1.0 on the official PHP 8.5/Apache image.
- Upgraded SQLite Database Integration from `3.0.0-rc.8` to the stable `3.0.0` release.
- Updated the diagnostics page to prefer the public v3 driver API when resolving the live SQLite PDO connection.
- Consolidated versioned and `latest` image publication into one five-platform release matrix.

### Compatibility notes

- Existing sites should back up `wp-content/database/` before upgrading.
- Custom `wp-config.php` files must define a non-empty `DB_NAME`.
- SQLite Database Integration 3.0.0 uses WAL journaling by default; keep the database, `-wal`, and `-shm` files on the same persistent volume.
- The native `wp_mysql_parser` extension is built for amd64 and arm64. Other published platforms use the integration's pure-PHP parser fallback.

[Unreleased]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2027.01.01-r2...HEAD
[2027.01.01-r2]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2027.01.01-r1...2027.01.01-r2
[2027.01.01-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.12.26-r2...2027.01.01-r1
[2026.12.26-r2]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.12.26-r1...2026.12.26-r2
[2026.12.26-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.11.26-r1...2026.12.26-r1
[2026.11.26-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.11.19-r1...2026.11.26-r1
[2026.11.19-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.11.11-r1...2026.11.19-r1
[2026.11.11-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.11.03-r1...2026.11.11-r1
[2026.11.03-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.10.29-r1...2026.11.03-r1
[2026.10.29-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.10.22-r1...2026.10.29-r1
[2026.10.22-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.10.12-r1...2026.10.22-r1
[2026.10.12-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.09.10-r1...2026.10.12-r1
[2026.09.10-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.09.03-r1...2026.09.10-r1
[2026.09.03-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.09.02-r2...2026.09.03-r1
[2026.09.02-r2]: https://github.com/soulteary/docker-sqlite-wordpress/compare/b9502b8cb5f9074a8fae34c04cd2dfc627c8b8da...2026.09.02-r2
[2026.09.02-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.09.01-r1...b9502b8cb5f9074a8fae34c04cd2dfc627c8b8da
[2026.09.01-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.08.31-r3...2026.09.01-r1
[2026.08.31-r3]: https://github.com/soulteary/docker-sqlite-wordpress/compare/1be556287391546d3da62d780735b79fe9a9c40e...2026.08.31-r3
[2026.08.31-r2]: https://github.com/soulteary/docker-sqlite-wordpress/compare/2026.08.31-r1...1be556287391546d3da62d780735b79fe9a9c40e
[2026.08.31-r1]: https://github.com/soulteary/docker-sqlite-wordpress/compare/7.1.0...2026.08.31-r1
[7.1.0]: https://github.com/soulteary/docker-sqlite-wordpress/compare/7.0.2-plugin-v3.0.0-rc.8...7.1.0
