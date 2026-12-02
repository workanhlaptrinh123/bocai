FROM vps-user-env:latest
RUN apt-get update \
 && apt-get install -y --no-install-recommends antiword catdoc curl ca-certificates librsvg2-bin imagemagick tesseract-ocr tesseract-ocr-eng tesseract-ocr-vie libreoffice-writer libreoffice-calc libreoffice-impress fonts-dejavu-core fonts-liberation \
 && rm -rf /var/lib/apt/lists/*
ARG OPENCLAW_VERSION=2026.12.1
ARG ZALOUSER_VERSION=2026.12.1
RUN set -eux; \
    archive=node-v24.22.1-linux-x64.tar.gz; \
    curl -fsSL --retry 3 "https://nodejs.org/dist/v24.22.1/$archive" -o /tmp/node.tar.gz; \
    curl -fsSL --retry 3 https://nodejs.org/dist/v24.22.1/SHASUMS256.txt -o /tmp/node-shasums; \
    expected="$(awk -v name="$archive" '$2 == name {print $1}' /tmp/node-shasums)"; \
    test -n "$expected"; \
    echo "$expected  /tmp/node.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/node.tar.gz -C /usr --strip-components=1; \
    rm /tmp/node.tar.gz /tmp/node-shasums; \
    test "$(node --version)" = v24.22.1; \
    npm install -g "openclaw@$OPENCLAW_VERSION" "@openclaw/zalouser@$ZALOUSER_VERSION" --no-audit --no-fund; \
    openclaw --version | grep -E "^OpenClaw ${OPENCLAW_VERSION}([[:space:]]|$)"; \
    test "$(node -p 'require("/usr/lib/node_modules/@openclaw/zalouser/package.json").version')" = "$ZALOUSER_VERSION"; \
    command -v libreoffice
COPY modules /opt/member-vps/modules
COPY profiles /opt/member-vps/profiles
COPY native/skills /opt/member-vps/skills
COPY native/module-skills.json /opt/member-vps/module-skills.json
COPY docker/install-modules.sh /usr/local/sbin/member-install-modules
COPY docker/module-manager.py /usr/local/sbin/member-module
COPY entrypoint.sh /golden-entrypoint.sh
RUN chmod 755 /golden-entrypoint.sh /usr/local/sbin/member-install-modules /usr/local/sbin/member-module
ENTRYPOINT ["/golden-entrypoint.sh"]
