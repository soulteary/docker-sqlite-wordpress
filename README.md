# Docker SQLite WordPress

![](.github/about.jpg)

WordPress with SQLite, ready to use out of the box.

- Based on [official image](https://hub.docker.com/_/wordpress), Easier and more sustainable solution.
- DockerHub Page: https://hub.docker.com/r/soulteary/sqlite-wordpress
- GHCR Page: https://github.com/soulteary/docker-sqlite-wordpress/pkgs/container/sqlite-wordpress

## Articles

- [WordPress SQLite Docker image packaging details](https://soulteary.com/2024/04/21/wordpress-sqlite-docker-image-packaging-details.html)
- [WordPress farewell to MySQL: Docker SQLite WordPress](https://soulteary.com/2024/04/17/say-goodbye-to-mysql-docker-sqlite-wordpress.html)

## Quick Start

You can download GitHub's clean and secure docker image using the following command:

```bash
# Docker Hub: use latest
docker pull soulteary/sqlite-wordpress
# Docker Hub: use specify version
docker pull soulteary/sqlite-wordpress:6.9.1
# GHCR: use latest
docker pull ghcr.io/soulteary/sqlite-wordpress:latest
# GHCR: use specify version
docker pull ghcr.io/soulteary/sqlite-wordpress:6.9.1
```

Use the following command to quickly launch the wordpress with port `8080`:

```bash
docker run --rm -it -p 8080:80 -v `pwd`/wordpress:/var/www/html soulteary/sqlite-wordpress
# or use GHCR
docker run --rm -it -p 8080:80 -v `pwd`/wordpress:/var/www/html ghcr.io/soulteary/sqlite-wordpress:latest
```

You can also use docker compose to start wordpress:

```yaml
version: '3'

services:

  wordpress:
    image: soulteary/sqlite-wordpress:6.9.1
    # or use: ghcr.io/soulteary/sqlite-wordpress:6.9.1
    restart: always
    ports:
      - 8080:80
    volumes:
      - ./wordpress:/var/www/html
```

Save the file as `docker-compose.yml` and then execute `docker compose up`, then use browser access to `localhost:8080`.

![](.github/ready-to-use.jpg)

Use the quick 1-minute initial installation, enjoy.

## IDE support: WordPress stubs

Only `wp-content` (`./app`) is mounted from the container, so WordPress core is not on the host and your IDE won't know WordPress functions, classes and hooks. Install the [WordPress stubs](https://github.com/php-stubs/wordpress-stubs) (a dev dependency in `composer.json`) once after cloning:

```bash
composer install
```

This puts the stubs in `vendor/` (ignored by git), where PHP language servers such as PHP Tools or Intelephense pick them up automatically. Reload the VS Code window if they are not detected right away. When the image moves to a new WordPress version, run `composer update` to keep the stubs in sync.

## Version control: what is tracked in `app/`

`./app` is mounted as `wp-content`, and WordPress fills it with things that don't belong in git: the SQLite database (`app/database/.ht.sqlite`, which holds the whole site including user accounts), uploads, `db.php`, the SQLite plugin in `mu-plugins`, bundled themes and plugins, caches and translations.

`.gitignore` therefore ignores everything in `app/` and only tracks what you whitelist. To track your own theme or plugin, add it to `.gitignore`:

```gitignore
!/app/themes/my-theme/
!/app/plugins/my-plugin/
```

`node_modules/` and `*.log` stay ignored inside whitelisted folders too.
