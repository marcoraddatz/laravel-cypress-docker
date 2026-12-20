# Laravel-Cypress-Docker

Run Laravel and Cypress on Linux AMD64 or ARM64. The image includes Composer, npm, Firefox and Puppeteer. Browsershot uses Google Chrome on AMD64 and Debian Chromium on ARM64 via `PUPPETEER_EXECUTABLE_PATH`.

The Dockerfile pins Puppeteer by Chrome or Chromium major using the [supported browser table](https://pptr.dev/supported-browsers). When a new browser major appears, update the mapping before publishing.

## Image tags

The workflow builds these combinations. Check [Docker Hub](https://hub.docker.com/r/marcoraddatz/laravel-cypress-docker/tags) for published tags. Older tags may contain a different Node.js version than their name suggests. Pull a fresh image after the first corrected release.

| PHP Version | Node 26 | Node 24 | Node 22 |
|-------------|---------|---------|---------|
| **PHP 8.6** | `php8.6-node26` | `php8.6-node24` | `php8.6-node22` |
| **PHP 8.5** | `php8.5-node26` | `php8.5-node24` | `php8.5-node22` |
| **PHP 8.4** | `php8.4-node26` | `php8.4-node24` | `php8.4-node22` |
| **PHP 8.3** | `php8.3-node26` | `php8.3-node24` | `php8.3-node22` |

PHP 8.2 builds with Node 22, 24 and 26 continue through December 31, 2026. Node 20 tags no longer receive updates. Only PHP 8.6 with Node 26 publishes `latest`.

```bash
docker pull marcoraddatz/laravel-cypress-docker:php8.6-node26
docker run --rm marcoraddatz/laravel-cypress-docker:php8.6-node26 node --version
```

With no command the container runs `cypress run`. Pass `bash` explicitly for an interactive shell.

### PHP extensions

bcmath, curl, dom, gd, imap, intl, ldap, mbstring, mysql, redis, soap, sqlite3, tidy, xdebug, xml and zip.

## Build locally

Use Docker Buildx. Run `./build.sh` to load a native image locally. Optionally copy `.env.example` to `.env` and set a PHP series and Node major. Shell variables override these settings.

```bash
PHP_VERSION=8.5 NODE_VERSION=24 ./build.sh
```

To publish a versioned tag, use `docker login` and a builder supporting both architectures, then run `DOCKER_HUB_USERNAME=yourname ./build.sh --push`. The script no longer logs in from a token in `.env` or pushes by default.

Pull requests build both architectures without publishing. Main branch builds publish after checking the PHP series, minimum patch and Node major in each image. Scheduled builds bypass the cache weekly. Configure MySQL separately as a service.

CI publishes to the namespace of the Docker Hub login (`DOCKER_HUB_USERNAME`). For a bot publishing to another account or organization, set the Actions repository variable `DOCKER_HUB_NAMESPACE` to the target namespace and grant the login push access.

## Example GitHub workflow

Include Cypress in your project's dev dependencies and lockfile. The explicit install after `npm ci` downloads the matching binary if it is missing from the job's cache, even when the image includes a different version.

```yml
name: Continuous Integration

on: [push, pull_request]

jobs:
  test:
    name: Run Test Suites
    runs-on: ubuntu-latest
    container:
      image: marcoraddatz/laravel-cypress-docker:latest
    services:
      mysql:
        image: mysql:lts
        # https://owenconti.com/posts/failing-to-start-mysql-inside-github-actions
        env:
          MYSQL_DATABASE: testing
          MYSQL_USER: user
          MYSQL_PASSWORD: password
          MYSQL_ROOT_PASSWORD: root
        options: --health-cmd="mysqladmin ping" --health-interval=10s --health-timeout=5s --health-retries=3
    steps:
      - uses: actions/checkout@v7

      - name: Install Composer dependencies
        run: |
          composer -V
          composer install --prefer-dist --no-ansi --no-interaction --no-progress

      - name: Install dependencies and the project's Cypress binary
        run: |
          npm ci
          npx cypress install

      - name: Compile NPM
        run: npm run build

      - name: Run Cypress
        run: |
          cp .env.cypress .env
          php artisan key:generate
          php artisan migrate
          php artisan serve --host=127.0.0.1 --port=8000 &
          curl --retry 30 --retry-connrefused --retry-delay 1 -fsS http://127.0.0.1:8000/ -o /dev/null
          npx cypress run --config baseUrl=http://127.0.0.1:8000
```

Use a route that returns a successful response for the readiness check.

### Sample `.env.cypress`

```
APP_NAME=Cypress
APP_ENV=testing
APP_KEY=
APP_DEBUG=true
APP_URL=http://127.0.0.1:8000

LOG_CHANNEL=stack

FILESYSTEM_CLOUD=local

DB_CONNECTION=mysql
DB_HOST=mysql
DB_DATABASE=testing
DB_USERNAME=user
DB_PASSWORD=password
DB_PORT=3306

BROADCAST_CONNECTION=log
CACHE_STORE=file
QUEUE_CONNECTION=sync
SESSION_DRIVER=file
SESSION_LIFETIME=120

MAIL_MAILER=array
```
