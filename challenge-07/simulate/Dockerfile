# Spin-up harness for Challenge-07.
#
# Builds fleetd and the lab servers, then runs one self-update against an evil
# mirror to show an unverified build getting installed and executed.
#
#   docker build -t fleetd-c07 -f simulate/Dockerfile .
#   docker run --rm fleetd-c07
#
FROM golang:1.24

WORKDIR /challenge

COPY app ./app
COPY simulate ./simulate

RUN chmod +x simulate/run.sh simulate/payload.sh

CMD ["bash", "./simulate/run.sh"]
