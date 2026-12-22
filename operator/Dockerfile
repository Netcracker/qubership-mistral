# Package index overrides for internal builds. `docker build .` without arguments is unchanged.
# Base images are resolved through the Docker daemon registry mirror and stay literal here.
#
#   docker build --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#                -t qubership-mistral-operator .
ARG PIP_INDEX_URL=https://pypi.org/simple

FROM python:3.13.18-alpine3.24@sha256:9ef1a599f863231c3d91e941389bfdc4a2d6070557243d54df1a4e57015b960e AS wheelhouse

ARG PIP_INDEX_URL

RUN python --version && pip --version

WORKDIR /wheels
COPY build/requirements.txt requirements.txt
RUN pip install --no-cache-dir --upgrade pip==26.2.2 wheel && \
    pip wheel --no-cache-dir -r requirements.txt    -w /wheels && \
    pip wheel --no-cache-dir pytest                -w /wheels

# Unit tests  stage
FROM python:3.13.18-alpine3.24@sha256:9ef1a599f863231c3d91e941389bfdc4a2d6070557243d54df1a4e57015b960e AS unit-tests

ARG PIP_INDEX_URL

WORKDIR /opt/operator-src

COPY build/requirements.txt /tmp/requirements.txt
COPY --from=wheelhouse /wheels /wheels
RUN pip install --no-cache-dir --upgrade pip==26.2.2 wheel && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r /tmp/requirements.txt && \
    pip install --no-cache-dir --no-index --find-links=/wheels pytest

COPY src/ /opt/operator-src/src/
COPY deploy/cr.yaml /opt/operator-src/deploy/cr.yaml

RUN PYTHONPATH=/opt/operator-src/src pytest -q /opt/operator-src/src/tests

FROM unit-tests


ARG PIP_INDEX_URL

ENV WORKDIR=/opt/operator/ \
    USER_UID=1001 \
    USER_NAME=mistral-operator

COPY build/requirements.txt requirements.txt
COPY build/user_setup /usr/local/bin
COPY build/entrypoint /usr/local/bin

COPY --from=wheelhouse /wheels /wheels
RUN pip install --no-cache-dir --upgrade pip==26.2.2 wheel && \
    pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt


COPY src/ ${WORKDIR}/

RUN chmod 777 /usr/local/bin/user_setup && \
chmod 777 /usr/local/bin/entrypoint && \
chmod -R 777 /opt/operator

RUN /usr/local/bin/user_setup

ENTRYPOINT ["/usr/local/bin/entrypoint"]

CMD ["sh", "-c", "kopf run -n ${WATCH_NAMESPACE} --standalone /opt/operator/handler.py"]

RUN find / -perm /6000 -type f -exec chmod a-s {} \; || true

USER ${USER_UID}
