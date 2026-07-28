# 多阶段构建，最终镜像约 20MB
FROM golang:1.22-alpine AS builder
WORKDIR /src
COPY go.mod go.sum* ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /out/bailing ./cmd/server

FROM alpine:3.20
RUN apk add --no-cache ca-certificates tzdata
WORKDIR /app
COPY --from=builder /out/bailing .
COPY config.yaml.example ./config.yaml
EXPOSE 8080
VOLUME ["/app/data"]
ENTRYPOINT ["/app/bailing", "-c", "/app/config.yaml"]
