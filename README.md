# samarium-docker

Build and publish Docker images for [`shyamsitaula/samarium`](https://github.com/shyamsitaula/samarium)
to GitHub Container Registry.

## Overview

This repository follows the same pattern as
[`yangchuansheng/cc-gateway-docker`](https://github.com/yangchuansheng/cc-gateway-docker):
keep the upstream application code in its original repository, and use a
separate GitHub repository to build and publish Docker images automatically.

The image published by this repository is:

```text
ghcr.io/yangchuansheng/samarium
```

Samarium is a Laravel ERP/CMS application. The image builds upstream source code
from `shyamsitaula/samarium`, compiles Laravel Mix assets, installs production
Composer dependencies, and serves the app with Apache + PHP 8.2. Composer runs
with `--ignore-platform-req=php` because the upstream lock file currently allows
PHP 8.2-8.4 dependencies while the Composer builder image may ship a newer PHP
minor than the runtime image.

## Triggers

The workflow builds from the `master` branch of `shyamsitaula/samarium` and runs:

- on manual dispatch from the Actions tab
- once per day on a schedule

Manual dispatch accepts an optional upstream branch, tag, or commit through the
`upstream_ref` input.

## Published tags

Each successful build publishes multiple tags for traceability:

- `latest`
- `<composer-version>`; Samarium does not currently define a Composer version,
  so the workflow uses `0.0.0`
- `<composer-version>-<short-sha>`
- `sha-<git-sha>`
- `<branch-name>`
- `<build-timestamp>`

Example:

```text
ghcr.io/yangchuansheng/samarium:latest
ghcr.io/yangchuansheng/samarium:0.0.0
ghcr.io/yangchuansheng/samarium:0.0.0-9514fcadb867
ghcr.io/yangchuansheng/samarium:sha-9514fcadb867
```

## Usage

Pull the latest image:

```bash
docker pull ghcr.io/yangchuansheng/samarium:latest
```

Run with MySQL using the included Compose file:

```bash
docker compose up -d
```

The application will be available at:

```text
http://localhost:8000
```

The container supports these startup flags:

- `RUN_MIGRATIONS=true` runs `php artisan migrate --force` before Apache starts.
- `RUN_SEEDERS=true` runs `php artisan db:seed --force` after migrations.

`RUN_SEEDERS` is disabled by default because the upstream `UserSeeder` prompts
for an initial admin user interactively. Create the first user through the web
registration flow, or run your own non-interactive seeder after startup.

## Required environment

At minimum, configure these variables when you run the image outside the included
Compose file:

```env
APP_NAME="Samarium ERP"
APP_ENV=production
APP_KEY=base64:replace-with-your-generated-key
APP_DEBUG=false
APP_URL=https://your-domain.example
LOG_CHANNEL=stderr

DB_CONNECTION=mysql
DB_HOST=mysql
DB_PORT=3306
DB_DATABASE=samarium
DB_USERNAME=samarium
DB_PASSWORD=change-me

CACHE_DRIVER=file
SESSION_DRIVER=file
QUEUE_CONNECTION=sync
```

Generate an application key with:

```bash
docker run --rm ghcr.io/yangchuansheng/samarium:latest php artisan key:generate --show
```

## Notes

- The workflow stores Docker build logic in this repository and fetches upstream
  source during the build.
- The image does not bake in secrets or a `.env` file.
- After the first push, you may need to set the GHCR package visibility to public
  if you want anonymous pulls.

## License

This build repository is licensed under [MIT](./LICENSE). Samarium itself is
licensed by its upstream repository.
