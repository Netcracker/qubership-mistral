# Registry and mirror overrides for internal builds. The defaults are the public
# upstreams, so `docker build .` without arguments is unchanged. Base images are
# resolved through the Docker daemon registry mirror and stay literal here.
#
# Internal build example:
#   docker build \
#     --build-arg APK_MAIN_REPO=<mirror>/alpine/v3.24/main \
#     --build-arg APK_COMMUNITY_REPO=<mirror>/alpine/v3.24/community \
#     --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#     --build-arg PIP_TRUSTED_HOST=<mirror-host> \
#     -t dp-mistral-tests .
ARG APK_MAIN_REPO=https://dl-cdn.alpinelinux.org/alpine/v3.24/main
ARG APK_COMMUNITY_REPO=https://dl-cdn.alpinelinux.org/alpine/v3.24/community
ARG PIP_INDEX_URL=https://pypi.org/simple
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

FROM ghcr.io/netcracker/qubership-docker-integration-tests:0.6.4@sha256:846e5f8f93fc850a64e261b0a9df7a1091aafbd8617d51f0fd9a6b6adca3464a

ARG APK_MAIN_REPO
ARG APK_COMMUNITY_REPO
ARG PIP_INDEX_URL
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

ENV PIP_INDEX_URL=${PIP_INDEX_URL} \
    PIP_EXTRA_INDEX_URL=${PIP_EXTRA_INDEX_URL} \
    PIP_TRUSTED_HOST=${PIP_TRUSTED_HOST}

ENV ROBOT_OUTPUT=${ROBOT_HOME}/output \
    DISTR_DIR=/tmp/deps \
    SERVICE_CHECKER_SCRIPT=${ROBOT_HOME}/mistral_pods_checker.py \
    SERVICE_CHECKER_SCRIPT_TIMEOUT=500 \
    STATUS_WRITING_ENABLED=true \
    IS_SHORT_STATUS_MESSAGE=false

RUN mkdir -p ${ROBOT_OUTPUT}

COPY requirements.txt ${ROBOT_HOME}/requirements.txt
COPY mistral_pods_checker.py ${ROBOT_HOME}/mistral_pods_checker.py
COPY sitecustomize.py /tmp/sitecustomize.py
COPY entrypoint.sh /entrypoint.sh
COPY . ${ROBOT_HOME}

# # Add necessary packages
# RUN apk update && \
#     apk add --no-cache \
#       libffi-dev \
#       libpq-dev \
#       libressl-dev \
#       libxml2-dev \
#       libxslt-dev \
#       yaml-dev \
#       gettext \
#       procps \
#       curl \
#       git \
#       gcc \
#       make \
#       musl-dev \
#       libuv \
#       libuv-dev \
#       unzip \
#       wget \
#       bash

# Upgrade all tools to avoid vulnerabilities
RUN set -x && printf '%s\n%s\n' "${APK_MAIN_REPO}" "${APK_COMMUNITY_REPO}" > /etc/apk/repositories && \
    apk upgrade --no-cache --available

RUN set -x \
    && pip3 install --upgrade pip==25.3 wheel \
    && pip3 install -r ${ROBOT_HOME}/requirements.txt \
    && rm -rf /var/cache/apk/*

RUN python3 -c "import site, shutil; shutil.copy('/tmp/sitecustomize.py', site.getsitepackages()[0] + '/sitecustomize.py')"

RUN chmod 777 ${ROBOT_HOME}/tests && chmod 777 ${ROBOT_OUTPUT}

RUN chmod +x /entrypoint.sh

USER 1000:0

ENTRYPOINT ["/entrypoint.sh"]
CMD ["run-robot"]

# Expose the port
EXPOSE 8080
VOLUME ["${ROBOT_OUTPUT}"]
