FROM node:lts-trixie-slim AS node
FROM oven/bun:1 AS bun
FROM ghcr.io/astral-sh/uv:latest AS uv

FROM debian:trixie-slim

ARG DEBIAN_FRONTEND=noninteractive
ARG TECTONIC_VERSION=0.17.0
ARG YQ_VERSION=4.54.3
ARG GLAB_VERSION=1.128.0
ARG AGENT_UID=1000
ARG AGENT_GID=1000

ARG INSTALL_CLAUDE=true
ARG INSTALL_CODEX=true
ARG INSTALL_OPENCODE=true
ARG INSTALL_OMP=true
ARG CLAUDE_CODE_VERSION=latest
ARG INSTALL_FREECAD_MCP=false
ARG INSTALL_FREECAD=false
ARG FREECAD_VERSION=1.1.4
ARG INSTALL_KICAD=false
ARG INSTALL_LEAN=false
ARG ELAN_VERSION=4.5.0

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl wget git openssh-client gh \
        ripgrep fd-find tree jq \
        build-essential pkg-config make \
        less diffutils patch unzip zip file \
        pandoc poppler-utils ffmpeg imagemagick \
        procps htop lsof iputils-ping dnsutils \
        fonts-lmodern libhdf5-dev \
    && ln -s "$(command -v fdfind)" /usr/local/bin/fd \
    && rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
        amd64) tectonic_arch=x86_64 ;; \
        arm64) tectonic_arch=aarch64 ;; \
        *) echo "unsupported architecture: $arch" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_${arch}" \
        -o /usr/local/bin/yq; \
    chmod +x /usr/local/bin/yq; \
    curl -fsSL "https://gitlab.com/gitlab-org/cli/-/releases/v${GLAB_VERSION}/downloads/glab_${GLAB_VERSION}_linux_${arch}.deb" \
        -o /tmp/glab.deb; \
    apt-get update; apt-get install -y --no-install-recommends /tmp/glab.deb; \
    rm -rf /tmp/glab.deb /var/lib/apt/lists/*; \
    curl -fsSL "https://github.com/tectonic-typesetting/tectonic/releases/download/tectonic%40${TECTONIC_VERSION}/tectonic-${TECTONIC_VERSION}-${tectonic_arch}-unknown-linux-musl.tar.gz" \
        | tar -xz -C /usr/local/bin tectonic; \
    chmod +x /usr/local/bin/tectonic; \
    yq --version; glab --version; tectonic --version

RUN set -eux; \
    if [ "$INSTALL_FREECAD" = "true" ]; then \
        case "$(dpkg --print-architecture)" in \
            amd64) fc_arch=x86_64 ;; \
            arm64) fc_arch=aarch64 ;; \
            *) echo "unsupported architecture for FreeCAD" >&2; exit 1 ;; \
        esac; \
        fc_name="FreeCAD_${FREECAD_VERSION}-Linux-${fc_arch}-py311.AppImage"; \
        fc_url="https://github.com/FreeCAD/FreeCAD/releases/download/${FREECAD_VERSION}"; \
        mkdir /tmp/freecad; cd /tmp/freecad; \
        curl -fsSL -o "$fc_name" "$fc_url/$fc_name"; \
        curl -fsSL "$fc_url/$fc_name-SHA256.txt" | sha256sum -c -; \
        chmod +x "$fc_name"; \
        "./$fc_name" --appimage-extract >/dev/null; \
        mv squashfs-root /opt/freecad; \
        cd /; rm -rf /tmp/freecad; \
        chmod -R a+rX /opt/freecad; \
        printf '%s\n' \
            '#!/bin/sh' \
            'export PREFIX=/opt/freecad/usr PYTHONHOME=/opt/freecad/usr PATH_TO_FREECAD_LIBDIR=/opt/freecad/usr/lib' \
            'export SSL_CERT_FILE=/opt/freecad/usr/ssl/cacert.pem GIT_SSL_CAINFO=/opt/freecad/usr/ssl/cacert.pem' \
            'exec /opt/freecad/usr/bin/freecadcmd "$@"' \
            > /usr/local/bin/freecadcmd; \
        chmod 755 /usr/local/bin/freecadcmd; \
        HOME=/tmp/freecad-check freecadcmd -c "import FreeCAD; d = FreeCAD.newDocument('T'); b = d.addObject('Part::Box', 'B'); d.recompute(); print('FREECAD_OK', FreeCAD.Version()[:3], b.Shape.Volume)" \
            | tee /dev/stderr | grep -q FREECAD_OK; \
        rm -rf /tmp/freecad-check; \
    fi

RUN set -eux; \
    if [ "$INSTALL_KICAD" = "true" ]; then \
        printf '%s\n' \
            'Types: deb' \
            'URIs: http://deb.debian.org/debian' \
            'Suites: trixie-backports' \
            'Components: main' \
            'Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp' \
            > /etc/apt/sources.list.d/debian-backports.sources; \
        apt-get update; \
        apt-get install -y --no-install-recommends -t trixie-backports kicad; \
        rm -rf /var/lib/apt/lists/*; \
        HOME=/tmp/kicad-check kicad-cli version; \
        rm -rf /tmp/kicad-check; \
    fi

RUN set -eux; \
    if [ "$INSTALL_LEAN" = "true" ]; then \
        case "$(dpkg --print-architecture)" in \
            amd64) elan_arch=x86_64 ;; \
            arm64) elan_arch=aarch64 ;; \
            *) echo "unsupported architecture for elan" >&2; exit 1 ;; \
        esac; \
        mkdir /tmp/elan; \
        curl -fsSL "https://github.com/leanprover/elan/releases/download/v${ELAN_VERSION}/elan-${elan_arch}-unknown-linux-gnu.tar.gz" \
            | tar -xz -C /tmp/elan elan-init; \
        ELAN_HOME=/opt/elan /tmp/elan/elan-init -y --no-modify-path --default-toolchain none; \
        rm -rf /tmp/elan /opt/elan/env; \
        ln -s /opt/elan/bin/* /usr/local/bin/; \
        chmod -R a+rX /opt/elan; \
        elan --version; \
    fi

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
    && ln -s ../lib/node_modules/corepack/dist/corepack.js /usr/local/bin/corepack
COPY --from=bun /usr/local/bin/bun /usr/local/bin/bun
COPY --from=uv /uv /uvx /usr/local/bin/

ENV BUN_INSTALL=/opt/bun \
    UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    UV_TOOL_DIR=/opt/uv/tools \
    UV_TOOL_BIN_DIR=/usr/local/bin \
    UV_PYTHON_PREFERENCE=managed \
    PATH="/opt/bun/bin:${PATH}"

RUN uv python install --default \
    && uv tool install ruff \
    && uv tool install pdf-reader-mcp \
    && if [ "$INSTALL_FREECAD_MCP" = "true" ]; then uv tool install freecad-mcp; fi \
    && chmod -R a+rX /opt/uv

RUN set -eux; \
    if [ "$INSTALL_CLAUDE" = "true" ]; then \
        curl -fsSL https://claude.ai/install.sh | HOME=/opt/claude bash -s "$CLAUDE_CODE_VERSION"; \
        ln -s /opt/claude/.local/bin/claude /usr/local/bin/claude; \
        chmod -R a+rX /opt/claude; \
        claude --version; \
    fi
ENV DISABLE_AUTOUPDATER=1

RUN set -eux; \
    npm_pkgs=""; \
    if [ "$INSTALL_CODEX" = "true" ]; then npm_pkgs="$npm_pkgs @openai/codex"; fi; \
    if [ "$INSTALL_OPENCODE" = "true" ]; then npm_pkgs="$npm_pkgs opencode-ai"; fi; \
    if [ -n "$npm_pkgs" ]; then \
        npm install -g $npm_pkgs; \
        npm cache clean --force; \
    fi; \
    if [ "$INSTALL_OMP" = "true" ]; then \
        bun install -g @oh-my-pi/pi-coding-agent @oh-my-pi/pi-natives; \
        chmod -R a+rX /opt/bun; \
    fi

RUN groupadd -g "${AGENT_GID}" agent \
    && useradd -m -u "${AGENT_UID}" -g agent -s /bin/bash agent

ENV HOME=/home/agent \
    TERM=xterm-256color \
    TZ=Europe/Berlin \
    ELAN_HOME=/home/agent/.elan \
    PATH="/home/agent/.local/bin:${PATH}"

USER agent
WORKDIR /workspace

CMD ["bash"]
