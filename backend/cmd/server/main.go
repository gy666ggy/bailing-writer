package main

import (
	"flag"
	"fmt"
	"log"
	"os"
	"os/signal"
	"syscall"

	"github.com/bailingwriter/backend/internal/api"
	"github.com/bailingwriter/backend/internal/config"
	"github.com/bailingwriter/backend/internal/store"
)

func main() {
	cfgPath := flag.String("c", "config.yaml", "config file path")
	flag.Parse()

	cfg, err := config.Load(*cfgPath)
	if err != nil {
		log.Fatalf("load config: %v", err)
	}

	db, err := store.Open(cfg.DBPath)
	if err != nil {
		log.Fatalf("open db: %v", err)
	}
	defer db.Close()

	srv := api.NewServer(cfg, db)
	go func() {
		addr := ":" + cfg.Port
		log.Printf("bailing writer backend listening on %s", addr)
		if err := srv.Start(addr); err != nil {
			log.Fatalf("server: %v", err)
		}
	}()

	// 优雅退出
	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit
	fmt.Println("\nshutting down...")
	if err := srv.Stop(); err != nil {
		log.Printf("stop: %v", err)
	}
}
