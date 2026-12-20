
FROM ghcr.io/apertium/base:latest

# Use the latest base image.
# For reproducible builds, pin the image by digest instead of :latest.

LABEL org.opencontainers.image.title="Apertium Kabyle demo"
LABEL org.opencontainers.image.source="https://github.com/kabyle-specs/apertium-html-tools"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH"

# --------------------------------------------------
# System dependencies and language packages
# --------------------------------------------------

RUN apt-get update && apt-get install -y --no-install-recommends \
      autoconf automake ca-certificates curl gettext-base git nginx \
      nodejs npm python3-pip python3-venv apertium-all-dev apertium-eng \
      apertium-cat apertium-oci apertium-fra apertium-bre \
      apertium-fra-eng apertium-eng-cat apertium-fra-cat \
      apertium-oci-cat apertium-oci-fra apertium-br-fr \
    && npm install --global yarn@1.22.22 \
    && rm -rf /var/lib/apt/lists/*

# --------------------------------------------------
# Build latest Apertium Kabyle morphology
# --------------------------------------------------

RUN git clone https://github.com/athmanemokraoui/apertium-kab.git \
      /opt/apertium-kab \
    && cd /opt/apertium-kab \
    && autoreconf -fvi \
    && ./configure --prefix=/usr \
    && make -j"$(nproc)" \
    && make install

# --------------------------------------------------
# Build latest Apertium Kabyle-English pair
# --------------------------------------------------

RUN git clone https://github.com/athmanemokraoui/apertium-kab-eng.git \
      /opt/apertium-kab-eng \
    && cd /opt/apertium-kab-eng \
    && sed -i 's/apertium-tagger -u 2 -g/apertium-tagger -g/' modes.xml \
    && autoreconf -fvi \
    && ./configure --prefix=/usr \
    && make -j"$(nproc)" \
    && make install

# --------------------------------------------------
# Build experimental Amazigh monolingual skeletons (ber)
# Set --build-arg ENABLE_EXPERIMENTAL_BER=0 to disable.
# --------------------------------------------------

ARG ENABLE_EXPERIMENTAL_BER=1
RUN if [ "$ENABLE_EXPERIMENTAL_BER" = "1" ]; then \
      for lang in shy shi rif; do \
        git clone --depth 1 "https://github.com/athmanemokraoui/apertium-${lang}.git" \
          "/opt/apertium-${lang}" \
        && cd "/opt/apertium-${lang}" \
        && autoreconf -fvi \
        && ./configure --prefix=/usr \
        && make -j"$(nproc)" \
        && make install \
        && cp -f "/opt/apertium-${lang}/modes/${lang}-morph.mode" "/opt/apertium-${lang}/modes/${lang}-disam.mode" "/opt/apertium-${lang}/modes/${lang}-gener.mode" /usr/share/apertium/modes/; \
      done; \
    fi


# --------------------------------------------------
# Build experimental Kabyle-Tachelhit hub pair (kab-shi / shi-kab)
# --------------------------------------------------

RUN if [ "$ENABLE_EXPERIMENTAL_BER" = "1" ]; then \
      git clone --depth 1 https://github.com/athmanemokraoui/apertium-kab-shi.git \
        /opt/apertium-kab-shi \
      && mkdir -p /usr/share/apertium/apertium-kab-shi /usr/share/apertium/apertium-kab /usr/share/apertium/apertium-shi /usr/share/apertium/modes \
      && cp -f /opt/apertium-kab/kab.prob /usr/share/apertium/apertium-kab/kab.prob \
      && cp -f /opt/apertium-kab/kab.automorf.bin /opt/apertium-kab/kab.autogen.bin /usr/share/apertium/apertium-kab/ \
      && cp -f /opt/apertium-shi/shi.automorf.bin /opt/apertium-shi/shi.rlx.bin /opt/apertium-shi/shi.autogen.bin /usr/share/apertium/apertium-shi/ \
      && cd /opt/apertium-kab-shi \
      && lt-comp lr apertium-kab-shi.kab-shi.dix /usr/share/apertium/apertium-kab-shi/kab-shi.autobil.bin \
      && lt-comp rl apertium-kab-shi.kab-shi.dix /usr/share/apertium/apertium-kab-shi/shi-kab.autobil.bin \
      && apertium-validate-transfer apertium-kab-shi.kab-shi.t1x \
      && apertium-preprocess-transfer apertium-kab-shi.kab-shi.t1x /usr/share/apertium/apertium-kab-shi/kab-shi.t1x.bin \
      && apertium-validate-transfer apertium-kab-shi.shi-kab.t1x \
      && apertium-preprocess-transfer apertium-kab-shi.shi-kab.t1x /usr/share/apertium/apertium-kab-shi/shi-kab.t1x.bin \
      && cp -f apertium-kab-shi.kab-shi.t1x apertium-kab-shi.shi-kab.t1x /usr/share/apertium/apertium-kab-shi/ \
      && printf '%s\n' "lt-proc -w '/usr/share/apertium/apertium-kab/kab.automorf.bin' | apertium-tagger -g '/usr/share/apertium/apertium-kab/kab.prob' | apertium-pretransfer | lt-proc -b '/usr/share/apertium/apertium-kab-shi/kab-shi.autobil.bin' | apertium-transfer -b '/usr/share/apertium/apertium-kab-shi/apertium-kab-shi.kab-shi.t1x' '/usr/share/apertium/apertium-kab-shi/kab-shi.t1x.bin' | lt-proc -g '/usr/share/apertium/apertium-shi/shi.autogen.bin'" > /usr/share/apertium/modes/kab-shi.mode \
      && printf '%s\n' "lt-proc -w '/usr/share/apertium/apertium-shi/shi.automorf.bin' | cg-proc -w '/usr/share/apertium/apertium-shi/shi.rlx.bin' | apertium-pretransfer | lt-proc -b '/usr/share/apertium/apertium-kab-shi/shi-kab.autobil.bin' | apertium-transfer -b '/usr/share/apertium/apertium-kab-shi/apertium-kab-shi.shi-kab.t1x' '/usr/share/apertium/apertium-kab-shi/shi-kab.t1x.bin' | lt-proc -g '/usr/share/apertium/apertium-kab/kab.autogen.bin'" > /usr/share/apertium/modes/shi-kab.mode; \
    fi

# --------------------------------------------------
# Install latest Apertium APy
# --------------------------------------------------

RUN git clone https://github.com/apertium/apertium-apy.git \
      /opt/apertium-apy \
    && cd /opt/apertium-apy \
    && make langNames.db \
    && python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir \
      'tornado>=4.2,<7' 'lxml' \
    && /opt/venv/bin/pip install --no-cache-dir .

# --------------------------------------------------
# Build frontend
# --------------------------------------------------

WORKDIR /opt/app

COPY package.json yarn.lock ./

RUN yarn install --frozen-lockfile

COPY . ./

# --------------------------------------------------
# APy integration and translation tests
# --------------------------------------------------

RUN set -eux; \
    apertium-apy /usr/share/apertium/modes --port 2737 \
      >/tmp/apy-build.log 2>&1 & \
    APY_PID=$!; \
    trap 'kill "$APY_PID" 2>/dev/null || true' EXIT; \
    for i in $(seq 1 60); do \
      curl --fail --silent http://127.0.0.1:2737/list >/dev/null && break; \
      sleep 1; \
    done; \
    curl --fail --silent http://127.0.0.1:2737/list >/dev/null; \
    \
    echo "===== Testing direct Kabyle-English ====="; \
    curl --fail --silent --show-error \
      --data 'langpair=kab%7Ceng&q=Azul' \
      http://127.0.0.1:2737/translate \
      | grep -q '"responseStatus": 200'; \
    \
    echo "===== Testing installed direct pairs ====="; \
    for pair in \
      'eng|fra' 'fra|eng' \
      'eng|cat' 'cat|eng' \
      'fra|cat' 'cat|fra' \
      'oci|cat' 'cat|oci' \
      'oci|fra' 'fra|oci' \
      'bre|fra'; do \
      echo "Testing $pair"; \
      curl --fail --silent --show-error --max-time 60 \
        --data-urlencode "langpair=$pair" \
        --data 'q=test' \
        http://127.0.0.1:2737/translate \
        | grep -q '"responseStatus": 200'; \
    done; \
    \
    echo "===== Testing existing translation chains ====="; \
    for chain in 'kab|cat' 'bre|kab'; do \
      echo "Testing $chain"; \
      curl --fail --silent --show-error --max-time 120 \
        --data-urlencode "langpairs=$chain" \
        --data 'q=test' \
        http://127.0.0.1:2737/translateChain \
        | grep -q '"responseStatus": 200'; \
    done; \
    \
    echo "===== Checking French to Breton ====="; \
    if curl --silent --show-error --max-time 120 \
      --data-urlencode 'langpair=fra|bre' \
      --data 'q=water' \
      http://127.0.0.1:2737/translate \
      | grep -q '"responseStatus": 200'; then \
      echo "French to Breton is available"; \
    else \
      echo "WARNING: French to Breton is not installed"; \
    fi; \
    \
    echo "===== Checking Kabyle to Breton pivot ====="; \
    if curl --silent --show-error --max-time 120 \
      --data-urlencode 'langpairs=kab|bre' \
      --data 'q=aman' \
      http://127.0.0.1:2737/translateChain \
      | grep -q '"responseStatus": 200'; then \
      echo "Kabyle to Breton pivot is available"; \
    else \
      echo "WARNING: No Kabyle to Breton route"; \
    fi; \
    \
    if [ "$ENABLE_EXPERIMENTAL_BER" = "1" ]; then \
      echo "===== Checking experimental kab-shi / shi-kab ====="; \
      RESP_KS="$(curl -fsS --get --data-urlencode 'langpair=kab|shi' --data-urlencode 'q=tameṭṭut' http://127.0.0.1:2737/translate)"; \
      echo "kab|shi => $RESP_KS"; \
      echo "$RESP_KS" | grep -q '"responseStatus": 200'; \
      RESP_SK="$(curl -fsS --get --data-urlencode 'langpair=shi|kab' --data-urlencode 'q=tigmmi' http://127.0.0.1:2737/translate)"; \
      echo "shi|kab => $RESP_SK"; \
      echo "$RESP_SK" | grep -q '"responseStatus": 200'; \
      echo "OK: kab|shi and shi|kab live"; \
    fi; \
    if [ "$ENABLE_EXPERIMENTAL_BER" = "1" ]; then \
      echo "===== Checking experimental ber analyzers & generators ====="; \
      for lang in shy shi rif; do \
        echo "Checking ${lang}-morph and ${lang}-gener"; \
        curl --fail --silent http://127.0.0.1:2737/list?q=analyzers | grep -q "\"${lang}\""; \
        curl --fail --silent http://127.0.0.1:2737/list?q=generators | grep -q "\"${lang}\""; \
      done; \
    fi; \
    \
    BUILD_APY_URL=http://127.0.0.1:2737 yarn build --prod

# --------------------------------------------------
# Nginx and startup
# --------------------------------------------------

COPY render/nginx.conf.template /opt/nginx.conf.template
COPY render/entrypoint.sh /opt/entrypoint.sh

RUN chmod +x /opt/entrypoint.sh

EXPOSE 10000

ENTRYPOINT ["/opt/entrypoint.sh"]
