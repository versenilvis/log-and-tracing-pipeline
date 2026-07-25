db_url := "postgres://" + env_var("DB_USER") + ":" + env_var("DB_PASSWORD") + "@localhost:" + env_var("DB_PORT") + "/" + env_var("DB_NAME") + "?sslmode=disable"

alias gen := gen-migration-files
alias genmg := gen-migration-files
# create a new migration sql file pair
[group('migrations')]
gen-migration-files:
    @migrate create -ext sql -dir migrations -seq create_entries_table

alias mgup := migrate-up
# apply all pending up migrations
[group('migrations')]
migrate-up:
    @migrate -path migrations -database "{{db_url}}" up

alias mgdown := migrate-down
# rollback to the last migration
[group('migrations')]
migrate-down:
    @migrate -path migrations -database "{{db_url}}" down 1

alias mgver := migrate-version
# print current database migration version
[group('migrations')]
migrate-version:
    @migrate -path migrations -database "{{db_url}}" version
