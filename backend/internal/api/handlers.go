package api

import (
	"database/sql"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"time"

	"github.com/bailingwriter/backend/internal/config"
	"github.com/bailingwriter/backend/internal/models"
	"github.com/bailingwriter/backend/internal/store"
	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
)

type Handlers struct {
	db  *sql.DB
	cfg *config.Config
}

// ===== Books =====

func (h *Handlers) ListBooks(c *gin.Context) {
	books, err := store.ListBooks(h.db)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	// 过滤已删除（列表不返回软删除）
	out := make([]models.Book, 0, len(books))
	for _, b := range books {
		if b.DeletedAt == nil {
			out = append(out, b)
		}
	}
	respondOK(c, out)
}

func (h *Handlers) GetBook(c *gin.Context) {
	b, err := store.GetBook(h.db, c.Param("id"))
	if err != nil {
		respondErr(c, 404, "not found")
		return
	}
	respondOK(c, b)
}

func (h *Handlers) CreateBook(c *gin.Context) {
	var b models.Book
	if err := c.ShouldBindJSON(&b); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	if b.ID == "" {
		b.ID = uuid.NewString()
	}
	b.UpdatedAt = time.Now()
	if err := store.UpsertBook(h.db, b); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, b)
}

func (h *Handlers) UpdateBook(c *gin.Context) {
	var b models.Book
	if err := c.ShouldBindJSON(&b); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	b.ID = c.Param("id")
	b.UpdatedAt = time.Now()
	if err := store.UpsertBook(h.db, b); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, b)
}

func (h *Handlers) DeleteBook(c *gin.Context) {
	id := c.Param("id")
	now := time.Now()
	_, err := h.db.Exec(`UPDATE books SET deleted_at=?, updated_at=? WHERE id=?`, now, now, id)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, gin.H{"id": id})
}

// ===== Volumes =====

func (h *Handlers) ListVolumes(c *gin.Context) {
	vols, err := store.ListVolumesByBook(h.db, c.Param("id"))
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	out := make([]models.Volume, 0, len(vols))
	for _, v := range vols {
		if v.DeletedAt == nil {
			out = append(out, v)
		}
	}
	respondOK(c, out)
}

func (h *Handlers) UpsertVolume(c *gin.Context) {
	var v models.Volume
	if err := c.ShouldBindJSON(&v); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	if c.Param("id") != "" {
		v.ID = c.Param("id")
	} else if v.ID == "" {
		v.ID = uuid.NewString()
	}
	v.UpdatedAt = time.Now()
	if err := store.UpsertVolume(h.db, v); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, v)
}

func (h *Handlers) DeleteVolume(c *gin.Context) {
	id := c.Param("id")
	now := time.Now()
	_, err := h.db.Exec(`UPDATE volumes SET deleted_at=?, updated_at=? WHERE id=?`, now, now, id)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, gin.H{"id": id})
}

// ===== Chapters =====

func (h *Handlers) ListChapters(c *gin.Context) {
	chs, err := store.ListChaptersByBook(h.db, c.Param("id"))
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	out := make([]models.Chapter, 0, len(chs))
	for _, ch := range chs {
		if ch.DeletedAt == nil {
			out = append(out, ch)
		}
	}
	respondOK(c, out)
}

func (h *Handlers) GetChapter(c *gin.Context) {
	ch, err := store.GetChapter(h.db, c.Param("id"))
	if err != nil {
		respondErr(c, 404, "not found")
		return
	}
	respondOK(c, ch)
}

func (h *Handlers) UpsertChapter(c *gin.Context) {
	var ch models.Chapter
	if err := c.ShouldBindJSON(&ch); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	if c.Param("id") != "" {
		ch.ID = c.Param("id")
	} else if ch.ID == "" {
		ch.ID = uuid.NewString()
	}
	// 自动统计字数
	if ch.WordCount == 0 && ch.Content != "" {
		ch.WordCount = CountWords(ch.Content)
	}
	ch.UpdatedAt = time.Now()
	// 查询是否已存在，决定 createdAt 是否保留
	if existing, err := store.GetChapter(h.db, ch.ID); err == nil {
		ch.CreatedAt = existing.CreatedAt
	}
	if err := store.UpsertChapter(h.db, ch); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	// 重算书籍字数
	if ch.BookID != "" {
		_ = store.RecalcBookWordCount(h.db, ch.BookID)
	}
	respondOK(c, ch)
}

func (h *Handlers) DeleteChapter(c *gin.Context) {
	id := c.Param("id")
	ch, err := store.GetChapter(h.db, id)
	if err != nil {
		respondErr(c, 404, "not found")
		return
	}
	now := time.Now()
	_, err = h.db.Exec(`UPDATE chapters SET deleted_at=?, updated_at=? WHERE id=?`, now, now, id)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	if ch.BookID != "" {
		_ = store.RecalcBookWordCount(h.db, ch.BookID)
	}
	respondOK(c, gin.H{"id": id})
}

func (h *Handlers) ListChapterVersions(c *gin.Context) {
	vs, err := store.ListChapterVersions(h.db, c.Param("id"))
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, vs)
}

func (h *Handlers) CreateChapterVersion(c *gin.Context) {
	var v models.ChapterVersion
	if err := c.ShouldBindJSON(&v); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	v.ChapterID = c.Param("id")
	if v.WordCount == 0 {
		v.WordCount = CountWords(v.Content)
	}
	if err := store.SaveChapterVersion(h.db, v); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, v)
}

// ===== Outlines =====

func (h *Handlers) ListOutlines(c *gin.Context) {
	os, err := store.ListOutlinesByBook(h.db, c.Param("id"))
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	out := make([]models.Outline, 0, len(os))
	for _, o := range os {
		if o.DeletedAt == nil {
			out = append(out, o)
		}
	}
	respondOK(c, out)
}

func (h *Handlers) UpsertOutline(c *gin.Context) {
	var o models.Outline
	if err := c.ShouldBindJSON(&o); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	if c.Param("id") != "" {
		o.ID = c.Param("id")
	} else if o.ID == "" {
		o.ID = uuid.NewString()
	}
	o.UpdatedAt = time.Now()
	if err := store.UpsertOutline(h.db, o); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, o)
}

func (h *Handlers) DeleteOutline(c *gin.Context) {
	id := c.Param("id")
	now := time.Now()
	_, err := h.db.Exec(`UPDATE outlines SET deleted_at=?, updated_at=? WHERE id=?`, now, now, id)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, gin.H{"id": id})
}

// ===== Ideas =====

func (h *Handlers) ListIdeas(c *gin.Context) {
	ideas, err := store.ListIdeas(h.db)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	out := make([]models.Idea, 0, len(ideas))
	for _, i := range ideas {
		if i.DeletedAt == nil {
			out = append(out, i)
		}
	}
	respondOK(c, out)
}

func (h *Handlers) UpsertIdea(c *gin.Context) {
	var i models.Idea
	if err := c.ShouldBindJSON(&i); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	if c.Param("id") != "" {
		i.ID = c.Param("id")
	} else if i.ID == "" {
		i.ID = uuid.NewString()
	}
	i.UpdatedAt = time.Now()
	if err := store.UpsertIdea(h.db, i); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, i)
}

func (h *Handlers) DeleteIdea(c *gin.Context) {
	id := c.Param("id")
	now := time.Now()
	_, err := h.db.Exec(`UPDATE ideas SET deleted_at=?, updated_at=? WHERE id=?`, now, now, id)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, gin.H{"id": id})
}

// ===== Settings =====

func (h *Handlers) ListSettings(c *gin.Context) {
	ss, err := store.ListSettings(h.db)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, ss)
}

func (h *Handlers) UpsertSetting(c *gin.Context) {
	var s models.Setting
	if err := c.ShouldBindJSON(&s); err != nil {
		respondErr(c, 400, err.Error())
		return
	}
	s.Key = c.Param("key")
	s.UpdatedAt = time.Now()
	if err := store.UpsertSetting(h.db, s); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, s)
}

// ===== Stats =====

func (h *Handlers) GetStats(c *gin.Context) {
	st, err := store.GetStats(h.db)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	respondOK(c, st)
}

// ===== Upload =====

func (h *Handlers) Upload(c *gin.Context) {
	file, header, err := c.Request.FormFile("file")
	if err != nil {
		respondErr(c, 400, "no file")
		return
	}
	defer file.Close()
	if header.Size > h.cfg.MaxUploadMB*1024*1024 {
		respondErr(c, 413, "file too large")
		return
	}
	// 按 日期/uuid 存放
	dateDir := time.Now().Format("2006/01")
	dir := filepath.Join(h.cfg.DataDir, "uploads", dateDir)
	if err := os.MkdirAll(dir, 0755); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	ext := filepath.Ext(header.Filename)
	name := sanitizeFileName(filepath.Base(header.Filename))
	// 加时间戳避免覆盖
	finalName := name
	if name == "" || name == ext {
		finalName = time.Now().Format("20060102_150405") + ext
	} else {
		finalName = time.Now().Format("20060102_150405_") + name
	}
	dst := filepath.Join(dir, finalName)
	out, err := os.Create(dst)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	defer out.Close()
	if _, err := io.Copy(out, file); err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	rel, _ := filepath.Rel(h.cfg.DataDir, dst)
	respondOK(c, gin.H{
		"path":     "/" + filepath.ToSlash(rel),
		"url":      "/files/" + filepath.ToSlash(rel),
		"filename": header.Filename,
		"size":     header.Size,
	})
}

// ===== Export =====

func (h *Handlers) ExportBook(c *gin.Context) {
	id := c.Param("id")
	b, err := store.GetBook(h.db, id)
	if err != nil {
		respondErr(c, 404, "not found")
		return
	}
	format := c.DefaultQuery("format", "txt")
	chs, err := store.ListChaptersByBook(h.db, id)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	vols, err := store.ListVolumesByBook(h.db, id)
	if err != nil {
		respondErr(c, 500, err.Error())
		return
	}
	volMap := map[string]models.Volume{}
	for _, v := range vols {
		if v.DeletedAt == nil {
			volMap[v.ID] = v
		}
	}

	c.Header("Content-Disposition", "attachment; filename=\""+sanitizeFileName(b.Title)+"."+format+"\"")
	switch format {
	case "json":
		c.JSON(http.StatusOK, gin.H{"book": b, "chapters": chs, "volumes": vols})
		return
	default: // txt
		c.Header("Content-Type", "text/plain; charset=utf-8")
		var sb []byte
		sb = append(sb, []byte(b.Title+"\n\n")...)
		// 按卷组织
		for _, v := range vols {
			if v.DeletedAt != nil {
				continue
			}
			sb = append(sb, []byte("\n\n【"+v.Title+"】\n\n")...)
			for _, ch := range chs {
				if ch.DeletedAt != nil || ch.VolumeID != v.ID {
					continue
				}
				sb = append(sb, []byte("\n"+ch.Title+"\n\n"+ch.Content+"\n")...)
			}
		}
		// 未分卷
		sb = append(sb, []byte("\n\n【未分卷】\n\n")...)
		for _, ch := range chs {
			if ch.DeletedAt != nil || ch.VolumeID != "" {
				continue
			}
			sb = append(sb, []byte("\n"+ch.Title+"\n\n"+ch.Content+"\n")...)
		}
		_, _ = c.Writer.Write(sb)
	}
}
