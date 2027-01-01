# Contributing Guide

Thank you for your interest in contributing to **Docker SQLite WordPress**! This project builds on the official [WordPress image](https://hub.docker.com/_/wordpress), integrating [`sqlite-database-integration`](https://github.com/WordPress/sqlite-database-integration). The goal is to provide a ready-to-use WordPress container image that requires no MySQL.

Before contributing, please read this guide along with the [Code of Conduct](./CODE_OF_CONDUCT.md).

## Table of Contents

- [Ways to Contribute](#ways-to-contribute)
- [Before You Start](#before-you-start)
- [Local Development Environment](#local-development-environment)
- [Building and Verifying the Image](#building-and-verifying-the-image)
  - [Optional local debugging with Xdebug](#optional-local-debugging-with-xdebug)
  - [Repository Tests](#repository-tests)
- [Reporting Issues](#reporting-issues)
- [Submitting a Pull Request](#submitting-a-pull-request)
- [Code Style Conventions](#code-style-conventions)
- [Versioning and Releases](#versioning-and-releases)

## Ways to Contribute

There are many ways to get involved with this project:

- Report bugs or suggest improvements (open an Issue)
- Improve documentation (README, this guide, code comments, etc.)
- Fix defects or implement new features (open a Pull Request)
- Help test image behavior across platforms (especially `arm64` and 32-bit ARM)

## Before You Start

Make sure you have the following set up locally:

- [Docker](https://docs.docker.com/get-docker/) 20.10+ (with [Buildx](https://docs.docker.com/build/buildx/) support)
- [QEMU](https://docs.docker.com/build/building/multi-platform/) enabled, if you want to build multi-arch images
- Git

Fork the repository and clone it locally:

```bash
git clone https://github.com/<your-username>/docker-sqlite-wordpress.git
cd docker-sqlite-wordpress
```

## Local Development Environment

You can quickly spin up a WordPress instance for verification using `docker compose`:

```bash
docker compose up
```

Once started, visit `http://localhost:8080` to reach the WordPress setup wizard. The SQLite database file is persisted to the mounted `./wordpress` directory.

> Tip: If you want to verify an image you built locally, build it as described in the next section and temporarily replace the `image` field in `docker-compose.yml` with your local image tag.

## Building and Verifying the Image

### Local Single-Arch Build

Build and load the platform that matches your Docker host. Set
`TARGET_PLATFORM` to `linux/amd64` or `linux/arm64` as appropriate. Selecting a
different architecture requires emulation and tests the PHP parser under emulation.

```bash
TARGET_PLATFORM=linux/amd64
docker buildx build \
  --load \
  --platform "${TARGET_PLATFORM}" \
  --tag soulteary/sqlite-wordpress:dev \
  .
docker run --rm -it -p 127.0.0.1:8080:80 \
  -v "$(pwd)/wordpress:/var/www/html" \
  soulteary/sqlite-wordpress:dev
```

### Multi-Arch Build

This project supports `linux/amd64`, `linux/arm64`, `linux/arm/v7`, `linux/arm/v6`, and `linux/arm/v5`. All platforms use the PHP parser. SQLite Database Integration 3.2.1 runs on
amd64 and arm64. Keep 32-bit ARM on 3.1.3 because newer drivers require 64-bit PHP.

Buildx cannot load a multi-platform result into the classic local Docker image
store. Export an OCI archive explicitly when checking the complete platform
matrix locally:

```bash
docker buildx build \
  --platform linux/amd64,linux/arm64,linux/arm/v7,linux/arm/v6,linux/arm/v5 \
  --output type=oci,dest=/tmp/sqlite-wordpress-dev.oci \
  .
```

Use `--push` with an authorized test registry only when remote publication is
intentional. Never push a release tag from a contributor build.

### Optional local debugging with Xdebug

The Xdebug workflow checks this overlay on Linux amd64 and arm64.
Use a disposable development checkout with its own `./wordpress` directory.
The overlay uses this checkout's full site, including its SQLite database.
Do not point it at a live site. The default image does not include Xdebug.

Choose a base image before you start. Stop any other container using port 8080.

- **Published image** — follow the [README example](README.md#local-debugging-with-xdebug)
  to select an exact release with `SQLITE_WORDPRESS_BASE_IMAGE`. This also works
  in a source archive whose Compose file points to `sqlite-wordpress:main`.
- **Local changes** — complete the [local single-arch build](#local-single-arch-build)
  and stop the standalone container. Use a builder that can see the loaded
  `soulteary/sqlite-wordpress:dev` image. From the checkout root, run the following.

```bash
unset SQLITE_WORDPRESS_BASE_IMAGE
docker compose -f docker-compose.yml -f docker-compose.xdebug.yml up -d --build
```

Check the running development service from either setup.

```bash
docker compose -f docker-compose.yml -f docker-compose.xdebug.yml exec wordpress php --ri xdebug
```

Expect Xdebug 3.5.3 with `xdebug.mode=debug` and `xdebug.start_with_request=trigger`.
The [development Dockerfile](dev/xdebug/Dockerfile) verifies the source
archive's SHA-256 before installing the extension.

Finish the WordPress setup first. Have your IDE listen on TCP 9003 and map
`/var/www/html` to the checkout's `wordpress` directory. For VS Code with
PHP Debug, add this entry to the `configurations` array in your local launch file.

```json
{
  "name": "Listen for Xdebug",
  "type": "php",
  "request": "launch",
  "port": 9003,
  "pathMappings": { "/var/www/html": "${workspaceFolder}/wordpress" }
}
```

Set a breakpoint in `wordpress/index.php`. Open `http://127.0.0.1:8080/`
without a debug cookie, then add `?XDEBUG_TRIGGER=1`. Only the second request
should stop. Xdebug connects from the container to `host.docker.internal`.
No port 9003 needs to be published. If the IDE misses the request, check that
the host gateway can reach the listener and that the path mapping matches.

To stop the development service while keeping the site, run

```bash
docker compose -f docker-compose.yml -f docker-compose.xdebug.yml down
```

Before reusing this checkout, run `docker compose -f docker-compose.yml config --images wordpress`.
If the result matches the base you used for debugging, switch back with

```bash
docker compose -f docker-compose.yml up -d
docker compose -f docker-compose.yml exec wordpress php -m
```

Check that the site still opens and the module list omits Xdebug. If the base
versions differ, use a separate checkout or run your original base image
against the development site to avoid an unintended upgrade or downgrade.

### Repository Tests

Run the fast test set below before opening a pull request. Use Linux with
Bash 4+ and GNU coreutils for the shell checks, matching CI. The default macOS
Bash and BSD utilities are insufficient (`mapfile`, case conversion, and GNU
`chmod` options are used); on macOS, run these checks in a Linux development
environment. PHP checks require the PHP CLI with PDO SQLite. The Xdebug
overlay test uses Docker Compose v2 or later to render both configurations
offline. For a quick documentation check alone, run `bash tests/test-documentation.sh`.

```bash
set -e
for test_file in tests/test-*.sh; do bash "$test_file"; done
for test_file in tests/test-*.php; do php "$test_file"; done
go install github.com/soulteary/ci-recipes/cmd/ci-recipes@47a9593e7a209aca63dd813644c384b1414bf074
ci-recipes docker-sqlite-wordpress validate-release 2027.01.01-r2
```

To reproduce the remaining lint and configuration checks:

```bash
mapfile -d '' shell_files < <(find . -type f -name '*.sh' -print0)
shellcheck "${shell_files[@]}"

while IFS= read -r -d '' php_file; do
  php -l "${php_file}"
done < <(find . -type f -name '*.php' -print0)

actionlint
docker compose config --quiet
```

CI additionally lints every PHP and shell file, runs ShellCheck and actionlint,
and smoke-tests amd64, native arm64, and the 32-bit ARM pure-PHP fallback when
packaged runtime files change. Changes to
`tool-update-site-url.php`, `tool-reset-user-password.php`, their entrypoint
state handling, or their documentation
must preserve these security properties:

- the endpoint is a 404 unless the exact enable switch and one valid credential
  source are configured;
- the fifth invalid credential in 15 minutes starts a 15-minute global lockout;
- only one authenticated operation can run, and a write attempt consumes the
  authorization before updating SQLite;
- the persistent used state blocks new PHP workers and container restarts;
- state replacement is atomic and synchronized, while interrupted, empty,
  missing, malformed, or symbolic-link state fails closed;
- starting once with the enable value absent or not exactly `true` clears the
  used state without enabling the endpoint.

After building `soulteary/sqlite-wordpress:dev`, run the full CI image test.
It creates a disposable WordPress installation and checks the driver, image
metadata, SQLite queries, storage migration, core update archive and both
recovery tools. For arm64, replace `linux/amd64` with `linux/arm64` and the
final `amd64` with `arm64`.

```bash
bash tests/image-smoke.sh soulteary/sqlite-wordpress:dev linux/amd64 fallback amd64
```

### Verifying Key Functionality

After modifying the `Dockerfile`, integration, or recovery tool, please confirm
the following inside the container:

- Confirm the removed native extension is absent on every platform:

```bash
docker exec -it <container> php -r 'exit(extension_loaded("wp_mysql_parser") ? 1 : 0);'
```

- Whether the companion must-use plugin is in place:

```bash
docker exec -it <container> ls -l /var/www/html/wp-content/mu-plugins/
```

- Whether the SQLite database integration plugin completes installation and can create, read, update, and delete posts normally.
- Whether the bundled core package passes its SHA-256 check and the local core
  update plugin redirects only the exact matching forward/reinstall offer.
- Whether `/tool-update-site-url.php` is a 404 by default, accepts each
  documented credential mode when enabled, updates both options atomically, and
  becomes a 404 again immediately after one authenticated write attempt.
- Whether `/tool-reset-user-password.php` is a 404 by default, lists all
  single-site users when enabled, resets only the selected account, invalidates
  its previous password, and becomes a 404 after one authenticated write.

## Reporting Issues

Please search for existing issues before opening a new one. When reporting a bug, try to provide:

- The image tag used and the platform it runs on (architecture, OS)
- Steps to reproduce, plus expected vs. actual behavior
- Relevant logs (e.g. `docker logs <container>`)
- For parser issues, include the SQLite Diagnostics output and PHP version.

## Submitting a Pull Request

1. Create a feature branch from `main` with a name that clearly reflects its intent, e.g. `fix/sqlite-id-casing` or `feat/php-8.5-upgrade`.
2. Keep commits focused—one PR should solve one thing.
3. For commit messages, use a concise verb prefix (such as `fix:`, `feat:`, `docs:`, `chore:`) that explains the "why" rather than just the "what".
4. Complete the [build and verification](#building-and-verifying-the-image) steps locally to ensure the image builds and runs correctly.
5. If your change affects usage, update `README.md` accordingly.
6. Push your branch and open a PR, describing the motivation, how you tested it, and the scope of impact.

## Code Style Conventions

- **Dockerfile**: Keep the multi-stage build structure clear; keep necessary comments for non-obvious trade-offs (such as materializing the upstream database symlink).
- **PHP plugins** (`plugins/sqlite-select-id-key-fix.php`, etc.): Keep
  project-owned MU-plugin sources in `plugins/`, follow the WordPress coding
  standards, and keep behavior conservative and safe to fall back on, avoiding
  destructive changes for cases that cannot be fully reasoned about.
- **YAML workflows**: Keep pull-request validation and the release-triggered `Release` workflow consistent with the supported platform matrix and release policy.
- Comments should explain intent and constraints, not restate what the code already expresses.

## Versioning and Releases

Normal releases are triggered when maintainers publish a GitHub Release for a
protected CalVer tag in the form `YYYY.MM.DD-rN`. The Releases form may create a
protected lightweight tag or select an existing protected annotated tag; a tag
push alone does not publish images. The workflow publishes the same signed
multi-arch manifest under an immutable exact tag to
[Docker Hub](https://hub.docker.com/r/soulteary/sqlite-wordpress) and
[GHCR](https://github.com/soulteary/docker-sqlite-wordpress/pkgs/container/sqlite-wordpress),
then separately promotes the mutable date and `latest` aliases. Component
versions remain independent. Regular contributors do not need to run the
release process manually; see [VERSIONING.md](./VERSIONING.md) and maintainers'
[RELEASING.md](./RELEASING.md).

---

Thanks again for your contribution! If you have any questions, feel free to discuss them in an Issue.
