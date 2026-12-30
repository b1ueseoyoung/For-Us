#!/bin/sh
# 결과(기록, 화면)를 refs/ci/<이름> 에 올린다. 브랜치가 아니라서 목록에 보이지 않고, 늘 마지막 것 하나만 남는다.
# 받기: git fetch origin refs/ci/screens-1 && git archive FETCH_HEAD | tar -x -C 폴더
set -eu
cd "$2"
git init -q . && git add -A
git -c user.name=ci -c user.email=ci@users.noreply.github.com commit -q --allow-empty -m "$GITHUB_SHA"
git -c http.extraheader="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 | tr -d '\n')" push -qf "https://github.com/$GITHUB_REPOSITORY.git" "HEAD:refs/ci/$1" 2>push.txt ||
  { echo "::error::$(tail -c 900 push.txt | tr '\n' ' ')"; exit 1; }
