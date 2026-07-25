alias rcli := redis-cli
# open interactive redis cli
[group('redis')]
redis-cli:
    @docker exec -it log-pipeline-redis redis-cli

# inspect all items in redis stream
[group('redis')]
xrange:
    @docker exec -it log-pipeline-redis redis-cli XRANGE ingest_stream - +

# get total number of items in redis stream
[group('redis')]
xlen:
    @docker exec -it log-pipeline-redis redis-cli XLEN ingest_stream
