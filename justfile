# NOTE: RUN "just -l" TO QUICKLY VIEW ALL COMMANDS

set dotenv-load

db_url := "postgres://" + env_var("DB_USER") + ":" + env_var("DB_PASSWORD") + "@localhost:" + env_var("DB_PORT") + "/" + env_var("DB_NAME") + "?sslmode=disable"

alias genmg := gen-migration-files
[group('migrations')]
gen-migration-files:
    @migrate create -ext sql -dir migrations -seq create_entries_table

alias mgup := migrate-up
[group('migrations')]
migrate-up:
    @migrate -path migrations -database "{{db_url}}" up

alias mgdown := migrate-down
# rollback to the last migration
[group('migrations')]
migrate-down:
    @migrate -path migrations -database "{{db_url}}" down 1

alias mgver := migrate-version
[group('migrations')]
migrate-version:
    @migrate -path migrations -database "{{db_url}}" version

# generate a random password 32 characters long for database
[group('gen')]
genpass:
    @openssl rand -hex 32

# gen code from sql
[group('gen')]
sqlc:
    @sqlc generate

[group('docker')]
up:
    @docker compose up -d

[group('docker')]
build:
    @docker compose build

[group('docker')]
down:
    @docker compose down

[group('docker')]
logs *args="ingest consumer query":
    @docker compose logs -f {{args}}

# quick view db tables instead of opening db editor
[group('docker')]
checkdb:
    @docker exec -it log-pipeline-db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "\d entries"'

# quick view db data instead of opening db editor
[group('docker')]
showdb:
    @docker exec -it log-pipeline-db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT id, type, service, message, created_at FROM entries ORDER BY id DESC LIMIT 5;"'

alias rcli := redis-cli
[group('redis')]
redis-cli:
    @docker exec -it log-pipeline-redis redis-cli

# redis xrange
[group('redis')]
xrange:
    @docker exec -it log-pipeline-redis redis-cli XRANGE ingest_stream - +

# redis xlen
[group('redis')]
xlen:
    @docker exec -it log-pipeline-redis redis-cli XLEN ingest_streamv

# run linter
[group('dev')]
lint:
    @golangci-lint run ./...

# run all tests
[group('dev')]
test:
    @go test ./... -v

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

# send a test checkout request to api-gateway
[group('demo')]
checkout:
    @curl -i -X POST http://localhost:9000/checkout

# connect to websocket live tailing stream
[group('demo')]
ws:
    @npx -y wscat -c ws://localhost:8081/v1/logs/stream

[group('k8s')]
k8s-setup: k8s-cluster-create k8s-import k8s-import-demo k8s-import-partition-manager k8s-apply
    @echo "--- All applied. Run 'just k8s-status' to check pods ---"

[group('k8s')]
k8s-cluster-create:
    @k3d cluster create log-pipeline-cluster

[group('k8s')]
k8s-build:
    @docker build -t log-pipeline-ingest:local --build-arg SERVICE_PATH=./cmd/ingest .
    @docker build -t log-pipeline-consumer:local --build-arg SERVICE_PATH=./cmd/consumer .
    @docker build -t log-pipeline-query:local --build-arg SERVICE_PATH=./cmd/query .

[group('k8s')]
k8s-import: k8s-build
    @k3d image import log-pipeline-ingest:local log-pipeline-consumer:local log-pipeline-query:local -c log-pipeline-cluster

[group('k8s')]
k8s-build-demo:
    @docker build -t log-pipeline-api-gateway:local --build-arg SERVICE_PATH=./demo/api-gateway .
    @docker build -t log-pipeline-order-service:local --build-arg SERVICE_PATH=./demo/order-service .
    @docker build -t log-pipeline-payment-service:local --build-arg SERVICE_PATH=./demo/payment-service .
    @docker build -t log-pipeline-inventory-service:local --build-arg SERVICE_PATH=./demo/inventory-service .

[group('k8s')]
k8s-build-partition-manager:
    @docker build -t log-pipeline-partition-manager:local --build-arg SERVICE_PATH=./cmd/partition-manager .

[group('k8s')]
k8s-import-partition-manager: k8s-build-partition-manager
    @k3d image import log-pipeline-partition-manager:local -c log-pipeline-cluster

alias k8s-demo := k8s-import-demo
[group('k8s')]
k8s-import-demo: k8s-build-demo
    @k3d image import log-pipeline-api-gateway:local log-pipeline-order-service:local log-pipeline-payment-service:local log-pipeline-inventory-service:local -c log-pipeline-cluster

[group('k8s')]
k8s-apply:
    @kubectl apply -f k8s/namespace.yaml
    @kubectl apply -f k8s/configmap.yaml
    @kubectl apply -f k8s/secret.local.yaml
    @kubectl apply -f k8s/postgres-statefulset.yaml
    @kubectl apply -f k8s/redis-statefulset.yaml
    @kubectl apply -f k8s/ingest-deployment.yaml
    @kubectl apply -f k8s/consumer-deployment.yaml
    @kubectl apply -f k8s/query-deployment.yaml
    @kubectl apply -f k8s/demo-services-deployment.yaml
    @kubectl apply -f k8s/partition-manager-cronjob.yaml

[group('k8s')]
k8s-status:
    @kubectl get pods -n log-pipeline

[group('k8s')]
k8s-test:
    @kubectl exec -n log-pipeline deploy/query -- wget -qO- --post-data='{"entries":[{"type":"log","trace_id":"11111111-1111-1111-1111-111111111111","service":"k8s-test","level":"info","message":"hello from k8s","timestamp":"2026-07-24T12:00:00Z"}]}' \
        --header='Content-Type: application/json' \
        http://ingest:8080/v1/ingest
    @sleep 2
    @echo "--- Postgres ---"
    @kubectl exec -n log-pipeline postgres-0 -- psql -U logpipeline -d logpipeline -c "SELECT * FROM entries WHERE service='k8s-test';"
    @echo "--- Query API ---"
    @kubectl exec -n log-pipeline deploy/query -- wget -qO- "http://query:8081/v1/logs?service=k8s-test"

[group('k8s')]
k8s-test-partition:
    @kubectl create job --from=cronjob/partition-manager manual-test-$(date +%s) -n log-pipeline
    @sleep 3
    @kubectl get jobs -n log-pipeline
    @echo "--- Run: kubectl logs -n log-pipeline job/<job-name> to see output ---"

# NOTE: wget --post-data='' requires empty data because the /checkout route doesn't require a body
# If wget reports an error due to a missing -O during POST, change it to wget -qO- --post-data=''
# or try wget --method=POST -qO- depending on your Alpine wget version
[group('k8s')]
k8s-test-checkout:
    @kubectl exec -n log-pipeline deploy/query -- wget -qO- --post-data='' http://api-gateway:9000/checkout
    @sleep 2
    @echo "--- Spans in Postgres ---"
    @kubectl exec -n log-pipeline postgres-0 -- psql -U logpipeline -d logpipeline -c "SELECT trace_id, service, span_name, status, duration_ms, parent_span_id FROM entries WHERE type='span' ORDER BY created_at DESC LIMIT 10"

[group('k8s')]
k8s-clean:
    @k3d cluster delete log-pipeline-cluster

[group('k8s')]
k8s-deltest:
    @kubectl delete pod test-curl -n log-pipeline
