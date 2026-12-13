"""从评审工作簿提取一次性搜点白名单。使用 openpyxl，概率转为万分数。"""
import json
from pathlib import Path
from openpyxl import load_workbook

root = Path(__file__).resolve().parents[1]
book = load_workbook(root / "docs/物资与搜点概率表.xlsx", read_only=True)
groups = {}
items = {}
rooms = {}

def rows(sheet):
    return book[sheet].iter_rows(min_row=4, values_only=True)

def odds(value):
    if not 0 <= value <= 1 or abs(value * 10000 - round(value * 10000)) > 1e-6:
        raise ValueError(f"概率需要精确到万分之一 {value}")
    return round(value * 10000)

for code, category, furniture, rarity, title, chance, count, portions, *_ in rows("物资明细"):
    group = groups.setdefault(code, {"category": category, "title": furniture, "tier": rarity, "pool": {}})
    assert group["category"] == category and group["title"] == furniture and group["tier"] == rarity
    assert title not in items and count == 1 and 0 <= portions <= 3
    group["pool"][title] = odds(chance)
    assert sum(group["pool"].values()) <= 10000
    items[title] = {"group": code, "food": portions}

for uid, site, room, wipe, places, *_ in rows("房间状态"):
    rooms[uid] = {"site": site, "name": room, "empty": odds(wipe), "points": []}

for uid, site, room, rid, code, prop, tier, chance, *_ in rows("点位配置"):
    target = rooms[rid]
    assert site == target["site"] and room == target["name"]
    assert prop == groups[code]["title"] and tier == groups[code]["tier"]
    assert uid == f"{rid}-{len(target['points']) + 1}"
    target["points"].append({"id": uid, "group": code, "chance": odds(chance)})

assert items["步枪"]["group"] == "G3"
assert len(items) == 63 and len(groups) == 36 and sum(len(r["points"]) for r in rooms.values()) == 75
dest = root / "mobile/game/supply_table.gd"
with dest.open("w", encoding="utf8", newline="\n") as output:
    print("extends RefCounted\n\n# 由 art/import_supplies.py 从工作簿生成，概率单位为万分之一。", file=output)
    for name, data in [("GROUPS", groups), ("ITEMS", items), ("ROOMS", rooms)]:
        print(f"const {name} := " + "{", file=output)
        for k, row in data.items():
            print(f'\t"{k}": {json.dumps(row, ensure_ascii=False)},', file=output)
        print("}" if name=="ROOMS" else "}\n", file=output)
print("SUPPLY_TABLE", len(items), len(groups), len(rooms))
