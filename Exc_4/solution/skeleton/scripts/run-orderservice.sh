#!/bin/sh
set -e

docker build -t orderservice .

docker run -d \
  --name orderservice \
  --network host \
  --env-file debug.env \
  orderservice