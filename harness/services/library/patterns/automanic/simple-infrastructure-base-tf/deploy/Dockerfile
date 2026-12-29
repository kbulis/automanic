FROM hashicorp/terraform:1.17

# Install latest tooling for possible integrated exec calls in various tf
# modules (i.e., use aws eks to log in to cluster for pushing helm charts).
RUN apk update && apk add --no-cache aws-cli kubectl helm envsubst jq

# Tweaking git to be cool with differences in host user and container user
# identity and permissions.
RUN git config --global --add safe.directory "*"

# Adding our entrypoint for executing terraform how we need it to run to
# support our build and deployment processes. Stripping carriage returns in
# case a windows checkout converted the script to crlf line endings.
COPY --chmod=755 entrypoint.sh /opt/deploy/entrypoint.sh
RUN sed -i 's/\r$//' /opt/deploy/entrypoint.sh

# Records datestamp to indicate what version of the tooling was deployed.
ARG BUILD_NOTES
RUN echo "Built on `date` ($BUILD_NOTES)" > /opt/deploy/builton.txt

# Turning off the aws cli pager, which otherwise pipes output through less
# whenever a tty is attached, padding the screen with ~ and waiting for
# input.
ENV AWS_PAGER=""

# Overriding entrypoint here.
ENTRYPOINT [ "/bin/sh", "/opt/deploy/entrypoint.sh" ]
