#!/usr/bin/env bash
# 세렌디라이프 → GitHub Pages 배포 (tm5493-gif/serendi-life)
# 저장소가 이미 만들어져 있어야 합니다. 저장소 생성은 GitHub App 권한(Administration: write)이
# 없어 자동화할 수 없으므로, 사용자가 github.com/new 에서 공개 저장소를 만든 뒤 이 스크립트를 실행합니다.
set -euo pipefail
OWNER=tm5493-gif
REPO=serendi-life
BRANCH=main
URL="https://${OWNER}.github.io/${REPO}/"
cd "$(dirname "$0")"

echo "== 1. 저장소 확인 =="
if ! gh api "repos/${OWNER}/${REPO}" >/dev/null 2>&1; then
  echo "저장소 ${OWNER}/${REPO} 를 볼 수 없습니다. https://github.com/new 에서 공개 저장소 '${REPO}' 를 만들어 주세요." >&2
  exit 2
fi
echo "OK: ${OWNER}/${REPO}"

echo "== 2. 커밋 =="
if [ ! -d .git ]; then
  git init -b "$BRANCH" >/dev/null
fi
git config user.name  >/dev/null || git config user.name  "tm5493-gif"
git config user.email >/dev/null || git config user.email "tm5493-gif@users.noreply.github.com"
git add -A
if git diff --cached --quiet; then
  echo "변경 없음"
else
  git commit -m "세렌디라이프 (SERENDI LIFE) 오행 진단 웹앱 배포" >/dev/null
  echo "커밋 완료"
fi

echo "== 3. 푸시 =="
git remote remove origin >/dev/null 2>&1 || true
git remote add origin "https://github.com/${OWNER}/${REPO}.git"
# 저장소를 만들 때 README/LICENSE 를 함께 만든 경우에도 덮어쓰지 않고 합칩니다.
if git fetch origin "$BRANCH" >/dev/null 2>&1; then
  echo "원격에 기존 커밋이 있어 병합합니다"
  git merge --allow-unrelated-histories --no-edit -X ours "origin/${BRANCH}" >/dev/null 2>&1 || true
fi
git push -u origin "$BRANCH"

echo "== 4. GitHub Pages 활성화 =="
if gh api "repos/${OWNER}/${REPO}/pages" >/dev/null 2>&1; then
  echo "이미 활성화됨"
elif gh api "repos/${OWNER}/${REPO}/pages" -X POST \
    -f "source[branch]=${BRANCH}" -f "source[path]=/" >/dev/null 2>&1; then
  echo "활성화 요청 완료"
else
  echo "자동 활성화 실패(App 권한). 저장소 Settings → Pages → Source 'Deploy from a branch' → ${BRANCH} / / (root) → Save 가 필요합니다." >&2
  echo "푸시는 끝났으므로 설정만 하면 ${URL} 로 열립니다." >&2
  exit 4
fi
gh api "repos/${OWNER}/${REPO}/pages" --jq '{status,url:.html_url,source}' || true

echo "== 5. 배포 확인 (최대 5분) =="
for i in $(seq 1 30); do
  code=$(curl -s -o /dev/null -w '%{http_code}' "$URL" || true)
  echo "  [$i] $URL -> $code"
  if [ "$code" = "200" ]; then echo "배포 완료: $URL"; exit 0; fi
  sleep 10
done
echo "아직 200이 아닙니다. Pages 빌드가 진행 중일 수 있으니 잠시 뒤 다시 확인하세요." >&2
exit 3
