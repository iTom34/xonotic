FROM ubuntu:24.04

# tini as PID 1: the server has no signal handler, and as PID 1 it ignored
# docker stop's SIGTERM (killed after 10 s); -e 143 reports that stop as exit 0
RUN apt-get update \
    && apt-get install -y --no-install-recommends tini \
    && rm -rf /var/lib/apt/lists/*

# Same layout as before: game in /root, user data (server.cfg) in /root/.xonotic
WORKDIR /root
RUN mkdir -p /root/.xonotic/data

# build.sh extracts only what the dedicated server needs into Xonotic/
COPY Xonotic/ .

EXPOSE 26000/udp
ENTRYPOINT ["/usr/bin/tini", "-e", "143", "--", "/root/xonotic-linux64-dedicated"]
