FROM alpine:latest AS build

# Modes are set here, since a windows checkout marks every file executable.
COPY automanic /library/automanic
RUN chmod -R a=r,u+w,a+X /library \
    && find /library -name "*.sh" -exec chmod a+x {} + \
    && tar -czf /automanic.tgz -C /library automanic

FROM alpine:latest

COPY --from=build /automanic.tgz /usr/local/share/automanic.tgz
COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

WORKDIR /working

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
