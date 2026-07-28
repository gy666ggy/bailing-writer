package api

import (
	"net/http"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/gin-gonic/gin"
)

// CountWords 统计字数：中文字符按 1 个字计，英文按单词计，数字按单词计
// 适用于小说写作的字数统计习惯
func CountWords(s string) int64 {
	if s == "" {
		return 0
	}
	var count int64
	var inWord bool
	for _, r := range s {
		if unicode.Is(unicode.Han, r) {
			count++
			inWord = false
			continue
		}
		if unicode.IsLetter(r) || unicode.IsDigit(r) {
			if !inWord {
				count++
				inWord = true
			}
		} else {
			inWord = false
		}
	}
	return count
}

// CountChars 字符数（用于显示）
func CountChars(s string) int64 {
	return int64(utf8.RuneCountInString(s))
}

func respondOK(c *gin.Context, data interface{}) {
	c.JSON(http.StatusOK, gin.H{"code": 0, "message": "ok", "data": data})
}

func respondErr(c *gin.Context, code int, msg string) {
	c.JSON(http.StatusOK, gin.H{"code": code, "message": msg})
}

// sanitizeFileName 简单清理文件名
func sanitizeFileName(name string) string {
	r := strings.NewReplacer("..", "", "/", "", "\\", "", ":", "", "*", "", "?", "", "\"", "", "<", "", ">", "", "|", "")
	return r.Replace(name)
}
