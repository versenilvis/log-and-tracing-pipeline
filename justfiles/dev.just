# run pipeline services (ingest, consumer, query) + 4 demo services concurrently
[group('dev')]
dev:
    @air -c .air.ingest.toml & \
     air -c .air.consumer.toml & \
     air -c .air.query.toml & \
     go run ./demo/payment-service & \
     go run ./demo/inventory-service & \
     go run ./demo/order-service & \
     go run ./demo/api-gateway & \
     wait

# run linter
[group('dev')]
lint:
    @golangci-lint run ./...

# run all tests
[group('dev')]
test:
    @go test ./... -v
