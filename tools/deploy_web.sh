#!/bin/zsh
# 웹 버전을 GitHub Pages(gh-pages 가지)에 올린다 (사용자 요청 2026-12-07, 테스트용 무료 배포)
# 주소: https://guscjf806.github.io/fitness-app/
# 실행: zsh tools/deploy_web.sh   (fitness-app 폴더에서)
set -e
export PATH=/Library/Developer/CommandLineTools/usr/bin:$HOME/flutter/bin:$PATH
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$ROOT/app/build/pages
SITE=$ROOT/app/build/pages-site

# 로컬 미리보기(build/web)를 건드리지 않게 다른 폴더에 만든다. 옛 화면이 남지 않게 오프라인 저장(서비스 워커)은 끈다
(cd "$ROOT/app" && flutter build web --release --base-href /fitness-app/ --pwa-strategy=none -o "$OUT")
touch "$OUT/.nojekyll"

# gh-pages 가지를 따로 꺼내서 빌드 결과만 넣는다
rm -rf "$SITE"
git -C "$ROOT" fetch -q origin gh-pages 2>/dev/null || true
if git -C "$ROOT" show-ref -q --verify refs/remotes/origin/gh-pages; then
  git -C "$ROOT" worktree add -q -B gh-pages "$SITE" origin/gh-pages
else
  git -C "$ROOT" worktree add -q --detach "$SITE"
  git -C "$SITE" checkout -q --orphan gh-pages
fi
git -C "$SITE" rm -rqf . 2>/dev/null || true
cp -R "$OUT"/. "$SITE"/
git -C "$SITE" add -A
git -C "$SITE" commit -qm "웹 배포 $(date '+%Y-%m-%d %H:%M') ($(git -C "$ROOT" rev-parse --short HEAD))" || echo "바뀐 것 없음"
git -C "$SITE" push -q origin gh-pages
git -C "$ROOT" worktree remove --force "$SITE"
echo "올림: https://guscjf806.github.io/fitness-app/"
