# Pip index overrides for internal builds. The defaults are the public
# upstreams, so `docker build .` without arguments is unchanged. Base images are
# resolved through the Docker daemon registry mirror and stay literal here.
#
# Internal build example:
#   docker build \
#     --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#     --build-arg PIP_TRUSTED_HOST=<mirror-host> \
#     -t qubership-mistral-operator .
ARG PIP_INDEX_URL=https://pypi.org/simple
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

FROM python:3.10.21-alpine3.24@sha256:8d62622e4ad0e5adfd01efecd25a0a5ea571a22aaaeff481796ce10828d46504 AS wheelhouse

ARG PIP_INDEX_URL
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

ENV PIP_INDEX_URL=${PIP_INDEX_URL} \
    PIP_EXTRA_INDEX_URL=${PIP_EXTRA_INDEX_URL} \
    PIP_TRUSTED_HOST=${PIP_TRUSTED_HOST}

RUN python --version && pip --version

WORKDIR /wheels
COPY build/requirements.txt requirements.txt
RUN pip install --no-cache-dir --upgrade pip==25.3 wheel && \
    pip wheel --no-cache-dir -r requirements.txt    -w /wheels

FROM python:3.10.21-alpine3.24@sha256:8d62622e4ad0e5adfd01efecd25a0a5ea571a22aaaeff481796ce10828d46504

ENV WORKDIR=/opt/operator/ \
    USER_UID=1001 \
    USER_NAME=mistral-operator

COPY build/requirements.txt requirements.txt
COPY build/user_setup /usr/local/bin
COPY build/entrypoint /usr/local/bin

COPY --from=wheelhouse /wheels /wheels
RUN pip install --no-cache-dir --upgrade pip==25.3 wheel && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt

# RUN pip install --upgrade pip==23.3 "setuptools==70.0.0"

COPY src/ ${WORKDIR}/

RUN chmod 777 /usr/local/bin/user_setup && \
chmod 777 /usr/local/bin/entrypoint && \
chmod -R 777 /opt/operator

RUN /usr/local/bin/user_setup

ENTRYPOINT ["/usr/local/bin/entrypoint"]

CMD ["sh", "-c", "kopf run -n ${WATCH_NAMESPACE} --standalone /opt/operator/handler.py"]

RUN find / -perm /6000 -type f -exec chmod a-s {} \; || true

USER ${USER_UID}
