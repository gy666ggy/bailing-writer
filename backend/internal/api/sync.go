package api

import (
	"net/http"
	"time"

	"github.com/bailingwriter/backend/internal/models"
	"github.com/bailingwriter/backend/internal/store"
	"github.com/gin-gonic/gin"
)

// Sync 增量同步
//   - 客户端上传 last_sync_at 和本地变更（changes）
//   - 服务端用 LWW（Last-Write-Wins）策略合并：客户端 updated_at >= 服务端 updated_at 才覆盖
//   - 返回服务端自 last_sync_at 以来的变更 + LWW 失败的冲突数据 + 新的 server_last_sync
func (h *Handlers) Sync(c *gin.Context) {
	var req models.SyncRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	if req.LastSyncAt.IsZero() {
		// 首次同步，拉取全部
		req.LastSyncAt = time.Unix(0, 0)
	}

	var conflicts models.ClientChanges

	// 应用客户端变更（LWW）
	for _, b := range req.Changes.Books {
		applied, _ := h.applyBook(b)
		if !applied {
			conflicts.Books = append(conflicts.Books, b)
		}
	}
	for _, v := range req.Changes.Volumes {
		applied, _ := h.applyVolume(v)
		if !applied {
			conflicts.Volumes = append(conflicts.Volumes, v)
		}
	}
	for _, ch := range req.Changes.Chapters {
		applied, _ := h.applyChapter(ch)
		if !applied {
			conflicts.Chapters = append(conflicts.Chapters, ch)
		}
	}
	for _, o := range req.Changes.Outlines {
		applied, _ := h.applyOutline(o)
		if !applied {
			conflicts.Outlines = append(conflicts.Outlines, o)
		}
	}
	for _, i := range req.Changes.Ideas {
		applied, _ := h.applyIdea(i)
		if !applied {
			conflicts.Ideas = append(conflicts.Ideas, i)
		}
	}
	for _, s := range req.Changes.Settings {
		_ = h.applySetting(s) // 设置总是覆盖
	}

	// 查询服务端自 last_sync_at 以来的变更
	var resp models.SyncResponse
	books, _ := store.ListBooksUpdatedSince(h.db, req.LastSyncAt)
	volumes, _ := store.ListVolumesUpdatedSince(h.db, req.LastSyncAt)
	chapters, _ := store.ListChaptersUpdatedSince(h.db, req.LastSyncAt)
	outlines, _ := store.ListOutlinesUpdatedSince(h.db, req.LastSyncAt)
	ideas, _ := store.ListIdeasUpdatedSince(h.db, req.LastSyncAt)
	settings, _ := store.ListSettingsUpdatedSince(h.db, req.LastSyncAt)

	resp.Changes = models.ClientChanges{
		Books:    books,
		Volumes:  volumes,
		Chapters: chapters,
		Outlines: outlines,
		Ideas:    ideas,
		Settings: settings,
	}
	resp.Conflicts = conflicts
	resp.ServerLastSync = time.Now()

	c.JSON(http.StatusOK, gin.H{"code": 0, "data": resp})
}

// applyBook LWW 合并书籍。返回 (是否应用, 服务端当前版本)
func (h *Handlers) applyBook(b models.Book) (bool, *models.Book) {
	if existing, err := store.GetBook(h.db, b.ID); err == nil && existing.UpdatedAt.After(b.UpdatedAt) {
		return false, existing
	}
	if err := store.UpsertBook(h.db, b); err != nil {
		return false, nil
	}
	return true, nil
}

func (h *Handlers) applyVolume(v models.Volume) (bool, *models.Volume) {
	var existingUpdatedAt time.Time
	row := h.db.QueryRow(`SELECT updated_at FROM volumes WHERE id=?`, v.ID)
	_ = row.Scan(&existingUpdatedAt)
	if !existingUpdatedAt.IsZero() && existingUpdatedAt.After(v.UpdatedAt) {
		return false, nil
	}
	if err := store.UpsertVolume(h.db, v); err != nil {
		return false, nil
	}
	return true, nil
}

func (h *Handlers) applyChapter(ch models.Chapter) (bool, *models.Chapter) {
	if existing, err := store.GetChapter(h.db, ch.ID); err == nil && existing.UpdatedAt.After(ch.UpdatedAt) {
		return false, existing
	}
	if ch.WordCount == 0 && ch.Content != "" {
		ch.WordCount = CountWords(ch.Content)
	}
	if err := store.UpsertChapter(h.db, ch); err != nil {
		return false, nil
	}
	if ch.BookID != "" {
		_ = store.RecalcBookWordCount(h.db, ch.BookID)
	}
	return true, nil
}

func (h *Handlers) applyOutline(o models.Outline) (bool, *models.Outline) {
	var existingUpdatedAt time.Time
	row := h.db.QueryRow(`SELECT updated_at FROM outlines WHERE id=?`, o.ID)
	_ = row.Scan(&existingUpdatedAt)
	if !existingUpdatedAt.IsZero() && existingUpdatedAt.After(o.UpdatedAt) {
		return false, nil
	}
	if err := store.UpsertOutline(h.db, o); err != nil {
		return false, nil
	}
	return true, nil
}

func (h *Handlers) applyIdea(i models.Idea) (bool, *models.Idea) {
	var existingUpdatedAt time.Time
	row := h.db.QueryRow(`SELECT updated_at FROM ideas WHERE id=?`, i.ID)
	_ = row.Scan(&existingUpdatedAt)
	if !existingUpdatedAt.IsZero() && existingUpdatedAt.After(i.UpdatedAt) {
		return false, nil
	}
	if err := store.UpsertIdea(h.db, i); err != nil {
		return false, nil
	}
	return true, nil
}

func (h *Handlers) applySetting(s models.Setting) bool {
	if err := store.UpsertSetting(h.db, s); err != nil {
		return false
	}
	return true
}
