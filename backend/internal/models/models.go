package models

import "time"

// Book 书籍
type Book struct {
	ID          string    `json:"id"`
	Title       string    `json:"title"`
	Summary     string    `json:"summary"`
	Cover       string    `json:"cover"`        // 封面图相对路径
	Status      string    `json:"status"`       // drafting/ongoing/completed/archived
	Genre       string    `json:"genre"`        // 体裁
	Tags        string    `json:"tags"`         // 逗号分隔标签
	TargetWords int64     `json:"target_words"` // 目标字数
	SortOrder   int       `json:"sort_order"`
	WordCount   int64     `json:"word_count"`   // 冗余字段：全书总字数
	CreatedAt   time.Time `json:"created_at"`
	UpdatedAt   time.Time `json:"updated_at"`
	DeletedAt   *time.Time `json:"deleted_at,omitempty"` // 软删除
}

// Volume 卷
type Volume struct {
	ID        string    `json:"id"`
	BookID    string    `json:"book_id"`
	Title     string    `json:"title"`
	Summary   string    `json:"summary"`
	SortOrder int       `json:"sort_order"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
	DeletedAt *time.Time `json:"deleted_at,omitempty"`
}

// Chapter 章节
type Chapter struct {
	ID          string    `json:"id"`
	BookID      string    `json:"book_id"`
	VolumeID    string    `json:"volume_id"` // 可空，表示未分卷
	Title       string    `json:"title"`
	Content     string    `json:"content"`     // 正文
	Notes       string    `json:"notes"`       // 章节备注
	WordCount   int64     `json:"word_count"`
	Status      string    `json:"status"` // draft/finalized
	SortOrder   int       `json:"sort_order"`
	CreatedAt   time.Time `json:"created_at"`
	UpdatedAt   time.Time `json:"updated_at"`
	DeletedAt   *time.Time `json:"deleted_at,omitempty"`
}

// Outline 大纲节点（树形）
type Outline struct {
	ID        string    `json:"id"`
	BookID    string    `json:"book_id"`
	ParentID  string    `json:"parent_id"` // 顶级为空
	Title     string    `json:"title"`
	Content   string    `json:"content"`
	SortOrder int       `json:"sort_order"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
	DeletedAt *time.Time `json:"deleted_at,omitempty"`
}

// Idea 灵感/便签
type Idea struct {
	ID        string    `json:"id"`
	BookID    string    `json:"book_id"` // 可空
	Title     string    `json:"title"`
	Content   string    `json:"content"`
	Color     string    `json:"color"`
	Tags      string    `json:"tags"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
	DeletedAt *time.Time `json:"deleted_at,omitempty"`
}

// ChapterVersion 章节历史版本
type ChapterVersion struct {
	ID         string    `json:"id"`
	ChapterID  string    `json:"chapter_id"`
	Content    string    `json:"content"`
	WordCount  int64     `json:"word_count"`
	Note       string    `json:"note"` // 自动/手动 保存说明
	CreatedAt  time.Time `json:"created_at"`
}

// Setting 用户设置（KV 表）
type Setting struct {
	Key       string    `json:"key"`
	Value     string    `json:"value"`
	UpdatedAt time.Time `json:"updated_at"`
}

// SyncRequest 增量同步请求
type SyncRequest struct {
	LastSyncAt time.Time        `json:"last_sync_at"` // 客户端上次同步时间
	Changes    ClientChanges   `json:"changes"`      // 客户端本地的变更
}

// ClientChanges 客户端上传的变更
type ClientChanges struct {
	Books    []Book    `json:"books"`
	Volumes  []Volume  `json:"volumes"`
	Chapters []Chapter `json:"chapters"`
	Outlines []Outline `json:"outlines"`
	Ideas    []Idea    `json:"ideas"`
	Settings []Setting `json:"settings"`
}

// SyncResponse 增量同步响应
type SyncResponse struct {
	ServerLastSync time.Time      `json:"server_last_sync"`
	Changes        ClientChanges `json:"changes"` // 服务端自上次同步后的变更
	Conflicts      ClientChanges `json:"conflicts"` // 冲突数据（客户端版本与服务端不同）
}

// APIResponse 统一响应
type APIResponse struct {
	Code    int         `json:"code"`
	Message string      `json:"message"`
	Data    interface{} `json:"data,omitempty"`
}

func OK(data interface{}) APIResponse {
	return APIResponse{Code: 0, Message: "ok", Data: data}
}

func Err(code int, msg string) APIResponse {
	return APIResponse{Code: code, Message: msg}
}
