# generate go code from sql queries using sqlc
[group('gen')]
sqlc:
    @sqlc generate

# generate a random password 32 characters long for database
[group('gen')]
genpass:
    @openssl rand -hex 32
