package api

import (
	"context"
	"database/sql"
	"net/http"
	"time"

	"github.com/bailingwriter/backend/internal/auth"
	"github.com/bailingwriter/backend/internal/config"
	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"
)

type Server struct {
	cfg  *config.Config
	db   *sql.DB
	http *http.Server
}

func NewServer(cfg *config.Config, db *sql.DB) *Server {
	return &Server{cfg: cfg, db: db}
}

func (s *Server) router() *gin.Engine {
	gin.SetMode(gin.ReleaseMode)
	r := gin.New()
	r.Use(gin.Recovery())
	r.Use(gin.LoggerWithConfig(gin.LoggerConfig{SkipPaths: []string{"/healthz"}}))
	r.Use(cors.New(cors.Config{
		AllowOriginFunc:  func(string) bool { return true },
		AllowMethods:     []string{"GET", "POST", "PUT", "DELETE", "OPTIONS"},
		AllowHeaders:     []string{"Origin", "Content-Type", "Authorization"},
		ExposeHeaders:    []string{"Content-Length"},
		AllowCredentials: true,
		MaxAge:           12 * time.Hour,
	}))

	r.GET("/healthz", func(c *gin.Context) { c.JSON(http.StatusOK, gin.H{"ok": true}) })

	api := r.Group("/api")
	// 登录接口不需要鉴权
	api.POST("/auth/login", s.handleLogin)

	// 鉴权中间件
	authed := api.Group("/")
	authed.Use(auth.Middleware(s.cfg.AuthToken, s.cfg.JWTSecret))

	h := &Handlers{db: s.db, cfg: s.cfg}

	// 书籍
	authed.GET("/books", h.ListBooks)
	authed.POST("/books", h.CreateBook)
	authed.GET("/books/:id", h.GetBook)
	authed.PUT("/books/:id", h.UpdateBook)
	authed.DELETE("/books/:id", h.DeleteBook)

	// 卷
	authed.GET("/books/:id/volumes", h.ListVolumes)
	authed.POST("/volumes", h.UpsertVolume)
	authed.PUT("/volumes/:id", h.UpsertVolume)
	authed.DELETE("/volumes/:id", h.DeleteVolume)

	// 章节
	authed.GET("/books/:id/chapters", h.ListChapters)
	authed.GET("/chapters/:id", h.GetChapter)
	authed.POST("/chapters", h.UpsertChapter)
	authed.PUT("/chapters/:id", h.UpsertChapter)
	authed.DELETE("/chapters/:id", h.DeleteChapter)
	authed.GET("/chapters/:id/versions", h.ListChapterVersions)
	authed.POST("/chapters/:id/versions", h.CreateChapterVersion)

	// 大纲
	authed.GET("/books/:id/outlines", h.ListOutlines)
	authed.POST("/outlines", h.UpsertOutline)
	authed.PUT("/outlines/:id", h.UpsertOutline)
	authed.DELETE("/outlines/:id", h.DeleteOutline)

	// 灵感
	authed.GET("/ideas", h.ListIdeas)
	authed.POST("/ideas", h.UpsertIdea)
	authed.PUT("/ideas/:id", h.UpsertIdea)
	authed.DELETE("/ideas/:id", h.DeleteIdea)

	// 设置
	authed.GET("/settings", h.ListSettings)
	authed.PUT("/settings/:key", h.UpsertSetting)

	// 统计 & 同步 & 上传 & 导出
	authed.GET("/stats", h.GetStats)
	authed.POST("/sync", h.Sync)
	authed.POST("/upload", h.Upload)
	authed.GET("/export/book/:id", h.ExportBook)

	// 静态文件（封面、附件）
	r.Static("/files", s.cfg.DataDir)

	return r
}

func (s *Server) Start(addr string) error {
	s.http = &http.Server{Addr: addr, Handler: s.router()}
	return s.http.ListenAndServe()
}

func (s *Server) Stop() error {
	if s.http == nil {
		return nil
	}
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	return s.http.Shutdown(ctx)
}

func (s *Server) handleLogin(c *gin.Context) {
	var body struct {
		Token string `json:"token"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"code": 400, "message": "bad request"})
		return
	}
	if body.Token != s.cfg.AuthToken {
		c.JSON(http.StatusUnauthorized, gin.H{"code": 401, "message": "token 不正确"})
		return
	}
	jwtStr, err := auth.GenerateToken(s.cfg.JWTSecret, "local")
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"code": 500, "message": "生成 token 失败"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"code": 0, "token": jwtStr, "static_token": s.cfg.AuthToken})
}
