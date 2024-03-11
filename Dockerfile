FROM ubuntu:20.04

WORKDIR /root
RUN mkdir /root/.xonotic
RUN mkdir /root/.xonotic/data
COPY Xonotic .
ENTRYPOINT ["/root/xonotic-linux64-dedicated"]
