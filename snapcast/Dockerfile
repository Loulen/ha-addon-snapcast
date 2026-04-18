FROM alpine:3.21

RUN echo "@testing http://dl-cdn.alpinelinux.org/alpine/edge/testing" >> /etc/apk/repositories \
    && apk add --no-cache \
        snapcast \
        librespot@testing \
        shairport-sync@testing \
        alsa-utils \
        jq \
        bash \
        gettext

COPY run.sh /run.sh
COPY snapserver.conf.template /snapserver.conf.template
RUN chmod +x /run.sh

CMD ["/run.sh"]
