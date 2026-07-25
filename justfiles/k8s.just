# setup k3d cluster and deploy all k8s manifests
[group('k8s')]
k8s-setup: k8s-cluster-create k8s-import k8s-import-demo k8s-import-partition-manager k8s-apply
    @echo "--- All applied. Run 'just k8s-status' to check pods ---"

# create local k3d cluster
[group('k8s')]
k8s-cluster-create:
    @k3d cluster create log-pipeline-cluster

# delete local k3d cluster
[group('k8s')]
k8s-clean:
    @k3d cluster delete log-pipeline-cluster

# build core services docker images for k8s
[group('k8s')]
k8s-build:
    @docker build -t log-pipeline-ingest:local --build-arg SERVICE_PATH=./cmd/ingest .
    @docker build -t log-pipeline-consumer:local --build-arg SERVICE_PATH=./cmd/consumer .
    @docker build -t log-pipeline-query:local --build-arg SERVICE_PATH=./cmd/query .

# import core services images into k3d cluster
[group('k8s')]
k8s-import: k8s-build
    @k3d image import log-pipeline-ingest:local log-pipeline-consumer:local log-pipeline-query:local -c log-pipeline-cluster

# build demo services docker images for k8s
[group('k8s')]
k8s-build-demo:
    @docker build -t log-pipeline-api-gateway:local --build-arg SERVICE_PATH=./demo/api-gateway .
    @docker build -t log-pipeline-order-service:local --build-arg SERVICE_PATH=./demo/order-service .
    @docker build -t log-pipeline-payment-service:local --build-arg SERVICE_PATH=./demo/payment-service .
    @docker build -t log-pipeline-inventory-service:local --build-arg SERVICE_PATH=./demo/inventory-service .

# build partition manager docker image for k8s
[group('k8s')]
k8s-build-partition-manager:
    @docker build -t log-pipeline-partition-manager:local --build-arg SERVICE_PATH=./cmd/partition-manager .

# import partition manager image into k3d cluster
[group('k8s')]
k8s-import-partition-manager: k8s-build-partition-manager
    @k3d image import log-pipeline-partition-manager:local -c log-pipeline-cluster

alias k8s-demo := k8s-import-demo
# import demo services images into k3d cluster
[group('k8s')]
k8s-import-demo: k8s-build-demo
    @k3d image import log-pipeline-api-gateway:local log-pipeline-order-service:local log-pipeline-payment-service:local log-pipeline-inventory-service:local -c log-pipeline-cluster

# apply all k8s manifests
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

# check pod status in log-pipeline namespace
[group('k8s')]
k8s-status:
    @kubectl get pods -n log-pipeline

# test end-to-end log ingest and query in k8s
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

# test checkout flow in k8s
[group('k8s')]
k8s-test-checkout:
    @kubectl exec -n log-pipeline deploy/query -- wget -qO- --post-data='' http://api-gateway:9000/checkout
    @sleep 2
    @echo "--- Spans in Postgres ---"
    @kubectl exec -n log-pipeline postgres-0 -- psql -U logpipeline -d logpipeline -c "SELECT trace_id, service, span_name, status, duration_ms, parent_span_id FROM entries WHERE type='span' ORDER BY created_at DESC LIMIT 10"

# test manual execution of partition manager cronjob
[group('k8s')]
k8s-test-partition:
    @kubectl create job --from=cronjob/partition-manager manual-test-$(date +%s) -n log-pipeline
    @sleep 3
    @kubectl get jobs -n log-pipeline
    @echo "--- Run: kubectl logs -n log-pipeline job/<job-name> to see output ---"

# delete temporary test pod
[group('k8s')]
k8s-deltest:
    @kubectl delete pod test-curl -n log-pipeline
