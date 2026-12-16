"""DustFlip: 분해 불가 장비 목록(DustFlip/Core/NoDisenchant.lua)을 게임 클라이언트 데이터로 만든다.

게임 데이터 표 ItemSparse·Item 의 CSV 가 필요하다. wago.tools 에서 빌드별로 받을 수 있다.
  https://wago.tools/db2/ItemSparse/csv?build=<빌드>
  https://wago.tools/db2/Item/csv?build=<빌드>
포에버(wowf) 표가 기준이다. 포에버 표에 없는 아이템은 클래식(wow_classic_era) 표로 채운다(서버만 아는 아이템이
경매장에 올라와도 사지 않게).

  python tools/make_nodisenchant.py --forever DIR --forever-build 1.60.1.71427 --era DIR --era-build 1.15.9.71313

DIR 에는 ItemSparse.csv 와 Item.csv 가 있어야 한다. --era 는 빼도 된다.
고르는 기준: 무기(2)·방어구(4), 고급(2)·희귀(3)·영웅(4) 등급, ItemSparse.Flags_0 의 '분해 불가' 비트(0x8000).
포에버 패치가 나오면 새 빌드의 CSV 로 다시 만든다. 결과는 CRLF(저장소의 다른 Lua 파일과 같게)로 쓴다.
"""
import argparse
import csv
import os
import sys

NO_DISENCHANT = 0x8000          # ItemSparse.Flags_0: 분해 불가
CLASSES = {2, 4}                # 무기, 방어구
QUALITIES = {2, 3, 4}           # 고급, 희귀, 영웅
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DustFlip", "Core", "NoDisenchant.lua")


def read_table(path, fields):
    """CSV 에서 ID → {필드: 정수} 를 읽는다."""
    rows = {}
    with open(path, encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            rows[int(row["ID"])] = {k: int(row[k]) for k in fields}
    return rows


def load(folder):
    sparse = read_table(os.path.join(folder, "ItemSparse.csv"), ("Flags_0", "OverallQualityID"))
    items = read_table(os.path.join(folder, "Item.csv"), ("ClassID",))
    return sparse, items


def blocked(sparse, class_of, skip=()):
    out = []
    for item_id, s in sparse.items():
        if item_id in skip:
            continue
        if s["OverallQualityID"] not in QUALITIES:
            continue
        if not (s["Flags_0"] & 0xFFFFFFFF) & NO_DISENCHANT:
            continue
        if class_of(item_id) in CLASSES:
            out.append(item_id)
    return sorted(out)


def lua_list(ids, width=104):
    lines, line = [], "   "
    for item_id in ids:
        word = " %d," % item_id
        if len(line) + len(word) > width:
            lines.append(line)
            line = "   "
        line += word
    if line.strip():
        lines.append(line)
    return lines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--forever", required=True)
    ap.add_argument("--forever-build", required=True)
    ap.add_argument("--era")
    ap.add_argument("--era-build")
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()

    f_sparse, f_items = load(a.forever)
    e_sparse, e_items = load(a.era) if a.era else ({}, {})

    def class_of(item_id):
        item = f_items.get(item_id) or e_items.get(item_id)
        return item and item["ClassID"]

    forever = blocked(f_sparse, class_of)
    era = blocked(e_sparse, class_of, skip=f_sparse) if a.era else []

    head = [
        "-- DustFlip: 게임이 분해를 막는 장비(아이템 ID). tools/make_nodisenchant.py 가 만든 파일이라 손으로 고치지 않는다.",
        "-- 게임 클라이언트 데이터(ItemSparse·Item 표, wago.tools CSV)에서 무기·방어구 중 고급·희귀·영웅 등급이고",
        "-- '분해 불가' 플래그(Flags_0 0x8000)가 있는 아이템을 골랐다.",
        "--   포에버 %s: %d개" % (a.forever_build, len(forever)),
    ]
    if a.era:
        head.append("--   클래식 %s: 포에버 표에 없는 아이템 %d개" % (a.era_build, len(era)))
    head += [
        "-- 목록에 없는데 게임이 거부한 아이템은 분해를 시도할 때 배워서 ns.db.learnedNoDE 에 넣는다(Disenchant/DEQueue.lua).",
        "-- 포에버 패치 뒤에는 새 빌드의 CSV 로 다시 만든다(도구 맨 위의 설명).",
        "local _, ns = ...",
        "ns = ns or {}",
        "",
        "local blocked = {}",
        "local function add(ids)",
        "    for i = 1, #ids do blocked[ids[i]] = true end",
        "end",
        "",
        "-- 포에버 표",
        "add({",
    ]
    body = head + lua_list(forever) + ["})"]
    if era:
        body += ["", "-- 클래식 표에만 있는 아이템", "add({"] + lua_list(era) + ["})"]
    body += [
        "",
        "--- 게임이 이 아이템의 분해를 막는가(위 목록, 또는 거부당해 배운 것).",
        "function ns.NoDisenchant(itemID)",
        "    if itemID == nil then return false end",
        "    if blocked[itemID] then return true end",
        "    local learned = ns.db and ns.db.learnedNoDE",
        "    return type(learned) == \"table\" and learned[itemID] == true",
        "end",
    ]
    with open(a.out, "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(body) + "\n")
    print("forever %d, era-only %d -> %s" % (len(forever), len(era), os.path.normpath(a.out)), file=sys.stderr)


if __name__ == "__main__":
    main()
