package config

import (
	"errors"
	"os"
	"path/filepath"

	"gopkg.in/yaml.v3"
)

type Config struct {
	Port         string `yaml:"port"`
	DBPath       string `yaml:"db_path"`
	DataDir      string `yaml:"data_dir"`
	AuthToken    string `yaml:"auth_token"`
	JWTSecret    string `yaml:"jwt_secret"`
	AllowRegister bool  `yaml:"allow_register"`
	MaxUploadMB  int64  `yaml:"max_upload_mb"`
}

func Load(path string) (*Config, error) {
	cfg := &Config{
		Port:         "8080",
		DBPath:       "./data/bailing.db",
		DataDir:      "./data",
		AuthToken:    "change-me",
		JWTSecret:    "change-me",
		AllowRegister: false,
		MaxUploadMB:  50,
	}
	data, err := os.ReadFile(path)
	if err != nil && !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}
	if err == nil {
		if err := yaml.Unmarshal(data, cfg); err != nil {
			return nil, err
		}
	}
	// 环境变量覆盖
	if v := os.Getenv("BAILING_PORT"); v != "" {
		cfg.Port = v
	}
	if v := os.Getenv("BAILING_DB_PATH"); v != "" {
		cfg.DBPath = v
	}
	if v := os.Getenv("BAILING_DATA_DIR"); v != "" {
		cfg.DataDir = v
	}
	if v := os.Getenv("BAILING_AUTH_TOKEN"); v != "" {
		cfg.AuthToken = v
	}
	if v := os.Getenv("BAILING_JWT_SECRET"); v != "" {
		cfg.JWTSecret = v
	}
	// 确保 data 目录存在
	if err := os.MkdirAll(filepath.Dir(cfg.DBPath), 0755); err != nil {
		return nil, err
	}
	if err := os.MkdirAll(cfg.DataDir, 0755); err != nil {
		return nil, err
	}
	return cfg, nil
}
