package main

import (
	"context"
	"fmt"
	"log"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/joho/godotenv"

	"github.com/versenilvis/log-pipeline/internal/config"
	"github.com/versenilvis/log-pipeline/internal/logger"
	"go.uber.org/zap"
)

func main() {
	logger.InitLogger()
	defer func() {
		if err := logger.Log.Sync(); err != nil {
			log.Printf("Log sync error (may be benign): %v\n", err)
		}
	}()

	if err := godotenv.Load(); err != nil {
		logger.Log.Info("no .env file found, using deploy env vars")
	} else {
		logger.Log.Info("using .env file for configuration")
	}

	cfg := config.LoadConfig()

	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()

	pool, err := pgxpool.New(ctx, cfg.Postgres.DSN)
	if err != nil {
		logger.Log.Fatal("failed to connect postgres", zap.Error(err))
	}
	defer pool.Close()

	logger.Log.Info("partition-manager started")

	now := time.Now()

	for i := range cfg.Partition.DaysAhead + 1 { // +1: include the 3rd day
		day := now.AddDate(0, 0, i)
		if err := createPartition(ctx, pool, day); err != nil {
			logger.Log.Error("failed to create partition", zap.String("day", day.Format("20060102")), zap.Error(err))
			continue // don't stop job on 1 day error, try next day
		}
	}

	// drop partitions older than retention days
	cutoff := now.AddDate(0, 0, -cfg.Partition.RetentionDays)
	if err := dropOldPartitions(ctx, pool, cutoff); err != nil {
		logger.Log.Error("failed to drop old partition", zap.String("day", cutoff.Format("20060102")), zap.Error(err))
	}

	logger.Log.Info("partition-manager finished, exiting")
}

func partitionName(day time.Time) string {
	return "entries_" + day.Format("20060102")
}

func createPartition(ctx context.Context, pool *pgxpool.Pool, day time.Time) error {
	name := partitionName(day)
	from := day.Format("2006-01-02")
	to := day.AddDate(0, 0, 1).Format("2006-01-02")

	sql := fmt.Sprintf(
		`CREATE TABLE IF NOT EXISTS %s PARTITION OF entries FOR VALUES FROM ('%s 00:00:00+07') TO ('%s 00:00:00+07')`,
		name, from, to,
	)

	_, err := pool.Exec(ctx, sql)
	if err != nil {
		return err
	}
	logger.Log.Info("ensured partition exists", zap.String("table", name))
	return nil
}

func dropOldPartitions(ctx context.Context, pool *pgxpool.Pool, cutoff time.Time) error {
	rows, err := pool.Query(ctx, `
		SELECT tablename FROM pg_tables
		WHERE schemaname = 'public' AND tablename LIKE 'entries_2%'
	`)
	if err != nil {
		return err
	}
	defer rows.Close()

	var toDrop []string
	for rows.Next() {
		var name string
		if err := rows.Scan(&name); err != nil {
			continue
		}
		dateStr := name[len("entries_"):]
		day, err := time.Parse("20060102", dateStr)
		if err != nil {
			continue
		}
		if day.Before(cutoff) {
			toDrop = append(toDrop, name)
		}
	}

	for _, name := range toDrop {
		sql := fmt.Sprintf(`DROP TABLE IF EXISTS %s`, name)
		if _, err := pool.Exec(ctx, sql); err != nil {
			logger.Log.Error("failed to drop partition", zap.String("table", name), zap.Error(err))
			continue
		}
		logger.Log.Info("dropped old partition", zap.String("table", name))
	}
	return nil
}