# start docker compose containers in background
[group('docker')]
up:
    @docker compose up -d

# rebuild docker compose images
[group('docker')]
build:
    @docker compose build

# stop and remove docker compose containers
[group('docker')]
down:
    @docker compose down

# follow docker compose logs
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
