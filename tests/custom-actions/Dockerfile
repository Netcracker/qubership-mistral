# Package index overrides for internal builds. The defaults are the public
# upstreams, so `docker build .` without arguments is unchanged.
#
# Internal build example:
#   docker build \
#     --build-arg PIP_INDEX_URL=<mirror>/api/pypi/simple \
#     --build-arg PIP_TRUSTED_HOST=<mirror-host> \
#     -t custom-actions .
ARG PIP_INDEX_URL=https://pypi.org/simple
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

# It's a Mistral Docker image. You should use the Mistral version 5.1.0 and more.
FROM dp-mistral

ARG PIP_INDEX_URL
ARG PIP_EXTRA_INDEX_URL
ARG PIP_TRUSTED_HOST

ENV PIP_INDEX_URL=${PIP_INDEX_URL} \
    PIP_EXTRA_INDEX_URL=${PIP_EXTRA_INDEX_URL} \
    PIP_TRUSTED_HOST=${PIP_TRUSTED_HOST}

USER root

# An your source of actions will be here
ENV CUSTOM_ACTIONS_SOURCE_FOLDER="/opt/test-actions"
# Change to root user to avoid a problems with verivication of the Linux rights

ADD requirements.txt "${CUSTOM_ACTIONS_SOURCE_FOLDER}/requirements.txt"
RUN pip install -r "${CUSTOM_ACTIONS_SOURCE_FOLDER}/requirements.txt"

# Add source of your action to the Mistral image
ADD . "${CUSTOM_ACTIONS_SOURCE_FOLDER}"
# Install the your library with Mistral actions
RUN pip install --no-dependencies --no-cache-dir -e "${CUSTOM_ACTIONS_SOURCE_FOLDER}"