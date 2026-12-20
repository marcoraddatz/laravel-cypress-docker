# syntax=docker/dockerfile:1
ARG NODE_VERSION=26
ARG NODE_MAJOR=${NODE_VERSION}
FROM node:${NODE_VERSION}-trixie-slim AS node

FROM cypress/included:latest
USER root
ARG DEBIAN_FRONTEND=noninteractive
ENV DBUS_SESSION_BUS_ADDRESS=/dev/null TERM=xterm npm_config_loglevel=warn

# Cypress provides the browser libraries. Use Debian Chromium on ARM64.
ARG TARGETARCH
RUN set -eu; \
    browser=""; \
    if [ "$TARGETARCH" = arm64 ]; then browser=chromium; fi; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      build-essential bzip2 ca-certificates curl fonts-liberation git libatomic1 \
      mplayer openssh-client poppler-utils rsync supervisor unzip wget xdg-utils $browser; \
    curl -fsSL https://packages.sury.org/php/apt.gpg -o /usr/share/keyrings/sury-php.gpg; \
    . /etc/os-release; \
    echo "deb [signed-by=/usr/share/keyrings/sury-php.gpg] https://packages.sury.org/php/ $VERSION_CODENAME main" > /etc/apt/sources.list.d/php.list; \
    rm -rf /var/lib/apt/lists/*

# Replace Node and its bundled npm together, preserving the global Cypress CLI.
ARG NODE_MAJOR
ENV NODE_VERSION=${NODE_MAJOR}
RUN rm -rf /usr/local/lib/node_modules/npm
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/npm
RUN ln -sf ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
    ln -sf ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx && \
    node -p 'process.version' && \
    test "$(node -p 'process.versions.node.split(".")[0]')" = "$NODE_VERSION" && \
    npm --version && cypress version

ENV PUPPETEER_EXECUTABLE_PATH=/usr/local/bin/browsershot-browser
RUN set -eu; \
    browser=google-chrome; \
    if [ "$TARGETARCH" = arm64 ]; then browser=chromium; fi; \
    ln -s "$(command -v "$browser")" "$PUPPETEER_EXECUTABLE_PATH"; \
    version=$("$PUPPETEER_EXECUTABLE_PATH" --version); \
    echo "$version"; \
    major=$(echo "$version" | sed -E 's/^[^0-9]*([0-9]+)\..*/\1/'); \
    case "$major" in \
      156) puppeteer=25.16.0 ;; \
      157) puppeteer=25.18.0 ;; \
      158) puppeteer=26.0.0 ;; \
      159) puppeteer=26.1.0 ;; \
      160) puppeteer=26.2.0 ;; \
      *) echo "Map $version using https://pptr.dev/supported-browsers" >&2; exit 1 ;; \
    esac; \
    firefox --version; \
    PUPPETEER_SKIP_DOWNLOAD=true npm install --global "puppeteer@$puppeteer"

ARG PHP_VERSION=8.6
ENV PHP_VERSION=${PHP_VERSION}
RUN set -eu; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      php${PHP_VERSION}-bcmath php${PHP_VERSION}-cli php${PHP_VERSION}-curl \
      php${PHP_VERSION}-fpm php${PHP_VERSION}-gd php${PHP_VERSION}-imap \
      php${PHP_VERSION}-intl php${PHP_VERSION}-ldap php${PHP_VERSION}-mbstring \
      php${PHP_VERSION}-mysql php${PHP_VERSION}-redis php${PHP_VERSION}-soap \
      php${PHP_VERSION}-sqlite3 php${PHP_VERSION}-tidy php${PHP_VERSION}-xdebug \
      php${PHP_VERSION}-xml php${PHP_VERSION}-zip; \
    rm -rf /var/lib/apt/lists/*; \
    php -v

RUN php <<'PHP'
<?php
$minimum = [
    '8.2' => '8.2.37',
    '8.3' => '8.3.38',
    '8.4' => '8.4.29',
    '8.5' => '8.5.14',
    '8.6' => '8.6.1',
];
$target = getenv('PHP_VERSION');
$series = PHP_MAJOR_VERSION . '.' . PHP_MINOR_VERSION;
if ($series !== $target || !isset($minimum[$target]) || version_compare(PHP_VERSION, $minimum[$target], '<')) {
    throw new RuntimeException("Unexpected PHP " . PHP_VERSION . " for $target");
}
PHP

COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer
RUN composer --version

ENTRYPOINT []
CMD ["cypress", "run"]
