# Package mirror overrides for internal builds. `docker build .` without arguments is unchanged.
# Base images are resolved through the Docker daemon registry mirror and stay literal here.
# The apk mirror must serve <APK_REPO>/v<alpine major.minor>/{main,community}.
#
#   docker build --build-arg APK_REPO=<mirror>/alpine \
#                --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#                -f mistral21/Dockerfile -t qubership-mistral-21 .
ARG APK_REPO=""
ARG PIP_INDEX_URL=https://pypi.org/simple

# The build context of this image is the repository root, so .git is available and
# the metadata is read from git. This stage is discarded; only version.json is
# copied out of it, and the final stage copies mistral21/ exclusively.
FROM alpine:3.25@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc AS gitmeta

ARG APK_REPO

WORKDIR /repo

RUN set -eu; \
    if [ -n "$APK_REPO" ]; then \
      alpine_release="$(cat /etc/alpine-release)"; \
      apk_mirror="${APK_REPO%/}/v${alpine_release%.*}"; \
      printf '%s\n' "$apk_mirror/main" "$apk_mirror/community" > /etc/apk/repositories; \
    fi

RUN apk add --no-cache git

COPY . /repo

RUN BRANCH=$(git rev-parse --abbrev-ref HEAD) && \
    ID=$(git rev-parse HEAD) && \
    COMMIT_DATE=$(date) && \
    printf '{"git": {"branch": "%s", "id": "%s", "time": "%s"}, "mistral": {"version": "21.0.0"}}\n' \
        "$BRANCH" "$ID" "$COMMIT_DATE" > /repo/version.json

FROM python:3.13.18-alpine3.25@sha256:8f4d8ec8d5b2dfa4e337d6d8daf296a1f71203635ba2a1986873e3f617ec8391 AS wheelhouse

ARG APK_REPO
ARG PIP_INDEX_URL

RUN python --version && pip --version

RUN set -eu; \
    if [ -n "$APK_REPO" ]; then \
      alpine_release="$(cat /etc/alpine-release)"; \
      apk_mirror="${APK_REPO%/}/v${alpine_release%.*}"; \
      printf '%s\n' "$apk_mirror/main" "$apk_mirror/community" > /etc/apk/repositories; \
    fi

RUN apk add --no-cache \
    alpine-sdk \
    libffi-dev \
    libpq-dev \
    libxml2-dev \
    libxslt-dev \
    yaml-dev \
    gcc \
    make \
    musl-dev \
    libuv-dev \
    librdkafka-dev

WORKDIR /wheels
COPY mistral21/requirements.txt mistral21/nc_requirements-21.txt mistral21/test-requirements.txt /tmp/
RUN python --version && pip --version && \
    pip install --no-cache-dir --upgrade pip==26.2.2 wheel && \
    pip wheel --no-cache-dir -r /tmp/requirements.txt    -w /wheels && \
    pip wheel --no-cache-dir -r /tmp/nc_requirements-21.txt -w /wheels && \
    pip wheel --no-cache-dir -r /tmp/test-requirements.txt -w /wheels

# Unit tests stage
FROM python:3.13.18-alpine3.25@sha256:8f4d8ec8d5b2dfa4e337d6d8daf296a1f71203635ba2a1986873e3f617ec8391 AS unit-tests

ARG APK_REPO
ARG PIP_INDEX_URL

SHELL ["/bin/sh", "-c"]
ENV PBR_VERSION="21.0.0"

RUN set -eu; \
    if [ -n "$APK_REPO" ]; then \
      alpine_release="$(cat /etc/alpine-release)"; \
      apk_mirror="${APK_REPO%/}/v${alpine_release%.*}"; \
      printf '%s\n' "$apk_mirror/main" "$apk_mirror/community" > /etc/apk/repositories; \
    fi; \
    apk add --no-cache librdkafka libuv libpq bash

WORKDIR /opt/mistral

COPY mistral21/ /opt/mistral
COPY --from=wheelhouse /wheels /wheels

RUN pip install --no-cache-dir --upgrade pip==26.2.2 wheel && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r nc_requirements-21.txt && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r test-requirements.txt && \
    pip install --no-dependencies --no-cache-dir --no-build-isolation -e /opt/mistral --config-settings editable_mode=compat

RUN bash tools/prepare_db.sh sqlite && \
    stestr run --color

FROM unit-tests

ARG APK_REPO
ARG PIP_INDEX_URL

LABEL "maintainer"="Vadim Zelenevskii wortellen@gmail.com"

SHELL ["/bin/sh", "-c"]
ENV MISTRAL_HOME=/opt/mistral \
    CONFIGS_HOME=/opt/mistral \
    MOUNT_CONFIGS_HOME=/opt/mistral/mount_configs \
    SECURITY_PROFILE=dev \
    AUTH_ENABLE=False \
    CONFIG=/opt/mistral/mistral.conf \
    RABBIT_USER='mistral_user' \
    RABBIT_PASSWORD="" \
    RABBIT_ADMIN_USER='guest' \
    RABBIT_ADMIN_PASSWORD="" \
    RABBIT_VHOST='mistral' \
    RABBIT_HOST='rabbitmq' \
    RABBIT_PORT='5672' \
    QUEUE_NAME_PREFIX="project_name" \
    PG_USER='postgres' \
    PG_PASSWORD="" \
    PG_HOST='postgres' \
    PG_PORT='5432' \
    PG_DB_NAME='mistral' \
    SERVER='all' \
    DEBUG_LOG="False" \
    RPC_IMPLEMENTATION="oslo" \
    OS_MISTRAL_URL="http://localhost:8989/v2" \
    MONITORING_ENABLED="False" \
    MONITORING_EXECUTION_DELAY="" \
    METRIC_COLLECTION_INTERVAL="30" \
    RECOVERY_ENABLED="True" \
    RECOVERY_INTERVAL="30" \
    HANG_INTERVAL="300" \
    KAFKA_NOTIFICATIONS_ENABLED="False" \
    KAFKA_HOST="0.0.0.0" \
    KAFKA_TOPIC="mistral_notifications" \
    KAFKA_CONSUMER_GROUP_ID="notification_consumer_group" \
    KAFKA_SECURITY_ENABLED="False" \
    KAFKA_SASL_PLAIN_USERNAME="" \
    KAFKA_SASL_PLAIN_PASSWORD="" \
    SKIP_RABBIT_USER_CREATION="False" \
    MISTRAL_TLS_ENABLED="False" \
    MISTRAL_MONITORING_TLS_ENABLED="False" \
    RABBITMQ_TLS_ENABLED="False" \
    KAFKA_TLS_ENABLED="False" \
    PGSSLMODE="prefer" \
    PGSSLCERT="/opt/mistral/mount_configs/tls/tls.crt" \
    PGSSLKEY="/opt/mistral/mount_configs/tls/tls.key" \
    PGSSLROOTCERT="/opt/mistral/mount_configs/tls/ca.crt" \
    PBR_VERSION="21.0.0"

RUN mkdir -p "${CONFIGS_HOME}" && \
    mkdir -p "${MOUNT_CONFIGS_HOME}" && \
    mkdir -p "${MOUNT_CONFIGS_HOME}/custom"

RUN set -eu; \
    if [ -n "$APK_REPO" ]; then \
      alpine_release="$(cat /etc/alpine-release)"; \
      apk_mirror="${APK_REPO%/}/v${alpine_release%.*}"; \
      printf '%s\n' "$apk_mirror/main" "$apk_mirror/community" > /etc/apk/repositories; \
    fi

RUN apk upgrade --no-cache && \
    apk add --no-cache \
    gettext-envsubst \
    procps \
    curl \
    git \
    libuv \
    librdkafka \
    bash \
    postgresql18-client

WORKDIR $CONFIGS_HOME
COPY mistral21/ $MISTRAL_HOME

COPY --from=gitmeta /repo/version.json /opt/mistral/version.json

COPY mistral21/requirements.txt mistral21/nc_requirements-21.txt ./
COPY --from=wheelhouse /wheels /wheels
RUN pip install --no-cache-dir --upgrade pip==26.2.2 wheel && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r nc_requirements-21.txt && \
    pip install --no-dependencies --no-cache-dir --no-build-isolation -e $MISTRAL_HOME --config-settings editable_mode=compat && \
    cp -r $MISTRAL_HOME/config/* $CONFIGS_HOME && \
    chmod -R 777 $CONFIGS_HOME && chmod 777 $CONFIGS_HOME

# RUN pip install --upgrade pip==23.3 "setuptools==70.0.0"

RUN python -c "import uuid; print(uuid.uuid4())" > \
            /opt/mistral/mistral_version

VOLUME /opt/mistral

EXPOSE 8989 9090
USER 1005000:1005000

RUN find / -perm /6000 -type f -exec chmod a-s {} \; || true

ENTRYPOINT ["./envs.sh"]
CMD ["./start.sh"]
