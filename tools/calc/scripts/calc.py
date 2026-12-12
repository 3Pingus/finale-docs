"""범용 스키마로 옮긴 카드 JSON만 보고 월 예상 혜택을 계산하는 참고용 계산기.

목적은 '스키마 하나로 9개 카드를 같은 코드로 계산할 수 있는가'를 확인하는 것이다.
정밀한 추천 엔진이 아니라 가정을 단순하게 둔 검증용이다.
- 프로필은 소비 라인 목록: 업종·가맹점·월 금액·월 건수·채널·시간대·주말 여부
- 건당 금액 = 월 금액 / 건수, 건마다 다른 날에 결제한다고 가정
- 주유 리터 환산은 1L = 1,700원 가정
"""
import itertools, json, glob, sys, os
_BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
_PF = next((f for f in (os.path.join(_BASE, "reward_programs.json"), os.path.join(_BASE, "out", "reward_programs.json")) if os.path.exists(f)), "")
PROGRAMS = {p["program"]: p for p in json.load(open(_PF))} if os.path.exists(_PF) else {}

FUEL_PRICE = 1700


def tier_of(card, spend):
    for t in card["tiers"]:
        if spend >= t["min"] and (t["max"] is None or spend < t["max"]):
            return t["id"]
    return None


def window_ok(win, band):
    if not win:
        return True
    s, e = win["start"], win["end"]
    if band == "any":
        return False  # 시간대를 모르면 시간 조건 혜택은 계산에서 뺀다
    day = s < e and s < "16:00"          # 07~15 같은 낮 구간
    night = not day
    return (band == "day" and day) or (band == "night" and night)


def target_match(t, line):
    if t["category"] in ("ALL", "ALL_DOMESTIC"):
        return not (t["category"] == "ALL_DOMESTIC" and line["category"] == "OVERSEAS")
    if t["category"] != line["category"]:
        return False
    if t["merchants"] and line.get("merchant"):
        m = line["merchant"]
        if not any(m in x or x.split("(")[0] in m for x in t["merchants"]):
            # '업종' 단위 목록(예: '커피전문점 업종')은 업종 전체로 본다
            if not any("업종" in x for x in t["merchants"]):
                return False
    chs = t["channel"] if isinstance(t["channel"], list) else [t["channel"]]
    def ch_ok(ch):
        if ch == "ANY":
            return True
        if ch == "AUTOPAY":
            return bool(line.get("autopay"))
        if ch == "OFFLINE":
            return line.get("channel") != "online"
        if ch in ("ONLINE", "ONLINE_OFFICIAL", "APP_OFFICIAL", "APP_IN_APP_PAY"):
            return line.get("channel") != "offline"
        return True
    if not any(ch_ok(ch) for ch in chs):
        return False
    # (v0.2) 제외 채널: 줄에 같은 표시가 있으면 뺀다 (예: in_app_store)
    if set(t.get("channel_exclude", [])) & set(line.get("channel_tags", [])):
        return False
    return True


def benefit_applies(card, b, line, tier, choices, profile):
    if b.get("option_choices") and not (set(b["option_choices"]) & choices):
        return False
    if b.get("required_tiers") is not None and tier not in b["required_tiers"]:
        return False
    if b.get("requires_overseas_card") and not profile.get("overseas_card", True):
        return False
    if line["category"] in card.get("global_benefit_exclusions", []):
        return False
    if b["calc"]["method"] == "FIXED_PER_PERIOD":
        return False
    # (12/12, 설계 13장 27번) NOT_CALCULABLE(한도 근거가 없는 혜택 포함)은 금액에 넣지 않는다
    if b["evaluability"] == "NOT_CALCULABLE":
        return False
    c = b.get("conditions", {})
    if not window_ok(c.get("time_window"), line.get("time", "any")):
        return False
    if c.get("days_of_week") and not line.get("weekend"):
        return False
    # (v0.2) 결제수단: 줄의 pay가 include에 있어야 하고 exclude에 없어야 한다
    pm = c.get("payment_methods")
    if pm:
        pay = line.get("pay")
        simple = pay not in (None, "CARD")
        inc = pm.get("include") or []
        if inc and not (pay in inc or ("ANY_SIMPLE_PAY" in inc and simple)):
            return False
        if pay in (pm.get("exclude") or []):
            return False
    if c.get("billing_type") and "AUTOPAY_BILL" in c["billing_type"] and not line.get("autopay"):
        return False
    if c.get("user_action") and not profile.get("opt_in_actions"):
        if b["evaluability"] == "USER_ACTION":
            return False
    return any(target_match(t, line) for t in b["targets"])


def tx_benefit(b, amt):
    c, p = b["calc"], b.get("per_tx", {})
    cond = b.get("conditions", {})
    if cond.get("min_tx_amount") and amt < cond["min_tx_amount"]:
        return 0.0
    elig = min(amt, p["max_eligible_amount"]) if p.get("max_eligible_amount") else amt
    m = c["method"]
    if m == "PERCENT":
        v = elig * c["rate"]
        if c.get("rounding") == "ROUND_HALF_UP_PER_TX":
            v = int(v + 0.5)
    elif m == "FIXED_PER_TX":
        v = c["amount"]
    elif m == "PER_UNIT_AMOUNT":
        v = int(elig / c["per_amount"] + 0.5) * c["amount"]
    elif m == "RATE_BY_TX_AMOUNT":  # (v0.2) 건당 금액 구간별 비율
        band = next(b for b in c["bands"] if amt >= b["min"] and (b["max"] is None or amt < b["max"]))
        v = elig * band["rate"]
    elif m == "PER_LITER":
        v = elig / FUEL_PRICE * c["amount"]
    else:
        v = 0.0
    if p.get("max_benefit"):
        v = min(v, p["max_benefit"])
    return v


def count_cap(b, n):
    k = b.get("counts", {})
    caps = [n]
    if k.get("per_month"):
        caps.append(k["per_month"])
    if k.get("per_day"):
        caps.append(30 * k["per_day"])
    if k.get("per_year"):
        caps.append(k["per_year"] / 12)
    return min(caps)


def evaluate(card, profile, choices, tier):
    # (v0.3) 환산 비율은 reward_programs 표 우선. '포인트·마일리지 포함'이 꺼져 있으면 POINT·MILEAGE는 0원으로 본다
    include_points = profile.get("include_points", True)
    def unit_value(u):
        if u.get("type") in ("POINT", "MILEAGE") and not include_points:
            return 0.0
        prog = PROGRAMS.get(u.get("program"))
        return prog["krw_value"] if prog else u["krw_value"]
    units = {u["code"]: unit_value(u) for u in card["reward_units"]}
    pools = {p["id"]: p for p in card.get("limit_pools", [])}
    by_id = {b["id"]: b for b in card["benefits"]}
    used = {}        # pool id -> 사용량(혜택 단위)
    total = 0.0
    benefited = 0.0  # 혜택이 적용된 이용금액(실적 제외 계산용)
    detail = []
    # (12/12, 설계 13장 27번) 중복 규칙 근거가 없으면 보수적으로 MAX_ONLY (이전 기본값: ADDITIVE)
    mode = card.get("stacking", {}).get("mode", "MAX_ONLY")

    def cap(pid):
        p = pools[pid]
        c = p["cap_by_tier"]
        v = c.get("*", c.get(tier)) if ("*" in c or tier in c) else 0
        if v is None:
            return None
        # (v0.2) 특정 달 한도(신한 5·12월 상향)는 1년 평균으로 녹인다
        bm = p.get("cap_by_month") or {}
        if bm:
            extra = sum((m.get("*", m.get(tier)) or v) - v for m in bm.values())
            v = v + extra / 12
        # 일 한도는 한 달 30일, 연 한도는 12개월로 나눠 월 단위로 근사
        return v * 30 if p["period"] == "DAY" else (v / 12 if p["period"] == "YEAR" else (v / 6 if p["period"] == "HALF_YEAR" else v))

    for line in profile["lines"]:
        n = max(1, line["count"])
        amt = line["amount"] / n
        cands = [b for b in card["benefits"] if benefit_applies(card, b, line, tier, choices, profile)]
        # 조건(최소 결제 금액 등) 때문에 0원이 되는 혜택은 다른 혜택을 끄지 못하게 먼저 걸러낸다
        cands = [b for b in cands if tx_benefit(b, amt) > 0]
        # overrides / 우선순위
        killed = {o for b in cands for o in b.get("overrides", [])}
        cands = [b for b in cands if b["id"] not in killed]
        # (v0.2) 결제수단이 영역을 바꾸는 카드(BC On&Off): 재분류 혜택이 걸리면 원래 영역 혜택은 뺀다
        rc = [b for b in cands if (b.get("conditions", {}).get("payment_methods") or {}).get("reclassify_to_category")]
        if rc:
            cands = rc + [b for b in cands if b.get("stacks_with_others") or b.get("precedence", 0) > max(x.get("precedence", 0) for x in rc)]
        normal = [b for b in cands if not b.get("stacks_with_others")]
        extra = [b for b in cands if b.get("stacks_with_others")]
        if mode in ("MAX_ONLY", "PRIORITY") and normal:
            key = (lambda b: (b.get("precedence", 0), tx_benefit(b, amt))) if mode == "PRIORITY" else (lambda b: tx_benefit(b, amt) * units[b["unit"]])
            normal = [max(normal, key=key)]
        for b in normal + extra:
            k = count_cap(b, n)
            v = tx_benefit(b, amt) * k
            # multipliers(매월 1일 2배)는 결제 날짜 정보가 없어 계산하지 않는다
            fallback = 0.0
            for pid in b.get("limit_pools", []):
                p = pools[pid]
                if p.get("measure") == "ELIGIBLE_AMOUNT":
                    room = cap(pid) - used.get(pid, 0)
                    elig = min(amt * k, max(0, room))
                    used[pid] = used.get(pid, 0) + elig
                    v = v * (elig / (amt * k)) if amt * k else 0
                    continue
                room = cap(pid)
                if room is None:
                    continue
                room -= used.get(pid, 0)
                par = p.get("parent_pool")
                if par:
                    room = min(room, cap(par) - used.get(par, 0))
                take = max(0.0, min(v, room))
                if take < v and p.get("on_exceed") == "FALLBACK_TO_BASE":
                    base = next((x for x in card["benefits"] if x["id"] in b.get("overrides", [])), None)
                    if base:
                        fallback = tx_benefit(base, amt) * k * (1 - take / v)
                v = take
                used[pid] = used.get(pid, 0) + take
                if par:
                    used[par] = used.get(par, 0) + take
            krw = (v + fallback) * units[b["unit"]]
            if krw > 0:
                total += krw
                detail.append((line["label"], b["id"], round(krw)))
                if b["kind"] == "DISCOUNT":
                    benefited += amt * k
    # 기간 고정형(Monthly 리워드 등)
    for b in card["benefits"]:
        if b["calc"]["method"] == "FIXED_PER_PERIOD" and b["evaluability"] == "CALCULABLE":
            if b.get("required_tiers") is None or tier in b["required_tiers"]:
                v = (b["calc"].get("amount_by_tier") or {}).get(tier) or b["calc"].get("amount") or 0
                for pid in b.get("limit_pools", []):
                    c = cap(pid)
                    v = min(v, c) if c is not None else v
                if v:
                    total += v * units[b["unit"]]
                    detail.append(("전월실적 보상", b["id"], v))
    return total, benefited, detail


def prev_spend(card, profile, benefited=0.0):
    ex = set(card["prev_month_spend"]["excluded"])
    s = sum(l["amount"] for l in profile["lines"] if l["category"] not in ex)
    if card["prev_month_spend"].get("excludes_benefited_tx", {}).get("enabled"):
        s -= benefited
    return s


def best(card, profile):
    opts = card.get("options", [])
    combos = list(itertools.product(*[[c["id"] for c in o["choices"]] for o in opts])) or [()]
    res = None
    for combo in combos:
        ch = set(combo)
        if not card["prev_month_spend"]["applies"]:
            tier = None
            tot, _, det = evaluate(card, profile, ch, tier)
        else:
            tier = tier_of(card, prev_spend(card, profile))
            tot, benef, det = evaluate(card, profile, ch, tier)
            # 혜택 적용분이 실적에서 빠지는 카드: 다음 달 구간을 다시 계산.
            # 구간이 달마다 오르내리면(진동) 두 상태의 평균을 월 혜택으로 본다.
            if card["prev_month_spend"].get("excludes_benefited_tx", {}).get("enabled"):
                seen = [(tier, tot, det)]
                for _ in range(4):
                    t2 = tier_of(card, prev_spend(card, profile, benef))
                    tot2, benef, det2 = evaluate(card, profile, ch, t2)
                    if t2 == seen[-1][0]:
                        break
                    hit = [i for i, x in enumerate(seen) if x[0] == t2]
                    seen.append((t2, tot2, det2))
                    if hit:
                        cyc = seen[hit[0]:-1]
                        tier = "/".join(str(x[0]) for x in cyc) + " 교대"
                        tot = sum(x[1] for x in cyc) / len(cyc)
                        det = [d for x in cyc for d in x[2]]
                        break
                else:
                    pass
                if not tier or "교대" not in str(tier):
                    tier, tot, det = seen[-1]
        if res is None or tot > res["benefit"]:
            res = {"benefit": tot, "choices": combo, "tier": tier, "detail": det}
    # (12/12, 설계 6.3·12/8 확정) 브랜드별 연회비 중 최댓값으로 계산 (이전: 최솟값)
    fee = max(f["total"] for f in card["annual_fee"])
    res["net"] = res["benefit"] - fee / 12
    return res


if __name__ == "__main__":
    cards = [json.load(open(f)) for f in sorted(glob.glob(sys.argv[1] + "/*.json"))]
    profiles = json.load(open(sys.argv[2]))
    out = {}
    for p in profiles:
        rows = []
        for c in cards:
            r = best(c, p)
            rows.append({"card": c["name"], "tier": r["tier"], "choices": list(r["choices"]),
                         "monthly_benefit": round(r["benefit"]), "monthly_fee": round(max(f["total"] for f in c["annual_fee"]) / 12),
                         "net": round(r["net"]), "detail": r["detail"]})
        rows.sort(key=lambda x: -x["net"])
        out[p["name"]] = rows
        print(f"\n=== {p['name']} ===")
        for r in rows:
            print(f"{r['net']:>7,}원  (혜택 {r['monthly_benefit']:>6,} - 연회비/12 {r['monthly_fee']:>5,})  {r['card']}  구간={r['tier']} 선택={r['choices']}")
    json.dump(out, open(sys.argv[3], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
