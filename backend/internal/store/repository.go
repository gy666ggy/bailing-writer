package store

import (
	"database/sql"
	"time"

	"github.com/bailingwriter/backend/internal/models"
	"github.com/google/uuid"
)

// ===== Books =====

func ListBooks(db *sql.DB) ([]models.Book, error) {
	rows, err := db.Query(`SELECT id,title,summary,cover,status,genre,tags,target_words,sort_order,word_count,created_at,updated_at,deleted_at FROM books ORDER BY sort_order, created_at`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Book
	for rows.Next() {
		var b models.Book
		if err := rows.Scan(&b.ID, &b.Title, &b.Summary, &b.Cover, &b.Status, &b.Genre, &b.Tags, &b.TargetWords, &b.SortOrder, &b.WordCount, &b.CreatedAt, &b.UpdatedAt, &b.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, b)
	}
	return res, nil
}

func ListBooksUpdatedSince(db *sql.DB, since time.Time) ([]models.Book, error) {
	rows, err := db.Query(`SELECT id,title,summary,cover,status,genre,tags,target_words,sort_order,word_count,created_at,updated_at,deleted_at FROM books WHERE updated_at > ? ORDER BY updated_at`, since)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Book
	for rows.Next() {
		var b models.Book
		if err := rows.Scan(&b.ID, &b.Title, &b.Summary, &b.Cover, &b.Status, &b.Genre, &b.Tags, &b.TargetWords, &b.SortOrder, &b.WordCount, &b.CreatedAt, &b.UpdatedAt, &b.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, b)
	}
	return res, nil
}

func UpsertBook(db *sql.DB, b models.Book) error {
	if b.ID == "" {
		b.ID = uuid.NewString()
	}
	now := time.Now()
	if b.CreatedAt.IsZero() {
		b.CreatedAt = now
	}
	if b.UpdatedAt.IsZero() {
		b.UpdatedAt = now
	}
	_, err := db.Exec(`INSERT INTO books(id,title,summary,cover,status,genre,tags,target_words,sort_order,word_count,created_at,updated_at,deleted_at)
VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)
ON CONFLICT(id) DO UPDATE SET title=excluded.title,summary=excluded.summary,cover=excluded.cover,status=excluded.status,genre=excluded.genre,tags=excluded.tags,target_words=excluded.target_words,sort_order=excluded.sort_order,word_count=excluded.word_count,updated_at=excluded.updated_at,deleted_at=excluded.deleted_at`,
		b.ID, b.Title, b.Summary, b.Cover, b.Status, b.Genre, b.Tags, b.TargetWords, b.SortOrder, b.WordCount, b.CreatedAt, b.UpdatedAt, b.DeletedAt)
	return err
}

func GetBook(db *sql.DB, id string) (*models.Book, error) {
	var b models.Book
	err := db.QueryRow(`SELECT id,title,summary,cover,status,genre,tags,target_words,sort_order,word_count,created_at,updated_at,deleted_at FROM books WHERE id=?`, id).
		Scan(&b.ID, &b.Title, &b.Summary, &b.Cover, &b.Status, &b.Genre, &b.Tags, &b.TargetWords, &b.SortOrder, &b.WordCount, &b.CreatedAt, &b.UpdatedAt, &b.DeletedAt)
	if err != nil {
		return nil, err
	}
	return &b, nil
}

// ===== Volumes =====

func ListVolumesByBook(db *sql.DB, bookID string) ([]models.Volume, error) {
	rows, err := db.Query(`SELECT id,book_id,title,summary,sort_order,created_at,updated_at,deleted_at FROM volumes WHERE book_id=? ORDER BY sort_order, created_at`, bookID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Volume
	for rows.Next() {
		var v models.Volume
		if err := rows.Scan(&v.ID, &v.BookID, &v.Title, &v.Summary, &v.SortOrder, &v.CreatedAt, &v.UpdatedAt, &v.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, v)
	}
	return res, nil
}

func ListVolumesUpdatedSince(db *sql.DB, since time.Time) ([]models.Volume, error) {
	rows, err := db.Query(`SELECT id,book_id,title,summary,sort_order,created_at,updated_at,deleted_at FROM volumes WHERE updated_at > ? ORDER BY updated_at`, since)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Volume
	for rows.Next() {
		var v models.Volume
		if err := rows.Scan(&v.ID, &v.BookID, &v.Title, &v.Summary, &v.SortOrder, &v.CreatedAt, &v.UpdatedAt, &v.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, v)
	}
	return res, nil
}

func UpsertVolume(db *sql.DB, v models.Volume) error {
	if v.ID == "" {
		v.ID = uuid.NewString()
	}
	now := time.Now()
	if v.CreatedAt.IsZero() {
		v.CreatedAt = now
	}
	if v.UpdatedAt.IsZero() {
		v.UpdatedAt = now
	}
	_, err := db.Exec(`INSERT INTO volumes(id,book_id,title,summary,sort_order,created_at,updated_at,deleted_at)
VALUES(?,?,?,?,?,?,?,?)
ON CONFLICT(id) DO UPDATE SET book_id=excluded.book_id,title=excluded.title,summary=excluded.summary,sort_order=excluded.sort_order,updated_at=excluded.updated_at,deleted_at=excluded.deleted_at`,
		v.ID, v.BookID, v.Title, v.Summary, v.SortOrder, v.CreatedAt, v.UpdatedAt, v.DeletedAt)
	return err
}

// ===== Chapters =====

func ListChaptersByBook(db *sql.DB, bookID string) ([]models.Chapter, error) {
	rows, err := db.Query(`SELECT id,book_id,volume_id,title,content,notes,word_count,status,sort_order,created_at,updated_at,deleted_at FROM chapters WHERE book_id=? ORDER BY sort_order, created_at`, bookID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Chapter
	for rows.Next() {
		var c models.Chapter
		if err := rows.Scan(&c.ID, &c.BookID, &c.VolumeID, &c.Title, &c.Content, &c.Notes, &c.WordCount, &c.Status, &c.SortOrder, &c.CreatedAt, &c.UpdatedAt, &c.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, c)
	}
	return res, nil
}

func ListChaptersUpdatedSince(db *sql.DB, since time.Time) ([]models.Chapter, error) {
	rows, err := db.Query(`SELECT id,book_id,volume_id,title,content,notes,word_count,status,sort_order,created_at,updated_at,deleted_at FROM chapters WHERE updated_at > ? ORDER BY updated_at`, since)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Chapter
	for rows.Next() {
		var c models.Chapter
		if err := rows.Scan(&c.ID, &c.BookID, &c.VolumeID, &c.Title, &c.Content, &c.Notes, &c.WordCount, &c.Status, &c.SortOrder, &c.CreatedAt, &c.UpdatedAt, &c.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, c)
	}
	return res, nil
}

func UpsertChapter(db *sql.DB, c models.Chapter) error {
	if c.ID == "" {
		c.ID = uuid.NewString()
	}
	now := time.Now()
	if c.CreatedAt.IsZero() {
		c.CreatedAt = now
	}
	if c.UpdatedAt.IsZero() {
		c.UpdatedAt = now
	}
	_, err := db.Exec(`INSERT INTO chapters(id,book_id,volume_id,title,content,notes,word_count,status,sort_order,created_at,updated_at,deleted_at)
VALUES(?,?,?,?,?,?,?,?,?,?,?,?)
ON CONFLICT(id) DO UPDATE SET book_id=excluded.book_id,volume_id=excluded.volume_id,title=excluded.title,content=excluded.content,notes=excluded.notes,word_count=excluded.word_count,status=excluded.status,sort_order=excluded.sort_order,updated_at=excluded.updated_at,deleted_at=excluded.deleted_at`,
		c.ID, c.BookID, c.VolumeID, c.Title, c.Content, c.Notes, c.WordCount, c.Status, c.SortOrder, c.CreatedAt, c.UpdatedAt, c.DeletedAt)
	return err
}

func GetChapter(db *sql.DB, id string) (*models.Chapter, error) {
	var c models.Chapter
	err := db.QueryRow(`SELECT id,book_id,volume_id,title,content,notes,word_count,status,sort_order,created_at,updated_at,deleted_at FROM chapters WHERE id=?`, id).
		Scan(&c.ID, &c.BookID, &c.VolumeID, &c.Title, &c.Content, &c.Notes, &c.WordCount, &c.Status, &c.SortOrder, &c.CreatedAt, &c.UpdatedAt, &c.DeletedAt)
	if err != nil {
		return nil, err
	}
	return &c, nil
}

// SaveChapterVersion 保存章节历史版本
func SaveChapterVersion(db *sql.DB, v models.ChapterVersion) error {
	if v.ID == "" {
		v.ID = uuid.NewString()
	}
	if v.CreatedAt.IsZero() {
		v.CreatedAt = time.Now()
	}
	_, err := db.Exec(`INSERT INTO chapter_versions(id,chapter_id,content,word_count,note,created_at) VALUES(?,?,?,?,?,?)`,
		v.ID, v.ChapterID, v.Content, v.WordCount, v.Note, v.CreatedAt)
	return err
}

func ListChapterVersions(db *sql.DB, chapterID string) ([]models.ChapterVersion, error) {
	rows, err := db.Query(`SELECT id,chapter_id,content,word_count,note,created_at FROM chapter_versions WHERE chapter_id=? ORDER BY created_at DESC LIMIT 100`, chapterID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.ChapterVersion
	for rows.Next() {
		var v models.ChapterVersion
		if err := rows.Scan(&v.ID, &v.ChapterID, &v.Content, &v.WordCount, &v.Note, &v.CreatedAt); err != nil {
			return nil, err
		}
		res = append(res, v)
	}
	return res, nil
}

// ===== Outlines =====

func ListOutlinesByBook(db *sql.DB, bookID string) ([]models.Outline, error) {
	rows, err := db.Query(`SELECT id,book_id,parent_id,title,content,sort_order,created_at,updated_at,deleted_at FROM outlines WHERE book_id=? ORDER BY sort_order, created_at`, bookID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Outline
	for rows.Next() {
		var o models.Outline
		if err := rows.Scan(&o.ID, &o.BookID, &o.ParentID, &o.Title, &o.Content, &o.SortOrder, &o.CreatedAt, &o.UpdatedAt, &o.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, o)
	}
	return res, nil
}

func ListOutlinesUpdatedSince(db *sql.DB, since time.Time) ([]models.Outline, error) {
	rows, err := db.Query(`SELECT id,book_id,parent_id,title,content,sort_order,created_at,updated_at,deleted_at FROM outlines WHERE updated_at > ? ORDER BY updated_at`, since)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Outline
	for rows.Next() {
		var o models.Outline
		if err := rows.Scan(&o.ID, &o.BookID, &o.ParentID, &o.Title, &o.Content, &o.SortOrder, &o.CreatedAt, &o.UpdatedAt, &o.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, o)
	}
	return res, nil
}

func UpsertOutline(db *sql.DB, o models.Outline) error {
	if o.ID == "" {
		o.ID = uuid.NewString()
	}
	now := time.Now()
	if o.CreatedAt.IsZero() {
		o.CreatedAt = now
	}
	if o.UpdatedAt.IsZero() {
		o.UpdatedAt = now
	}
	_, err := db.Exec(`INSERT INTO outlines(id,book_id,parent_id,title,content,sort_order,created_at,updated_at,deleted_at)
VALUES(?,?,?,?,?,?,?,?,?)
ON CONFLICT(id) DO UPDATE SET book_id=excluded.book_id,parent_id=excluded.parent_id,title=excluded.title,content=excluded.content,sort_order=excluded.sort_order,updated_at=excluded.updated_at,deleted_at=excluded.deleted_at`,
		o.ID, o.BookID, o.ParentID, o.Title, o.Content, o.SortOrder, o.CreatedAt, o.UpdatedAt, o.DeletedAt)
	return err
}

// ===== Ideas =====

func ListIdeas(db *sql.DB) ([]models.Idea, error) {
	rows, err := db.Query(`SELECT id,book_id,title,content,color,tags,created_at,updated_at,deleted_at FROM ideas ORDER BY updated_at DESC`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Idea
	for rows.Next() {
		var i models.Idea
		if err := rows.Scan(&i.ID, &i.BookID, &i.Title, &i.Content, &i.Color, &i.Tags, &i.CreatedAt, &i.UpdatedAt, &i.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, i)
	}
	return res, nil
}

func ListIdeasUpdatedSince(db *sql.DB, since time.Time) ([]models.Idea, error) {
	rows, err := db.Query(`SELECT id,book_id,title,content,color,tags,created_at,updated_at,deleted_at FROM ideas WHERE updated_at > ? ORDER BY updated_at`, since)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Idea
	for rows.Next() {
		var i models.Idea
		if err := rows.Scan(&i.ID, &i.BookID, &i.Title, &i.Content, &i.Color, &i.Tags, &i.CreatedAt, &i.UpdatedAt, &i.DeletedAt); err != nil {
			return nil, err
		}
		res = append(res, i)
	}
	return res, nil
}

func UpsertIdea(db *sql.DB, i models.Idea) error {
	if i.ID == "" {
		i.ID = uuid.NewString()
	}
	now := time.Now()
	if i.CreatedAt.IsZero() {
		i.CreatedAt = now
	}
	if i.UpdatedAt.IsZero() {
		i.UpdatedAt = now
	}
	_, err := db.Exec(`INSERT INTO ideas(id,book_id,title,content,color,tags,created_at,updated_at,deleted_at)
VALUES(?,?,?,?,?,?,?,?,?)
ON CONFLICT(id) DO UPDATE SET book_id=excluded.book_id,title=excluded.title,content=excluded.content,color=excluded.color,tags=excluded.tags,updated_at=excluded.updated_at,deleted_at=excluded.deleted_at`,
		i.ID, i.BookID, i.Title, i.Content, i.Color, i.Tags, i.CreatedAt, i.UpdatedAt, i.DeletedAt)
	return err
}

// ===== Settings =====

func ListSettings(db *sql.DB) ([]models.Setting, error) {
	rows, err := db.Query(`SELECT key,value,updated_at FROM settings`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Setting
	for rows.Next() {
		var s models.Setting
		if err := rows.Scan(&s.Key, &s.Value, &s.UpdatedAt); err != nil {
			return nil, err
		}
		res = append(res, s)
	}
	return res, nil
}

func ListSettingsUpdatedSince(db *sql.DB, since time.Time) ([]models.Setting, error) {
	rows, err := db.Query(`SELECT key,value,updated_at FROM settings WHERE updated_at > ?`, since)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var res []models.Setting
	for rows.Next() {
		var s models.Setting
		if err := rows.Scan(&s.Key, &s.Value, &s.UpdatedAt); err != nil {
			return nil, err
		}
		res = append(res, s)
	}
	return res, nil
}

func UpsertSetting(db *sql.DB, s models.Setting) error {
	if s.UpdatedAt.IsZero() {
		s.UpdatedAt = time.Now()
	}
	_, err := db.Exec(`INSERT INTO settings(key,value,updated_at) VALUES(?,?,?)
ON CONFLICT(key) DO UPDATE SET value=excluded.value,updated_at=excluded.updated_at`,
		s.Key, s.Value, s.UpdatedAt)
	return err
}

// ===== Stats =====

type BookStats struct {
	TotalBooks    int   `json:"total_books"`
	TotalChapters int   `json:"total_chapters"`
	TotalWords    int64 `json:"total_words"`
}

func GetStats(db *sql.DB) (*BookStats, error) {
	var s BookStats
	err := db.QueryRow(`SELECT COUNT(*) FROM books WHERE deleted_at IS NULL`).Scan(&s.TotalBooks)
	if err != nil {
		return nil, err
	}
	err = db.QueryRow(`SELECT COUNT(*) FROM chapters WHERE deleted_at IS NULL`).Scan(&s.TotalChapters)
	if err != nil {
		return nil, err
	}
	err = db.QueryRow(`SELECT COALESCE(SUM(word_count),0) FROM chapters WHERE deleted_at IS NULL`).Scan(&s.TotalWords)
	if err != nil {
		return nil, err
	}
	return &s, nil
}

// RecalcBookWordCount 重算某本书总字数
func RecalcBookWordCount(db *sql.DB, bookID string) error {
	var total int64
	err := db.QueryRow(`SELECT COALESCE(SUM(word_count),0) FROM chapters WHERE book_id=? AND deleted_at IS NULL`, bookID).Scan(&total)
	if err != nil {
		return err
	}
	_, err = db.Exec(`UPDATE books SET word_count=?, updated_at=? WHERE id=?`, total, time.Now(), bookID)
	return err
}
