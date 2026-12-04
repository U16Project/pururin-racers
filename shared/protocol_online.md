# オンライン対戦の通信の決まり（Godot サーバー）

オンライン対戦のサーバーは、画面なしの Godot で動かす（`client/scenes/online_server.tscn`）。
レースの計算は、ゲーム本体と同じプログラムを使う。
この文書は、ゲームとサーバーのあいだの文の形を決める。プログラム側の正本は
`client/scripts/online/online_protocol.gd`。

- つなぎ方：WebSocket。自分のパソコンでは `ws://127.0.0.1:18766`。
- 入口の番号：環境変数 `PORT` があればそれ、無ければ `18766`。
- 文は JSON。どの文にも、決まりの版 `v`（今は `10`）と、種類 `t` が入る。版が違う文は、`version` で断る。
- 部屋は、同時に6つまで（`client/data/config/online.json` の `max_rooms`）。1部屋に8人まで入れる。レースの出走数は2〜8体で、出る人と、部屋の主がCPUを入れると決めた席の数で決まる。
- 流れ：つなぐ → 名乗る（`hello`）→ 部屋の一覧の所 → 部屋を作る（`create`）か、入る（`join`）→ 待機室（各自が「準備OK」＝`lobby_ready`）→ 主がレース開始（`race_open`。準備OKの人と主がレースに出る人になる。ほかの人は待機室に残る）→ レース設定（主が距離と、人の足りない席にCPUを入れるかを決めて、`pick_open`）→ ぷるりんを選ぶ所（各自が選んで「確定」）→ 主が出走表へ（`entries`）→ 出走表（枠順を確かめて「確定」）→ 主がレースを始める（`start`）→ 結果のあと、全員が待機室へ戻る。

- オンラインフリー対戦の流れ：つなぐ → 名乗る（`hello`）→ フリー対戦の全体のロビーに入る（`free_enter`）→ ルームの画面を開く（`free_view`。くわしい条件・紹介文・エントリーしている人が届く）→ 出るぷるりんを選んで、エントリーする（`free_entry`。エントリー候補の、優先のいちばん後ろに入る）→ 番が来ると、長く待っている人から呼ばれる（`free_offer`）→ 入るか答える（`free_answer`。`free_answer_result` が `accepted=true` なら会場で待つ）→ 呼び始めてから決めた秒数（`online.json` の `free_fill_wait_s`）がたつか、満員になると、入ると答えた人でレースが始まる（`race_start`。足りない枠はCPU、枠順はくじ）→ 結果の画面で、このあとを選ぶ（そのルームのエントリーを、続けて呼ばれる・保留・取り消す。優先をいちばん前にするか。ルームの画面に残るか、ロビーへ戻るか）→ ロビーへ戻る（`free_after`、`free_enter`。エントリーは残り、そのルームの待っている時間は、戻ったときから数え直す）。

## 起動

```bash
tools/godot/Godot_v4.7-stable_linux.x86_64 --headless --path client res://scenes/online_server.tscn
```

## ゲーム → サーバー

| `t` | 中身 | 意味 |
|---|---|---|
| `hello` | `name`（12字まで）、`introduction`（自己紹介。70字まで）、`icon`（`{kind, id, image}`。`kind` は `none`・`avatar`・`file`。`avatar` は `id` に用意された絵のID。`file` は `image` に、128×128のJPEGを文字（base64）にしたもの。6万字まで） | 名乗って、部屋の一覧の所に入る。返事は `lobby`。知らない種類・大きすぎる画像は、画像なしとして扱う |
| `profile` | `peer_id` | 同じ部屋の人の紹介を聞く。返事は `profile_info` |
| `ping` | `client_ts` | つながっているかの確認 |
| `create` | `room_name`（16字まで）、`password`（16字まで。空なら、だれでも入れる）、`description`（部屋の紹介文。70字まで。省いてよい） | 部屋を作って、入る。作った人が、部屋の主。同じ名前の部屋は作れない |
| `peek` | `room_id` | 一覧の部屋の、くわしい紹介を聞く（入る前に、入るか決めるため）。返事は `room_info`。入りはしない。その部屋が無ければ `no_room` |
| `join` | `room_id`、`password` | 部屋に入る。満員の部屋には入れない。レースの最中でも入れる（入った人は、待機室で次を待つ） |
| `leave` | — | 部屋を出て、部屋の一覧の所へ戻る。返事は `lobby` |
| `lobby_ready` | `on`（真偽） | 待機室の「準備OK」を押す・外す |
| `race_open` | — | 待機室から、レースへ進む。部屋の主だけ。準備OKの人と主が、レースに出る人（`racers`）になって、レース設定へ。全員に `notice`（`race_open`）が届く |
| `pick_open` | — | レース設定を終えて、ぷるりんを選ぶ所へ進む。部屋の主だけ。出走が2体に足りなければ `too_few` |
| `pick` | `pururin_id` または `custom`（両方は不可。下記） | 自分のぷるりんを選ぶ。レースに出る人だけ。ほかの人・CPUと同じプルでもよい |
| `settings` | `password`・`description`（部屋の紹介文。70字まで）はいつでも。`distance_m`・`seats`（人の足りない席ごとに、CPUを入れるかの真偽の並び。長さは 8 − レースに出る人数）はレース設定でだけ。変えたいものだけ | 部屋の決めごとを変える。部屋の主だけ。1つでも受け付けられない値があれば、何も変えない |
| `kick` | `peer_id` | 部屋の人を出す。部屋の主だけ |
| `chat` | `text`（60字まで。`chat_max_length`） | 部屋の中で、ひとこと送る。レースの最中も送れる（待機室に残った人どうしで話せる） |
| `cpu_pick` | `index`（何番目のCPUか。0から）、`pururin_id`（空の文字で「おまかせ」） | CPUのプルを決める。部屋の主だけ。プル選択でだけ。ほかと同じプルでもよい。トレーナーは、そのプルのデフォルトで、変えられない（`trainer_id` を送ると `bad_message`） |
| `confirm` | `on`（真偽） | 「確定」を押す・外す。部屋では、ぷるりんを選んでから |
| `entries` | — | 出走表へ進む。部屋の主だけ。全員が選び終わって、確定していて、出走が2体以上あること。CPUの個体と、枠順（くじ）が決まる |
| `gates` | `action`（`shuffle`＝くじを引き直す、`swap`＝`a` と `b` の枠を入れ替える。0から） | 出走表の枠順を変える。部屋の主だけ。変えると、全員の確定が外れる |
| `back` | `to`（省くか、`lobby`） | 待機室へ戻る。レース設定・プル選択からは、そのまま送る。パドックからは `to`＝`lobby` を付ける（付けないと `wrong_phase`。パドックからプル選択へは戻れない）。主なら全員を戻す（レースに出る人・準備OKは解ける）。主でないレースに出る人なら、自分だけ抜けて待機室へ戻る（空いた席は、CPUの席として足す。パドックで抜けたときは、出走表を作り直すため、プル選択へ戻る）。レース中にレースに出る人（主も）が `to`＝`lobby` を送ると、レースに出る人から外れて待機室へ戻る（部屋の主はそのまま）。その人の走者は、その個体のCPUトレーナーが最後まで走る |
| `start` | — | レースを始める。部屋の主だけ。出走表で、全員が確定していること |
| `admin` | `token`、`command`（`list`・`kick`＋`peer_id`・`close`＋`room_id`） | 管理人の命令。合い札（サーバーの環境変数 `PURURIN_ADMIN_TOKEN`）が合うときだけ。合い札が空のサーバーでは、すべて断る |
| `input` | `line`（-1〜1）、`notch`（-1〜1）、`brake`（真偽） | レース中の、今の操作。押しているあいだの値を、変わるたびに送る |
| `action` | `kind`（`dash` か `boost`） | ダッシュ・ブーストを押した |
| `race_done` | — | 結果を見終わって、レースの画面を出た。全員ぶんそろうと、サーバーは、決めた秒数を待たずに、レースを片づける |
| `ready` | — | レースの画面ができた（スタート前の準備＝コースを一度描く・表情の部品を作る、が終わってから送る） |
| `free_enter` | — | オンラインフリー対戦のロビーに入る（ともだち対戦の部屋にいたら、出る）。レースから戻ったときも送る（戻るまで、サーバーは呼ばない）。開始済みのレースをまだ見終わっていなければ、途中退出として走者をCPUに任せる（待機取消と開始が行き違った場合も同じ）。返事は `free_lobby` |
| `free_leave` | — | ロビーから出る。呼ばれていたら取り消し、レース中なら抜ける（その走者は、その個体のCPUトレーナーが最後まで走る）。エントリー候補は、全部消える。返事は `lobby` |
| `free_view` | `room_id`（閉じたら空） | ルームの画面を開いた・閉じた。開いているあいだ、そのルームの `free_room` が届く |
| `free_image_ask` | `room_id` | ルームの画像を聞く。返事は `free_image` |
| `free_entry` | `room_id`、`pururin_id` または `custom`、`uid`（自分のぷるりんのID。16進32字）、`secret`（合言葉。16進64字）、あれば `hold`（真なら、保留のままエントリーする。新しいエントリーのときだけ） | ルームにエントリーする。IDと合言葉は、アプリが自動で作って機械に保存したもの（`client/scripts/config/owned_pururins.gd`）。合言葉は、サーバーにだけ送る。チケットの要るルームは、そのぷるりんがチケットを持っていないと `no_ticket`。エントリー候補の、優先のいちばん後ろに入り、そのときから待ち始める。もうエントリーしていれば、出るぷるりんだけ替える（待っている時間は、そのまま）。呼び出し中・参加確定後・レース中の変更は `pick_locked`。ほかの人と同じプルでもよい |
| `free_cancel` | `room_id` | エントリーを取り消す。呼ばれていた・入ると答えていた（まだ始まっていない）なら、それも取り消す。エントリーしていなければ `no_entry` |
| `free_hold` | `room_id`、`hold`（真偽） | エントリー候補を、一時保留にする・保留を外す。保留のあいだは呼ばれない（呼ばれていたら取り消す）。待っている時間は、保留のあいだも数え続ける |
| `free_order` | `room_ids`（今のエントリー候補の全部を、前ほど優先の順に） | 優先の順番を並べ替える。全部がそろっていないと `bad_message` |
| `free_answer` | `room_id`、`accept`（真偽） | 呼ばれたルームに一度だけ答える。返事は `free_answer_result`。入る：受理されたらそのルームの参加者になる。入らない：そのルームのエントリーを取り消す（ほかのエントリーは、そのまま） |
| `free_chat` | `room_id`（空なら全体のチャット）、`text` | チャットに書く。文字だけ。長さは `online.json` の `chat_max_length` まで（前後の空白は取る。空なら `bad_message`）。全体のチャットはロビーにいる全員へ、ルームのチャットはそのルームの画面を開いている人へ届く（書いた本人にも） |
| `free_results_ask` | `room_id` | そのルームの過去の結果を聞く。返事は `free_results` |
| `free_events_ask` | — | 大会（本戦）の結果を聞く。返事は `free_events` |
| `free_after` | `room_id`、`entry`（`on`＝続けて呼ばれる・`hold`＝保留・`off`＝取り消す）、`top`（真偽。優先をいちばん前にするか） | レースのあとの選択。結果の画面で選び、ロビーに戻るとき `free_enter` の前に送る |

フリー対戦のロビーにいる人のレースの文（`input`・`action`・`ready`・`race_done`）は、そのルームのレースへ届く。レースの途中で `back`（`to`＝`lobby`）を送ると、レースから抜けて、ロビーへ戻る（その走者は、その個体のCPUトレーナーが最後まで走る）。

部屋の主は、その部屋を作った人。主が抜けたら、次に古い人が主になる。誰もいなくなった部屋は、消える。

## サーバー → ゲーム

| `t` | 中身 | 意味 |
|---|---|---|
| `lobby` | `peer_id`、`max_rooms`、`rooms`（部屋の一覧） | 部屋の一覧の所に入れた。部屋を出たとき・出されたときも、これが届く |
| `rooms` | `rooms` | 部屋の一覧が変わった（部屋に入っていない人に配る） |
| `welcome` | `peer_id`、部屋のようす | 部屋に入れた |
| `room` | 部屋のようす | 部屋のようすが変わった（部屋の全員に配る） |
| `room_info` | `room_id`、`name`、`host_name`、`host_icon`（`hello` の `icon` と同じ形）、`count`、`capacity`（入れる人数）、`description`、`locked`、`racing`、`phase` | `peek` の返事。パスワードそのものは入らない |
| `profile_info` | `peer_id`、`name`、`introduction`、`icon` | 同じ部屋の人の紹介 |
| `chat_message` | `peer_id`、`name`、`text` | 部屋の人のひとこと（送った本人にも届く） |
| `kicked` | `by`（`host` か `admin`） | 部屋から出された。このあと `lobby` が届く |
| `admin_result` | `command` と、その結果（`list` は `rooms`＝部屋と中の人・`peers`＝つないでいる数。`kick`・`close` は `done`） | 管理人の命令の返事 |
| `pong` | `client_ts` | `ping` の返事 |
| `error` | `code` | 断った。つながりは切らない |
| `race_start` | `distance_m`、`entries`（フリー対戦では、`free_room_id` も。本戦では `stage`＝`semi`・`final` も） | レースが始まる。`entries` は出走の一覧。レースの文（`race_start`・`race_state`・`race_result`・`race_end`）は、レースに出る人にだけ配る |
| `race_state` | レースの状態 | レース中、1秒に20回配る |
| `notice` | `kind`（`joined`・`left`・`disconnected`・`kicked`・`host`・`race_open`）、`name`、`by`（`kicked` のとき `host` か `admin`） | 部屋のできごと（入った・出た・切れた・退出させられた・主になった）。部屋の全員に配る |
| `race_end` | — | サーバーが、レースを片づけた。部屋は待機室に戻る。まだレースの画面にいる人は、待機室へ戻る |
| `race_result` | `rows` | レースが終わった。`rows` は着順（`id`、`place`、`time`＝秒、`cut_off`＝1着から決めた秒数で打ち切って着順を付けたか） |
| `free_lobby` | `peer_id`、`rooms`、`entries`、`rest_s`（レースのあと、呼ばないで休ませる残りの秒数。設定 `free_rest_after_race_s`）、`now_unix`（サーバーの今の時刻。締め切りまでの時間を、サーバーの時計で数えるため） | フリー対戦のロビーのようす。変わるたびに、ロビーにいる全員に届く。`rooms` の1つぶん：`room_id`、`name`、`distance_m`、`tag`（種類の札）、`tag_color`、`rule`（縛りの文）、`state`（`idle`＝空き、`calling`＝呼んでいる、`racing`＝レース中）、`races`（走っているレースの数）、`max_races`、`waiting`（エントリーしている人数）、`waiting_players`（順番を待っている人数。保留中・呼ばれている人も入る）、`racing_players`（入ると答えた・走っている人数。CPUは数えない）、`kind`（`normal`・`final`＝本戦）、本戦なら `start_unix`・`max_players`・`phase`（`entry`・`calling`・`semis`・`final_calling`・`final`・`done`）・`final_answer_s`、`open_unix`・`close_unix`（受付の開始と終了。世界の基準の秒。いつでも開いていれば0）、`needs_ticket`・`gives_ticket`（チケットのID。無ければ空）、`needs_ticket_name`・`gives_ticket_name`。`entries` は自分のエントリー候補（前ほど優先）。1つぶん：`room_id`、`pururin_id`、`hold`、`place`（待っている列の何番目か。保留中も数える）、`state`（`wait`・`called`＝呼ばれている・`accepted`＝入ると答えて始まるのを待っている・`racing`） |
| `free_room` | `room_id`、`intro`（紹介文）、`capacity`、`races`、`entrants`（エントリーしている人 `{name, pururin_id, hold}` の並び＝待っている列の順） | 開いているルームの、くわしいようす。開いているあいだ、変わるたびに届く |
| `free_chat_message` | `room_id`、`peer_id`、`name`、`text` | チャットの1行 |
| `free_chat_log` | `room_id`、`lines`（`{peer_id, name, text}` の並び。古いものが前） | チャットの、これまで。全体のロビーに入ったとき（全体のチャット）と、ルームの画面を開いたとき（そのルームのチャット）に届く。サーバーは、チャットごとに新しいほうから30行（`FREE_CHAT_HISTORY`）を覚えておく |
| `free_results` | `room_id`、`results`（新しいものが前。1レースぶん：`unix`、`room_id`、`name`、`distance_m`、`stage`、`rows`＝着順の順の `{place, name, pururin, player, time}`。`name` は人の名前、CPUはトレーナーの名前） | そのルームの過去の結果（ルームごとに、新しい `free_result_keep` レース） |
| `free_events` | `events`（開始の時刻が新しいものが前。30まで。1つぶん：`room_id`、`name`、`distance_m`、`start_unix`、`end_unix`、`semis`＝準決勝ごとの `rows`、`final`＝決勝の `rows`） | 大会（本戦）の結果 |
| `free_notice` | `room_id`、`text` | 本戦の知らせ（決勝に進んだ・準決勝で敗退・優勝・決勝の順位）。画面に出すだけ |
| `free_ticket` | `uid`、`ticket_id`、`name`、`expires_unix`（期限。無ければ0）、`room_id` | チケットをもらった（ルームの1位のぷるりん。CPUが1位なら、だれにも渡さない）。アプリは、そのぷるりんに覚えさせる |
| `free_image` | `room_id`、`image`（jpg か png の中身を base64 にした文。無ければ空） | ルームの画像 |
| `free_offer` | `room_id`、`name`、`distance_m`、`pururin_id`、`priority`（何番目の候補か）、`wait_s`（返事を待つ秒数）、`stage`（本戦なら `semi`＝本戦の最初の呼び出し・`final`＝決勝。ふつうは無し） | ルームに呼ばれた。返事は `free_answer` |
| `free_answer_result` | `room_id`、`accepted`（真偽） | 回答結果。`true` は参加確定、`false` は参加できなかったか、入らないと答えた。ゲームは返事を待つ間、再回答・Bを止め、`true` を受けてから会場へ移る。期限切れ・既に終了した呼び出しへの回答にも `false` を返す |
| `free_offer_end` | `room_id`、`reason`（`timeout`＝返事がなかった、`started`＝待たずにレースが始まった） | 呼ばれたのが取り消された。返事がなかった人は、そのルームのエントリーを保留にする（エントリーと順番は残る。本戦も同じで、そのときの組み分けには入らない） |

部屋のようす：`room_id`、`room`（部屋の名前）、`members`（入った順の `{peer_id, name, pururin_id, confirmed, ready, racer, introduction, icon}`。まだ選んでいなければ `pururin_id` は空。`confirmed` は「確定」、`ready` は待機室の「準備OK」を押しているか。`racer` はレースに出る人か。`icon` は `{kind, id}` だけ＝自分で入れた画像は `profile` で聞く）、
`phase`（`lobby`＝待機室、`settings`＝レース設定、`room`＝ぷるりんを選ぶ所、`entries`＝出走表）、`racers`（レースに出る人の番号。レース開始のときの並び。待機室では空）、`seats`（人の足りない席ごとに、CPUを入れるか）、`capacity`（入れる人数）、`cpus`（CPUの数ぶんの `{pururin_id, trainer_id}`。主が決めていない所は、空の文字＝おまかせ）、`entries`（出走表。枠順に並んだ出走の一覧。部屋の場面では空）、
`host`（部屋の主の番号）、`distance_m`、`field_size`（出走数＝出る人＋CPUの席。待機室では入れる人数）、`locked`（パスワードがあるか）、`description`（部屋の紹介文）、`password`（パスワードそのもの。**部屋の主に送る `room` にだけ**入る。ほかの人には配らない）、`racing`（レース中か）。

部屋の一覧（`rooms`）の1部屋ぶん：`room_id`、`name`、`host_name`、`count`（今いる人数）、`capacity`（入れる人数）、`locked`、`racing`、`phase`（今の場面）、`description`（部屋の紹介文。一覧で、カーソルを乗せると出す）。

確定が外れるとき：自分がぷるりんを選び直すと、自分の確定が外れる。主がCPUのぷるりん・トレーナーを決めたとき、出走表へ進んだとき・枠順が変わったときは、全員の確定が外れる。レースに出る人が部屋を抜けると、出走表は取り消して、ぷるりんを選ぶ所へ戻る。主が抜けたとき・出る人がいなくなったときは、待機室へ戻る。レースが終わると、待機室へ戻る（準備OK・選んだぷるりんも消える）。

出走の一覧（`entries`）の1体ぶん：`gate`（枠。0から）、`id`（個体）、`runner_id`（走者の番号。同じプルが何体いても見分けられるよう、1体目はプルの番号、2体目から「番号#2」…。レースの状態・着順の `id` は、これ）、`player`（人が操作するか）、`peer_id`（その人の番号。CPUは0）、
`trainer_id`、`trainer_name`（人は、その人の名前）。人は、レース開始のときの並びで1枠から。そのあとに、CPUを入れると決めた席の数だけ、CPUを足す。主が決めたCPUは、そのまま。「おまかせ」の所には、
選ばれていない個体を、一覧の順に入れる。人がCPU指定の個体を選んでも、そのCPU指定は残す。人とCPUが同じ個体でもよい。CPUの席が無ければ、人だけ。枠順は、出走表へ進むときに、くじで決まる（主が、引き直しと入れ替えをできる）。

レースの状態（`race_state`）：`elapsed`（レースの時計。秒）、`started`（スタートしたか）、`entry_wait`（入場の待ちの残り秒）、
`countdown`（カウントダウンの残り秒）、`hold`（全員の画面ができるのを待っているか）、`over`（終わったか）、`runners`（全員ぶん）。
`runners` の1体ぶん：`id`、`gate`、`progress`（進んだ距離 m）、`offset`（ライン m）、`speed`・`actual_speed`（km/h）、`notch`、
`braking`、`heart`（心拍）、`stamina_ratio`、`air_aero`・`air_draft`（空気抵抗の軽減）、`dash_ratio`・`boost_ratio`（残り時間の割合）、
`boost_uses_left`、`contacts`（接触している数）、`pushing`（押し合い中か）、`finished`、`finish_order`、`finish_time`。
あとから足した項目（古い版のサーバーは送らない。無ければ0・false として扱う）：`air_base`（空力の能力だけで減っている分。空力1を0として数える。操作盤の表示用）、
`air_rear`（後方支援で減っている分。操作盤の表示用）、`push_lost`（押し合いで、接触耐性で負けて押し出されているか）。
`cpu`（人が動かしていないか。はじめからCPUの走者と、人が抜けてCPUが代わりに走っている走者が true。ゲームは、人の走者が true になったら「CPU（代わり）」の札にする）。

エントリー要求への `error` には対象の `room_id` を付ける。ゲームはそのルームの送信待ちだけを解除する。`pick_locked` のときだけ、そのルームを表示中なら選びを元へ戻す。

`error` の `code`：`bad_message`（読めない・名前が空・知らない種類・知らない個体・選べない距離や出走数）、`version`（版が違う）、
`no_name`（名乗る前にはできない）、`rooms_full`（部屋の数が上限）、`room_name_taken`（同じ名前の部屋がある）、`no_room`（その部屋は無い）、
`wrong_password`（パスワードが違う）、`room_full`（満員）、`not_in_room`（部屋に入る前にはできない）、`taken`（その個体は、ほかの人が選んでいる）、
`not_host`（部屋の主でないとできない）、`not_ready`（まだ選んでいない人がいる）、`too_few`（出走が2体に足りない）、`racing`（レース中はできない）、
`in_entries`（出走表を見ているあいだはできない）、`not_in_entries`（出走表でないとできない）、`not_confirmed`（まだ確定していない人がいる）、
`not_racer`（レースに出る人でないとできない）、`wrong_phase`（今の場面ではできない）、`not_admin`（管理人の合い札が違う）、
`pick_locked`（呼び出し中・参加確定後・レース中は、出るぷるりんを替えられない）、`not_in_free`（フリー対戦のロビーに入っていないとできない）、`no_entry`（そのルームにエントリーしていない）、`closed`（そのルームは、今は受付をしていない）、`no_ticket`（そのルームに要るチケットを、そのぷるりんが持っていない。IDと合言葉・能力が、渡したときと合わないときも）。

## オンラインフリー対戦のルーム

- ルームは、サーバーの主が決める（主の人はいない）。中身は `client/data/config/online.json` の `free_rooms`（`id`・`name`・`distance_m`・`tag`・`tag_color`・`rule`・`intro`・`image`・`max_races`）。画像は、`client/data/free_room_images/` に置き（取り込みは「そのまま」＝ `.import` の `importer="keep"`。アプリの書き出しにも、そのままの形で入るので、パソコン版の「このPCをサーバーにする」でも送れる）、サーバーが起動したときに読む。ともだち対戦の部屋の一覧と、部屋の数の上限（`max_rooms`）には入らない。
- チケット：設定の `free_tickets`（`id`・`name`）。ルームの `gives_ticket` は、そのルームで1位になった人のぷるりんに渡すチケット、`needs_ticket` は、出るのに要るチケット。チケットは使ってもなくならない。サーバーは、ぷるりんのID → 合言葉を元に戻せない形にしたもの（sha256）・一覧のぷるりん・渡したときの能力（属性・脚質・配分）・チケットを、ファイル（環境変数 `PURURIN_TICKET_FILE`、無ければ `user://online_tickets.json`）に保存する。チケットを使うときは、IDと合言葉と能力が合うかを確かめる。
- 受付の時刻：ルームに `open_at`・`close_at`（日本の時間 `"2026-10-25 07:00"`）があれば、そのあいだだけエントリーできる（外は `closed`）。受付が終わると、呼んでいたレースは入ると答えた人ですぐ始め、残ったエントリーは取り消す。走っているレースも無くなったら、ロビーの一覧から消える。チケットに `expires_at` があれば、その時刻からは使えない。
- 本戦：ルームに `final`（`start_at`＝開始の時刻、`max_players`＝エントリーの上限、`answer_wait_s`＝呼び出しに答える秒数）があれば本戦。開始の時刻まではエントリーできる（上限を超えると `room_full`。保留は無視）。開始の時刻に参加対象者を決め、共通の締め切りを「呼び始め＋`answer_wait_s`」に固定する（ほかのルームの呼び出しは取り消す）。別レースに参加中・会場待機中・復帰途中の人は呼び出しを保留し、`free_enter` で戻ったら締め切りまでの残り時間で呼ぶ。返事待ちと呼び出し保留がなくなるか、締め切りになるまで組み分けしない。締め切りに間に合わなかった人は欠場。答えなかった人は、そのレースには出ず、エントリーは保留で残る。入らないと答えた人は、エントリーを取り消す。入ると答えた人が8人以下なら、すぐ決勝。多ければ、8人以下ずつ、なるべく同じ人数の準決勝に分ける（くじ）。足りない枠はCPU。準決勝の1位の人（CPUが1位なら、そのレースでいちばん上の順位の人間）が決勝へ進み、ほかは敗退。準決勝が全部終わったら、決勝に進む人を対象に同じ共通締め切りで決勝の呼び出しを始める（未帰還者は保留）。決勝が終わると、本戦は終わり、ロビーの一覧から消える。
- 結果：レースが終わるたびに、着順をルームごとに残す（新しい `free_result_keep` レースまで）。本戦は、準決勝と決勝を大会の結果としてずっと残す。どちらもファイル（環境変数 `PURURIN_RESULT_FILE`、無ければ `user://online_results.json`）に保存する。
- 1つのルームで、いくつものレースを同時に走らせる（`max_races` まで）。人を呼ぶレースは、1つのルームに同時に1つだけ。
- 呼ぶ順：空きのあるルーム（人を呼んでいるレースの残りの席。呼んでいるレースが無く、走っているレースが上限より少なければ、新しいレースの8席）に、呼べる人（ロビーにいて、レースから戻る途中でなく、呼ばれていない・どこにも入っていない人）を、その人の優先の順で、いちばん前の、保留でない、空きのあるルームへ振り分ける。ルームごとに、長く待っている順に、空きの数だけ呼ぶ。
- 待つ秒数：エントリーしたばかりの人は、`free_entry_call_delay_s` のあいだ、そのルームでは呼ばない（ほかのルームを見られるように）。返事を待つのは `free_answer_wait_s`（ただし、レースが始まるまでの残りより長くはしない）。呼び始めてから `free_fill_wait_s` たつか、8人そろったら、入ると答えた人で始める。だれも入らなければ、そのレースは作らなかったことにする。
- レースの走らせ方は、ともだち対戦と同じ（下の「サーバーの中のレース」）。

## サーバーの中のレース

- 部屋ごとに、ゲーム本体と同じレースの場面（`local_race`）を1つ作って走らせる。レースの計算は、オフラインと同じプログラム。
- 人の走者は、手元で操作する走者と同じ計算で走る。違うのは、操作をキーボード・パッドではなく、届いた `input`・`action` から読むことだけ。
- レースを作ったら、まず止めておく。レースに出る人（部屋に残っている人）の全員から `ready` が届いたら、入場の待ち → カウントダウン → スタートへ進む（画面を作るのが遅い端末を、置いていかないため）。画面の側は、スタート前の見せ方（レース場を上から → 返し馬 → 1体ずつ紹介 → ゲートに並ぶ）の「ゲートに並ぶ」のカメラが回り終わってから `ready` を送る（全員そろうと、全員が同時に後ろからの画面へ替わり、入場の待ちの間にスタートのノッチを選べる。オフラインと同じ流れ）。60秒待っても届かない人がいたら、待たずに始める（その人の画面は、見せ方を途中でやめて、レースへ進む）。
- レース中に抜けた人の走者は、その個体のCPUトレーナーに任せる。レースは、残った人のために続く。
- サーバーの端末には、走者ごとの診断の文を流さない。クライアント用の記録は止めるが、サーバー側のオンラインレース記録は作る。出走・操作・位置・状態・結果を記録し、環境変数 `PURURIN_LOG_DIR`（無ければ `user://online_race_logs`）へ保存する。保持日数は `client/data/config/online.json` の `log_keep_days`。
- サーバーには画面が無いので、見た目だけの処理は止める：走者の接触の光・表情・体の動き、体の部品の動き、カメラ、画面の部品（操作盤・仮想パッドなど）、音、ゴールの門の札。走りの計算は、止めない（止めても止めなくても、レースの結果が同じになることを確かめてある）。
- サーバーの計算は、1秒30回まで（`client/data/config/online.json` の `server_max_fps`）。レースが終わったら、着順を1回だけ配る。そのあとも、レースを走らせ続けて、位置を配る（ゴール後に流して走るのを、全員が同じように見られるように）。結果から20秒（`online.json` の `result_linger_s`）たつか、全員から `race_done` が届いたら、`race_end` を配って、レースを片づけ、部屋に戻す。部屋に誰もいなくなったら、レースも部屋も消す。

## ゲーム側のレース

- `race_start` が届いたら、届いた出走と距離で、ふつうのレースの画面を開く。ただし、走りは計算しない。全員が「届いた状態を映すだけの走者」になる。
- 自分の番号（`peer_id`）の走者が、その画面の「自分」（操作盤・カメラ・足元の目印）。
- 状態は1秒に20回しか届かないので、届く間は、届いた速さのぶんだけ先へ進めて、なめらかに追う。
- 操作（`input`）は、変わったときと、0.25秒ごとに送る。ダッシュ・ブーストは、押したときに `action` を送る。音は、効いたことが状態で届いてから鳴らす。
- `race_result` が届いたら、着順の板を出す。「部屋へ戻る」で、つながったまま、待機室へ戻る。
- レース中にメニューを開いても、レースは止まらない（サーバーで進んでいるため）。

## まだ決めていないもの（これから足す）

オンラインのCPUトレーナーは個体の既定担当に固定し、`trainer_id` の指定は受け付けない。選択機能を今後足すかは未決（オフラインでは選べる）。通信が遅い・途切れるときの見え方の調整。途中で切れた人が、同じレースに戻ること。


## 作成したぷるりんと自作部品（v10）

`pick` と `free_entry` は、一覧の `pururin_id` の代わりに次の `custom` を受け付ける。
`free_entry` の `uid`・`secret` は一覧の個体と同じ。合言葉は相手には配らない。

```json
{"display_name":"名前","attribute":"属性ID","running_style":"脚質ID","allocation":{},"trainer_id":"トレーナーID","look":{},"parts":{}}
```

`allocation` は40点、各能力1〜10。名前は `pururin_maker.json.name_max_length` まで。
`look` は作成コーナーの保存の形。体は組み込み `dome`、`body_texture` は null。
すべての `path`、未知の項目、未知の組み込み部品は拒否する。
`params` は空を許可する。空でない場合、サーバーの `pururin_looks.json` の元の10体に実在する
「同じ組み込み部品ID・同じ params 全体」の組み合わせだけを許可する。自作部品の params は空だけ。
見た目・動きの数値範囲は `online_custom_validation.gd` の定数（設定管理に一覧）。

`parts` は、使う `user/…` ID → 部品定義。顔も表情・スロットごとの定義に分ける。
ローカルの `source.path` を外し、`source.hash`（小文字64桁のsha256）、`ext`（png/glb）、`bytes` を入れる。
それ以外は `user_parts.gd` が集める形と同じ。
`body_part` は mesh・top/side/tail・scale・material（body/own）・motions、
`face` は image・eyes/brows/mouth/cheeks/effect・width/height、`decoration` は image・mark。
定義と source・motions の未知の項目は拒否する。使っていない自作部品の定義も拒否する。

出走用IDは `c-` +「キー順と数値表現を正規化した custom と、この接続の peer_id」のsha256。
同じ内容でも所有する接続が違えば別IDとなり、相手の非表示設定と自分の表示を区別できる。
チケットはこのIDを保存せず、`pururin_id: "custom"` の印と uid・能力・合言葉のhashで照合する。
名前・見た目だけの変更では同じチケットを使える。能力が変わる保存では uid・secret を作り直す。
CPU の明示選択とおまかせは、元の一覧の個体のみ。

部屋の `members`、出走表・`race_start.entries`、自分の `free_lobby.entries`、
`free_room.entrants`、`free_offer` には、作成個体ならその `custom` も付ける。
`free_room.entrants` には所有する接続の `peer_id` も付ける。
部品IDは描画時に `<出走ID>/user/…` に付け直し、ローカルの部品一覧に混ぜない。

### 部品の文

- `asset_put`（ゲーム→サーバー）：`hash`, `ext`, `bytes`, `index`, `count`, `data`。
- `asset_ok`（サーバー→ゲーム）：`hash`。全切れ端がそろい、hash・bytes・形式の検査が通った。
- `asset_error`（サーバー→ゲーム）：`hash`, `reason`。
- `asset_get`（ゲーム→サーバー）：`hash`。
- `asset_data`（サーバー→ゲーム）：`asset_put` と同じ項目。

どの文にも `v: 10` と `t` が必要。`index` は0から、`count` は
`ceil(bytes / custom_limits.chunk_bytes)`。最終片以外は chunk_bytes ちょうど、最終片は残りの長さ。
`data` は切り出したバイト列をbase64にした文字列（文字列の途中を切る方式ではない）。順不同で再構成できる。
同じ転送の同じ index の重複、宣言の変更、不正なbase64、hash不一致はその転送を捨てる。
既に完成している同じhash・ext・bytesの再送には、再構成せず `asset_ok` を返せる。

送信者は、すべての部品の `asset_ok` を待ってから `pick` / `free_entry` を送る。
不足した custom は `error.code: "assets_missing"`、定義の不正は `invalid_custom`。
`asset_error.reason` は `chunk_fields`, `asset_declaration`, `chunk_index_count`, `chunk_limit`,
`chunk_data`, `duplicate_or_mismatch`, `transfer_budget`, `transfer_timeout`, `hash_or_bytes`,
`not_found`、または `image_*`・`png_*`・`jpeg_*`・`glb_*`・`extension`（ファイル検査の理由）。
文全体が大きすぎる場合はJSONを読む前に断る（受信は `bad_message`、送信は `message_too_large`）。

上限の正本は `online.json.custom_limits`。サーバーは完成した部品をメモリで持つ。
未使用のアップロードには期限を付け、参照された部品は使うエントリー・部屋・レースがなくなると消す。
途中切断ではその接続の送りかけを消すが、走っているレースが使う完成品は残す。
各サーバーの登録は独立し、片方のレースの終了で他方の登録を消さない。

受信側は hash・bytes・上限・形式を検査し、`user://online_parts_cache/<hash>.<ext>` に保存する。
正常なキャッシュは次回要求しない。未着の部品だけ省き、レースの開始を待たせない。
未着の自作の顔は `pururin_maker.json.base_pururin` の顔を代わりに出す。
届いた時点で、表示中の体とポートレートを更新する。
「相手の自作部品を表示しない」がオンなら、相手の部品は取得・表示せず、自分の部品は表示する。
設定はこの機械に保存する。サーバーは受け取った部品をGLTFDocumentで読み込まない。

部品の送受信処理はレースの操作・状態の後。接続ごとに1コマ1切れ端まで送り、
送信バッファが空でない間は追加しない。部品は同じWebSocketを使うため、既に送信中の切れ端を追い越すことはできない。
レースログには作成個体の名前・能力・部品hashを保存し、部品の中身・path・合言葉は保存しない。
