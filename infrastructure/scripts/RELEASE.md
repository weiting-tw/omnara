# Release Process

## Quick Release Guide

### 1. 准备发布

确保所有更改已提交并推送到 main 分支：

```bash
git status
git add .
git commit -m "Release v1.0.0"
git push origin main
```

### 2. 构建并推送 Docker 镜像

#### 方式一：使用脚本（推荐）

```bash
# 发布到 Docker Hub (使用你的用户名)
IMAGE_PREFIX=a26007565 TAG=v1.0.0 ./infrastructure/scripts/build_and_push.sh

# 或者只更新 latest 标签
IMAGE_PREFIX=a26007565 ./infrastructure/scripts/build_and_push.sh
```

#### 方式二：手动构建单个镜像

```bash
# 构建并推送 backend
docker buildx build --platform linux/amd64,linux/arm64 \
  -t a26007565/omnara-backend:v1.0.0 \
  -t a26007565/omnara-backend:latest \
  -f infrastructure/docker/backend.Dockerfile \
  --push .

# 构建并推送 frontend
docker buildx build --platform linux/amd64,linux/arm64 \
  -t a26007565/omnara-frontend:v1.0.0 \
  -t a26007565/omnara-frontend:latest \
  -f infrastructure/docker/frontend.Dockerfile \
  --push .

# 构建并推送 mcp-server
docker buildx build --platform linux/amd64,linux/arm64 \
  -t a26007565/omnara-mcp-server:v1.0.0 \
  -t a26007565/omnara-mcp-server:latest \
  -f infrastructure/docker/servers.Dockerfile \
  --push .

# 构建并推送 db-init
docker buildx build --platform linux/amd64,linux/arm64 \
  -t a26007565/omnara-db-init:v1.0.0 \
  -t a26007565/omnara-db-init:latest \
  -f infrastructure/docker/db-init.Dockerfile \
  --push .
```

### 3. 创建 Git 标签

```bash
# 创建标签
git tag -a v1.0.0 -m "Release version 1.0.0"

# 推送标签到远程
git push origin v1.0.0
```

### 4. 在 GitHub 创建 Release

1. 访问 https://github.com/omnara-ai/omnara/releases/new
2. 选择刚创建的标签 `v1.0.0`
3. 填写 Release 标题和说明
4. 添加 Docker 镜像链接：
   - `a26007565/omnara-backend:v1.0.0`
   - `a26007565/omnara-frontend:v1.0.0`
   - `a26007565/omnara-mcp-server:v1.0.0`
   - `a26007565/omnara-db-init:v1.0.0`
5. 点击 "Publish release"

### 5. 验证发布

```bash
# 验证镜像已推送
docker pull a26007565/omnara-backend:v1.0.0
docker pull a26007565/omnara-frontend:v1.0.0
docker pull a26007565/omnara-mcp-server:v1.0.0
docker pull a26007565/omnara-db-init:v1.0.0

# 验证多平台支持
docker buildx imagetools inspect a26007565/omnara-backend:v1.0.0
```

## 发布检查清单

- [ ] 所有测试通过 (`make test`)
- [ ] 代码已格式化 (`make format`)
- [ ] Linting 通过 (`make lint`)
- [ ] 数据库迁移已更新（如有需要）
- [ ] CHANGELOG.md 已更新
- [ ] 版本号已更新（package.json, pyproject.toml 等）
- [ ] 文档已更新
- [ ] Docker 镜像已构建并推送
- [ ] Git 标签已创建并推送
- [ ] GitHub Release 已发布

## 发布类型

### Major Release (1.0.0 -> 2.0.0)
- 破坏性更改
- 重大功能添加
- 架构改变

```bash
IMAGE_PREFIX=a26007565 TAG=v2.0.0 ./infrastructure/scripts/build_and_push.sh
git tag -a v2.0.0 -m "Major release v2.0.0"
git push origin v2.0.0
```

### Minor Release (1.0.0 -> 1.1.0)
- 新功能
- 向后兼容的更改

```bash
IMAGE_PREFIX=a26007565 TAG=v1.1.0 ./infrastructure/scripts/build_and_push.sh
git tag -a v1.1.0 -m "Minor release v1.1.0"
git push origin v1.1.0
```

### Patch Release (1.0.0 -> 1.0.1)
- Bug 修复
- 小改进

```bash
IMAGE_PREFIX=a26007565 TAG=v1.0.1 ./infrastructure/scripts/build_and_push.sh
git tag -a v1.0.1 -m "Patch release v1.0.1"
git push origin v1.0.1
```

## 热修复流程

对于需要紧急修复的问题：

```bash
# 1. 从 main 创建热修复分支
git checkout main
git pull
git checkout -b hotfix/v1.0.1

# 2. 进行修复并提交
git add .
git commit -m "Fix critical bug"

# 3. 推送并创建 PR
git push origin hotfix/v1.0.1

# 4. 合并后立即发布
git checkout main
git pull
IMAGE_PREFIX=a26007565 TAG=v1.0.1 ./infrastructure/scripts/build_and_push.sh
git tag -a v1.0.1 -m "Hotfix v1.0.1"
git push origin v1.0.1
```

## 回滚

如果发布有问题需要回滚：

```bash
# 1. 回滚到前一个标签
git checkout v1.0.0

# 2. 重新构建并推送为 latest
IMAGE_PREFIX=a26007565 TAG=latest ./infrastructure/scripts/build_and_push.sh

# 3. 或使用已有的旧版本镜像
docker pull a26007565/omnara-backend:v1.0.0
docker tag a26007565/omnara-backend:v1.0.0 a26007565/omnara-backend:latest
docker push a26007565/omnara-backend:latest
```

## 环境变量配置

### 生产环境发布

```bash
IMAGE_PREFIX=a26007565 \
TAG=v1.0.0 \
VITE_API_URL=https://api.omnara.ai \
VITE_SUPABASE_URL=https://your-project.supabase.co \
VITE_SUPABASE_ANON_KEY=your_production_key \
./infrastructure/scripts/build_and_push.sh
```

### 测试环境发布

```bash
IMAGE_PREFIX=a26007565 \
TAG=staging \
VITE_API_URL=https://staging-api.omnara.ai \
VITE_SUPABASE_URL=https://your-staging-project.supabase.co \
VITE_SUPABASE_ANON_KEY=your_staging_key \
./infrastructure/scripts/build_and_push.sh
```

## 常见问题

### 构建时间过长
- 使用 GitHub Actions 或其他 CI/CD 进行构建
- 在 x86_64 机器上构建（ARM 上构建 x86 镜像会慢很多）

### 认证失败
```bash
# 重新登录 Docker Hub
docker login
```

### 磁盘空间不足
```bash
# 清理旧的构建缓存
docker buildx prune -af

# 清理未使用的镜像
docker image prune -af
```

### 平台不支持
```bash
# 只构建当前平台
PLATFORMS=linux/amd64 IMAGE_PREFIX=a26007565 ./infrastructure/scripts/build_and_push.sh
```
