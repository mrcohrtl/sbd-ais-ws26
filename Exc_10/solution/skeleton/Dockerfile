# copied form my Exercise 4

# first build with go image
FROM golang:1.27 AS builder

WORKDIR /app
COPY . .

# Run build script
RUN chmod +x scripts/build-application.sh && ./scripts/build-application.sh

# End builder stage


FROM alpine:latest
WORKDIR /app
# copy the compiled binary from the builder stage
COPY --from=builder /app/ordersystem /app/ordersystem

CMD ["/app/ordersystem"]
