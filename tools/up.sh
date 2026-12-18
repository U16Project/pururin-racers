#!/usr/bin/env bash
# 「アップ」の手順を、決まった順番で必ず全部実行する。途中で失敗したら、そこで止めて、どこで止まったかを出す。
#   1. GitHub に上げる（変更をコミットして push）
#   2. Web 版を書き出す（tools/export-pururin-web.sh）
#   3. オンライン用サーバーへ送る（画像・音の取り込み → tools/deploy-online-server.sh）
# 使い方:
#   bash tools/up.sh "コミットの説明文"     # 実行
#   bash tools/up.sh --dry-run "説明文"     # 何をするかを表示するだけ（何も変えない）
# 送り先のサーバーは、環境変数 PURURIN_SERVER で変えられる。
set -Eeuo pipefail  # -E: 関数の中で失敗しても、止まった場所を表示する

SERVER="${PURURIN_SERVER:-ubuntu@133.167.117.244}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="$ROOT/tools/godot/Godot_v4.7-stable_linux.x86_64"
TOTAL=3

dry=0
if [[ "${1:-}" == "--dry-run" ]]; then dry=1; shift; fi
message="${1:-}"
cd "$ROOT"

step_now=""
on_error() { echo "【アップ失敗】${step_now} で止まりました。ここより後の手順は実行していません。" >&2; }
trap on_error ERR

run() {  # 実行する（--dry-run の時は表示だけ）
  echo "  \$ $*"
  if [[ $dry -eq 0 ]]; then "$@"; fi
}

step() { step_now="手順 $1/$TOTAL（$2）"; echo; echo "== $step_now =="; }

# ---- 1. GitHub ----
step 1 "GitHub に上げる"
branch="$(git rev-parse --abbrev-ref HEAD)"
if [[ -n "$(git status --porcelain)" ]]; then
  if [[ -z "$message" ]]; then
    echo "コミットの説明文がありません。使い方: bash tools/up.sh \"説明文\"" >&2
    false
  fi
  git status --short
  run git add -A
  run git commit -q -m "$message"
else
  echo "  コミットする変更はありません。push だけします。"
fi
run git push origin "$branch"

# ---- 2. Web 版 ----
step 2 "Web 版を書き出す"
run bash tools/export-pururin-web.sh

# ---- 3. サーバー ----
step 3 "オンライン用サーバーへ送る"
# サーバーへ送る前に、このパソコンで画像・音の取り込みを済ませておく必要がある（送る道具の説明より）
run "$GODOT" --headless --path client --import
run bash tools/deploy-online-server.sh "$SERVER"

trap - ERR
echo
if [[ $dry -eq 1 ]]; then
  echo "【確認だけ】上の手順を実行します（--dry-run なので何も変えていません）"
else
  echo "【アップ完了】GitHub・Web 版・サーバーの 3 つとも終わりました"
fi
