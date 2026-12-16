-- DustFlip: 재료 시세 추이(v0.6.13) — 날마다 요약(일봉)과, 지금 시세를 견줄 값들.
--
-- 급등 상한(AH/Prices.lua)은 사재기 한 번에 속지 않으려고 값을 낮춰 센다. 그런데 주말처럼 사는 사람이 늘어 진짜로
-- 오른 값까지 고치면 지나치다. 증권·코인 거래소도 자동 판단(코인 선물의 강제 청산)에는 조작하기 어려운 기준값(여러
-- 거래소의 중앙값, 시간 가중 평균: 마크 가격)을 쓰지만, 사람에게는 값을 고치지 않고 차트와 지표를 보여 주고(일봉,
-- 이동평균선, 52주 최고·최저, 거래량), 급변하면 표시만 하거나 잠깐 멈춘다(변동성 완화 장치). 그래서 여기서는 값을
-- 고치지 않고, 하루를 줄인 기록을 남겨 시세 추이 창(UI/TrendFrame.lua)에 보여 준다. 판단은 사용자가 한다.
--
-- 날마다 요약: 경매장·재료마다 하루를 시가·고가·저가·종가와 중앙값으로 줄여 T.KEEP(90)일 남긴다(ns.db.priceDay).
--   시세 이력(ns.db.priceHist)은 급등 상한을 위한 것이라 7일·150개까지만 두므로, 시세를 이력에 넣을 때마다
--   (P.AddSample) 그날 요약을 이력에서 다시 센다. 이력은 20분 칸에 하나라 하루에 많아야 72개: 오늘 것은 늘 다 있다.
--   중앙값: 그날 시세를 머문 시간(다음 시세까지, 마지막은 그날 끝이나 지금까지, 하나에 P.HOLD 까지)으로 가중한
--     중앙값. 시간 가중 평균 가격(TWAP)처럼 시간으로 센다: 한 시간에 몇 번 스캔해도 그 한 시간만큼만 센다.
--   이미 적은 요약이 이번에 센 것보다 시세를 더 많이 봤으면(그사이 이력에서 오래된 시세가 지워짐) 그대로 둔다.
--   접속할 때 이력 전부로 한 번 채운다(T.Build): 이 기능 전에 본 시세도 이력에 남은 7일만큼은 들어간다.
-- 견줄 값(가격 기준마다, 날의 값 = 그날 중앙값):
--   전일비: 지금 시세(마지막 스캔) / 그 앞 날의 중앙값. 지난주 같은 요일 대비: 마지막 날 / 7일 전.
--   7일 중앙값: 마지막 날까지 7일의 중앙값(이동평균선 대신 중앙값: 사재기 하루에 끌려가지 않는다).
--   4주 범위: 마지막 날까지 28일 중앙값의 최저·최고와 지금 시세의 자리(52주 최고·최저처럼).
--   매물: 지금 개수와 평소 개수(P.UsualUnits, 거래량처럼).
--   요일 효과(계절 지수): 최근 T.WEEK_DAYS(56)일 중 기록이 있는 날마다, 앞뒤 3일(7일) 기록의 평균에 대한 비율.
--     요일마다 그 비율의 중앙값. 며칠째 오르거나 내리는 흐름(추세)을 빼고 요일만 본다(통계청·한국은행의 계절조정이
--     가운데 이동평균에 대한 비율로 계절 지수를 내는 것과 같은 방법). 7일에는 요일이 하나씩 다 들어 있어 평균이
--     요일 효과를 고르게 나눠 갖는다. 중앙값으로 견주면 추세가 있을 때 주말 효과가 작게 나온다(하루 3%씩 내리는
--     가짜 3주에서 주말 +10% 가 +3.9% 로). 사재기로 튄 날은 그날 값이 이미 중앙값(머문 시간 가중)이라 덜 끌려가고,
--     요일마다 여러 주의 비율에서 중앙값을 쓴다. 7일 중 T.WEEK_WIN_MIN(5)일은 기록이 있어야 그날 비율을 낸다(마지막
--     이틀처럼 한쪽만 있는 날은 빠진다). 요일마다 T.WEEK_MIN(2)번은 봐야 보인다(2주쯤).
--   날짜는 이 컴퓨터 시각으로 나눈다(게임의 date). 날 수 계산은 달력 계산(T.DayNum)으로 해서 서머타임에도 맞다.
local _, ns = ...
local P = ns.Prices

local T = { ver = 0 }
ns.Trend = T

T.KEEP = 90           -- 날마다 요약을 남기는 날 수
T.MIN_HOLD = 60       -- 시세 하나가 적어도 머문 시간(초): 그날 마지막 스캔이 지금이어도 센다
T.MA_DAYS = 7         -- 이동 중앙값 날 수
T.MA_MIN = 3          -- 그중 이만큼은 기록이 있어야 낸다(4주 범위도)
T.RANGE_DAYS = 28     -- 범위를 보는 날 수
T.WEEK_DAYS = 56      -- 요일 효과를 보는 날 수(8주)
T.WEEK_HALF = 3       -- 요일 효과의 가운데 이동평균: 앞뒤 3일(7일)
T.WEEK_WIN_MIN = 5    -- 그 7일 중 이만큼은 기록이 있어야 그날 비율을 낸다
T.WEEK_MIN = 2        -- 모든 요일을 이만큼 봐야 요일 효과를 보인다

------------------------------------------------------------------ 날짜
--- 시각 t 가 든 날의 0시(이 컴퓨터 시각).
function T.DayStart(t)
    local d = date("*t", t)
    return t - ((d.hour * 60 + d.min) * 60 + d.sec)
end

--- 시각 t 가 든 날의 키: 20261213.
function T.Key(t)
    return tonumber(date("%Y%m%d", t))
end

--- 시각 t 가 든 날: 키, 그날 0시, 다음 날 0시.
function T.Day(t)
    local t0 = T.DayStart(t)
    return T.Key(t), t0, T.DayStart(t0 + 30 * 3600)
end

--- 날 키 → 1970-01-01 부터 센 날 수(달력 계산: 시각대·서머타임과 상관없다).
function T.DayNum(dk)
    local y, m, d = math.floor(dk / 10000), math.floor(dk / 100) % 100, dk % 100
    if m <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local doy = math.floor((153 * ((m + 9) % 12) + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

--- 날 수 → 날 키.
function T.FromDayNum(z)
    z = z + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = mp < 10 and mp + 3 or mp - 9
    local y = yoe + era * 400 + (m <= 2 and 1 or 0)
    return y * 10000 + m * 100 + d
end

--- 날 수의 요일: 0 = 일요일 … 6 = 토요일(1970-01-01 은 목요일).
function T.Weekday(num)
    return (num + 4) % 7
end

--- 남기는 가장 오래된 날의 키(지금으로부터 T.KEEP 일, 오늘 포함).
function T.Cutoff(now)
    return T.FromDayNum(T.DayNum(T.Key(now)) - T.KEEP + 1)
end

------------------------------------------------------------------ 저장
local function dayAll()
    local all = rawget(ns.db, "priceDay")
    if type(all) ~= "table" then
        all = {}
        ns.db.priceDay = all
    end
    return all
end

-- 시간대별 요약(v0.6.14, 아래 "시간대별" 절): ns.db.priceHour, 모양은 날마다 요약과 같다.
local function hourAll()
    local all = rawget(ns.db, "priceHour")
    if type(all) ~= "table" then
        all = {}
        ns.db.priceHour = all
    end
    return all
end

-- all[key][id] (날마다 요약, 시간대별 요약이 같은 모양). make 면 없을 때 만든다(아니면 nil).
local function bookOf(all, key, id, make)
    local b = all[key]
    if type(b) ~= "table" then
        if not make then return nil end
        b = {}
        all[key] = b
    end
    local book = b[id]
    if type(book) ~= "table" then
        if not make then return nil end
        book = {}
        b[id] = book
    end
    return book
end

--- 경매장·재료의 날마다 요약 { [날 키] = 글자 }. make 면 없을 때 만든다(아니면 nil).
function T.Book(key, id, make)
    return bookOf(dayAll(), key, id, make)
end

-- 저장 형식: 글자 하나에 빈칸으로 나눈 값. 시세 수, 개수 중앙값, 그날 처음·마지막 시세의 시각(0시부터 분), 그리고
-- 가격 기준마다(최저가·하위 10%·하위 20% 순) 시가 고가 저가 종가 중앙값. 모르는 값은 "-".
-- 표로 두면 저장 파일에 값마다 한 줄씩 들어가, 90일 × 재료 24종 × 경매장 둘이면 너무 길어진다.
local FIELDS = { "o", "h", "l", "c", "m" }

local function num(x)
    if type(x) ~= "number" then return "-" end
    return string.format("%d", math.floor(x + 0.5))
end

--- 하루 요약 → 저장 글자.
function T.Encode(d)
    local out = { num(d.n or 0), num(d.u), num(d.f), num(d.e) }
    for _, m in ipairs(P.METHODS) do
        local v = d[m] or {}
        for _, k in ipairs(FIELDS) do out[#out + 1] = num(v[k]) end
    end
    return table.concat(out, " ")
end

--- 저장 글자 → { n = 시세 수, u = 개수 중앙값, f, e = 처음·마지막 시각(분), min = { o, h, l, c, m }, p10, p20 }.
function T.Parse(s)
    if type(s) ~= "string" then return nil end
    local v, i = {}, 0
    for tok in s:gmatch("%S+") do
        i = i + 1
        v[i] = tonumber(tok)
    end
    local d = { n = v[1] or 0, u = v[2], f = v[3], e = v[4] }
    for j, m in ipairs(P.METHODS) do
        local at = 4 + (j - 1) * #FIELDS
        local e = {}
        for k, name in ipairs(FIELDS) do e[name] = v[at + k] end
        if e.m then d[m] = e end
    end
    return d
end

------------------------------------------------------------------ 하루 요약
--- 이력 h(오래된 것부터)의 [t0, t1) 시세로 하루 요약을 센다(그날 시세가 없으면 nil). now = 지금(오늘이면 마지막
--- 시세는 지금까지 머문다).
function T.Summarize(h, t0, t1, now)
    local list = {}
    for _, s in ipairs(h) do
        if s[1] >= t0 and s[1] < t1 then list[#list + 1] = s end
    end
    local n = #list
    if n == 0 then return nil end
    local stop = math.min(t1, math.max(now or t1, list[n][1]))
    local w = {}
    for i, s in ipairs(list) do
        local nextT = i < n and list[i + 1][1] or stop
        w[i] = math.max(T.MIN_HOLD, math.min(nextT - s[1], P.HOLD))
    end
    local d = { n = n, f = math.floor((list[1][1] - t0) / 60), e = math.floor((list[n][1] - t0) / 60) }
    for _, m in ipairs(P.METHODS) do
        local v, wl, total = {}, {}, 0
        for i, s in ipairs(list) do
            local p = P.SamplePrice(s, m)
            if type(p) == "number" then
                v.o = v.o or p
                v.c = p
                if not v.h or p > v.h then v.h = p end
                if not v.l or p < v.l then v.l = p end
                wl[#wl + 1] = { p, w[i] }
                total = total + w[i]
            end
        end
        if v.o then
            v.m = P.WeightedMedian(wl, total)
            d[m] = v
        end
    end
    local ul, ut = {}, 0
    for i, s in ipairs(list) do
        if type(s[5]) == "number" then
            ul[#ul + 1] = { s[5], w[i] }
            ut = ut + w[i]
        end
    end
    if ut > 0 then d.u = P.WeightedMedian(ul, ut) end
    return d
end

--- 오래된 날(cut 앞, 주지 않으면 T.KEEP 일 밖)을 지운다.
function T.Prune(book, now, cut)
    cut = cut or T.Cutoff(now or time())
    for dk in pairs(book) do
        if type(dk) ~= "number" or dk < cut then book[dk] = nil end
    end
end

--- 시각 t 의 날 요약을 그 재료의 시세 이력으로 다시 센다(P.AddSample 이 부른다). 이미 적은 요약이 시세를 더 많이
--- 봤으면 그대로 둔다. @return boolean 적었는가(같은 값이면 그대로 둔 것도 적은 것으로 센다)
function T.Update(key, id, t, now)
    if type(key) ~= "string" or type(id) ~= "number" or type(t) ~= "number" then return false end
    now = now or time()
    local dk, t0, t1 = T.Day(t)
    if not dk or dk < T.Cutoff(now) then return false end
    local h = P.History(key, id)
    if type(h) ~= "table" then return false end
    T.UpdateHours(key, id, h, dk, t0, t1, now)     -- 시간대별(v0.6.14): 날마다 요약과 따로 남긴다
    local d = T.Summarize(h, t0, t1, now)
    if not d then return false end
    local book = T.Book(key, id, true)
    local old = book[dk]
    if type(old) == "string" and (tonumber(old:match("^(%d+)")) or 0) > d.n then return false end
    local new = T.Encode(d)
    if old ~= new then
        if old == nil then T.Prune(book, now) end
        book[dk] = new
        T.ver = T.ver + 1
    end
    return true
end

--- 시세 이력 전부로 날마다 요약을 채우고 오래된 날을 지운다(접속할 때, P.SeedHistory 끝).
function T.Build(now)
    now = now or time()
    local hist = rawget(ns.db, "priceHist")
    if type(hist) == "table" then
        for key, b in pairs(hist) do
            if type(b) == "table" then
                for id, h in pairs(b) do
                    if type(h) == "table" then
                        local last
                        for _, s in ipairs(h) do
                            local dk = type(s) == "table" and type(s[1]) == "number" and T.Key(s[1])
                            if dk and dk ~= last then
                                last = dk
                                T.Update(key, id, s[1], now)
                            end
                        end
                    end
                end
            end
        end
    end
    for _, b in pairs(dayAll()) do
        if type(b) == "table" then
            for _, book in pairs(b) do
                if type(book) == "table" then T.Prune(book, now) end
            end
        end
    end
    local hourCut = T.HourCutoff(now)
    for _, b in pairs(hourAll()) do
        if type(b) == "table" then
            for _, book in pairs(b) do
                if type(book) == "table" then T.Prune(book, now, hourCut) end
            end
        end
    end
end

------------------------------------------------------------------ 견줄 값
local function median(list)
    local n = #list
    if n == 0 then return nil end
    local s = {}
    for i, v in ipairs(list) do s[i] = v end
    table.sort(s)
    if n % 2 == 1 then return s[(n + 1) / 2] end
    return (s[n / 2] + s[n / 2 + 1]) / 2
end
T.Median = median

-- 기록이 있는 날(가격 기준 m 의 값이 있는 것)을 오래된 것부터: { { num, dk, wday, d = 요약, v = 그날 중앙값 }, ... }
local function dayList(key, id, m)
    local out = {}
    for dk, s in pairs(T.Book(key, id) or {}) do
        if type(dk) == "number" then
            local d = T.Parse(s)
            local v = d and d[m] and d[m].m
            if v then
                local n = T.DayNum(dk)
                out[#out + 1] = { num = n, dk = dk, wday = T.Weekday(n), d = d, v = v }
            end
        end
    end
    table.sort(out, function(a, b) return a.num < b.num end)
    return out
end
T.DayList = dayList

--- 시세판 한 줄(재료 하나, 가격 기준 m): { cur = 지금 시세(마지막 스캔의 경매장 값), t = 그 시각, stale = 지난 시세,
---   rec = 그 기록, units = 지금 개수, prev = 그 앞 날 { num, dk, wday, v = 중앙값 }, chg = cur / prev.v - 1,
---   spike = 급등 상한으로 낮춰 센 값(가격을 고르는 경매장의 기록이고 상한에 걸렸을 때) }.
function T.Quote(key, id, m, now)
    now = now or time()
    m = m or P.Method()
    local q = { id = id, key = key }
    local b = ns.db.prices and ns.db.prices[key]
    local rec = type(b) == "table" and b[id] or nil
    local price = type(rec) == "table" and P.PriceOfRec(rec, m) or nil
    if price then
        q.cur, q.t, q.stale, q.rec, q.units = price, rec.t, P.Stale(rec), rec, rec.units
    else
        local h = P.History(key, id)
        local s = h and h[#h]
        if s then q.cur, q.t, q.units = P.SamplePrice(s, m), s[1], s[5] end
    end
    if not q.cur then return q end
    local curNum = T.DayNum(T.Key(q.t or now))
    local best
    for dk, s in pairs(T.Book(key, id) or {}) do
        if type(dk) == "number" then
            local n = T.DayNum(dk)
            if n < curNum and (not best or n > best.num) then
                local d = T.Parse(s)
                local v = d and d[m] and d[m].m
                if v then best = { num = n, dk = dk, wday = T.Weekday(n), v = v } end
            end
        end
    end
    if best and best.v > 0 then
        q.prev, q.chg = best, q.cur / best.v - 1
    end
    if q.rec and P.GuardOn() then
        local _, rkey = P.Raw(id)
        if rkey == key then
            local cap = P.Guard(key, id, q.rec).caps[m]
            if cap and q.cur > cap then q.spike = cap end
        end
    end
    return q
end

--- 고른 재료의 견줄 값 전부: T.Quote 에 더해 { days = 기록이 있는 날 수, first, last = 처음·마지막 날,
---   ma = 7일 중앙값, dev = cur / ma - 1, lo, hi = 4주 범위(날 중앙값), pos = 지금 시세의 자리(0 = 최저, 1 = 최고,
---   밖이면 0 아래·1 위), week = 7일 전 같은 요일, wow = last.v / week.v - 1, usual = 평소 개수,
---   wk = { [0..6] = { r = 요일 지수 - 1(본 날이 T.WEEK_MIN 이상일 때), n } }, wkDays = 요일 지수를 낸 날 수,
---   wkSeen = T.WEEK_MIN 번 본 요일 수, wkReady = 모든 요일을 그만큼 봄, weekend = 주말 지수 / 평일 지수 - 1(준비됐을 때) }.
function T.Stats(key, id, m, now)
    now = now or time()
    m = m or P.Method()
    local st = T.Quote(key, id, m, now)
    local days = dayList(key, id, m)
    st.days = #days
    st.wk, st.wkDays, st.wkSeen = {}, 0, 0
    for w = 0, 6 do st.wk[w] = { n = 0 } end
    if #days == 0 then return st end
    local last = days[#days]
    st.first, st.last = days[1], last
    local byNum, ma, rng = {}, {}, {}
    for _, e in ipairs(days) do
        byNum[e.num] = e
        if e.num > last.num - T.MA_DAYS then ma[#ma + 1] = e.v end
        if e.num > last.num - T.RANGE_DAYS then rng[#rng + 1] = e.v end
    end
    if #ma >= T.MA_MIN then st.ma = median(ma) end
    if #rng >= T.MA_MIN then
        st.lo, st.hi = math.min(unpack(rng)), math.max(unpack(rng))
    end
    if st.cur and st.ma and st.ma > 0 then st.dev = st.cur / st.ma - 1 end
    if st.cur and st.lo and st.hi > st.lo then st.pos = (st.cur - st.lo) / (st.hi - st.lo) end
    local week = byNum[last.num - 7]
    if week and week.v > 0 then st.week, st.wow = week, last.v / week.v - 1 end
    local h = P.History(key, id)
    if h and st.t then st.usual = P.UsualUnits(h, st.t) end

    -- 요일 효과: 날마다 앞뒤 3일(7일) 기록의 평균에 대한 비율을 요일마다 모은다
    local weekend, weekday = {}, {}
    for _, e in ipairs(days) do
        if e.num > last.num - T.WEEK_DAYS then
            local sum, cnt = 0, 0
            for j = e.num - T.WEEK_HALF, e.num + T.WEEK_HALF do
                if byNum[j] then sum, cnt = sum + byNum[j].v, cnt + 1 end
            end
            local c = cnt >= T.WEEK_WIN_MIN and sum / cnt or nil
            if c and c > 0 then
                local r = e.v / c
                local slot = st.wk[e.wday]
                slot.list = slot.list or {}
                slot.list[#slot.list + 1] = r
                slot.n = slot.n + 1
                st.wkDays = st.wkDays + 1
                local into = (e.wday == 0 or e.wday == 6) and weekend or weekday
                into[#into + 1] = r
            end
        end
    end
    for w = 0, 6 do
        local slot = st.wk[w]
        if slot.n >= T.WEEK_MIN then
            slot.r = median(slot.list) - 1
            st.wkSeen = st.wkSeen + 1
        end
    end
    st.wkReady = st.wkSeen == 7
    if st.wkReady then
        local a, b = median(weekend), median(weekday)
        if b and b > 0 then st.weekend = a / b - 1 end
    end
    return st
end

--- 차트용: 오늘까지 days 일(오래된 것부터) { { num, dk, wday, d = 요약(없으면 nil), v = 그날 중앙값, ma = 7일 중앙값 } }.
function T.Series(key, id, m, days, now)
    now = now or time()
    m = m or P.Method()
    local today = T.DayNum(T.Key(now))
    local from = today - days + 1
    local parsed, vals = {}, {}
    for dk, s in pairs(T.Book(key, id) or {}) do
        if type(dk) == "number" then
            local n = T.DayNum(dk)
            if n > from - T.MA_DAYS and n <= today then
                local d = T.Parse(s)
                parsed[n] = d
                vals[n] = d and d[m] and d[m].m
            end
        end
    end
    local out = {}
    for n = from, today do
        local win = {}
        for j = n - T.MA_DAYS + 1, n do
            if vals[j] then win[#win + 1] = vals[j] end
        end
        out[#out + 1] = { num = n, dk = T.FromDayNum(n), wday = T.Weekday(n), d = parsed[n], v = vals[n],
            ma = #win >= T.MA_MIN and median(win) or nil }
    end
    return out
end

------------------------------------------------------------------ 시간대별(v0.6.14)
-- 하루를 시간대별로. 날마다 요약에는 시각이 남지 않고 시세 이력은 7일·150개까지라, 시세를 이력에 넣을
-- 때마다(T.Update) 그날을 시간대(0~23시, 이 컴퓨터 시각)마다 줄여 T.HOUR_KEEP(28)일 남긴다(ns.db.priceHour). 이 PC의
-- 이력(2026-12-14)은 진영 경매장이 하루·시간대 5개뿐이라 7일 이력만으로는 모자랐다. 12주 차트는 뺐다(2026-12-14
-- "고작 게임인데 12주 추이정도는 필요없을거같아").
--   스캔한 시세만 쓴다(개수를 아는 것). 분해 기록에서 채운 시세(P.SeedHistory)는 그 시각에 본 값이 아니라 그 앞
--     스캔의 값이라 뺀다.
--   시간대 칸: 그날 그 시간대 시세들의 값마다 중앙값(20분 칸이라 많아야 셋).
--   하루 보기(T.DayHours, T.HourDays): 시세 추이 창의 [시간대]는 고른 하루의 칸 값을 골드 그대로 보이고, 기록이
--     있는 앞·다음 날로 넘긴다(2026-12-14 "시간대가 어느 일자인지 적어주고 2주나 4주에서 일자를 선택하면 그 일자의
--     시간대를 보여주게", "시간대에서도 골드로 보이게해 통일해서"). 첫 판은 아래 4주 지수만 % 막대로 그려 어느 날의
--     시세인지 알 수 없었고, 날짜별 차트와 눈금도 달랐다.
--   시간대 효과(T.Hours, 요일 효과처럼 아래 글과 툴팁에): 칸마다, 앞뒤 T.HOUR_HALF(12)시간 안의 칸들(자기 포함)의
--     중앙값에 대한 비율. 시간대마다 그 비율의 중앙값. 며칠째 오르거나 내리는 흐름(2026-12-14 상급 황천의 정수는
--     하루에 -41%)은 빠지고 하루 안의 오르내림만 남는다. 날짜가 아니라 앞뒤 시간을 기준으로 하므로 자정을 넘긴
--     접속도 한 덩어리다. 앞뒤 12시간에 다른 칸이 없으면(그 시간에만 스캔) 기준이 없어 넣지 않는다.
--   가장 싼·비싼 시간대: T.HOUR_MIN_DAYS(2)일 이상 기록된 시간대가 T.HOUR_MIN_HOURS(3)개 이상일 때 그중에서
--     고른다(하루만 본 값은 그날 사정일 수 있다).
T.HOUR_KEEP = 28
T.HOUR_HALF = 12
T.HOUR_MIN_DAYS = 2
T.HOUR_MIN_HOURS = 3

--- 시각 t 의 시(0~23, 이 컴퓨터 시각).
function T.Hour(t)
    return tonumber(date("%H", t))
end

--- 시간대별 요약을 남기는 가장 오래된 날의 키(지금으로부터 T.HOUR_KEEP 일, 오늘 포함).
function T.HourCutoff(now)
    return T.FromDayNum(T.DayNum(T.Key(now)) - T.HOUR_KEEP + 1)
end

--- 경매장·재료의 시간대별 요약 { [날 키] = 글자 }. make 면 없을 때 만든다(아니면 nil).
function T.HourBook(key, id, make)
    return bookOf(hourAll(), key, id, make)
end

-- 저장 형식(날 하나): 빈칸으로 나눈 값. 그날 쓴 스캔 시세 수, 그리고 시간대마다 시(0~23) 최저가 하위10% 하위20%
-- 개수. 모르는 값은 "-". 날마다 요약처럼 글자 하나로 둬서 저장 파일이 길어지지 않게 한다.
local HOUR_FIELDS = 4

--- 이력 h 의 [t0, t1) 스캔 시세(개수를 아는 것)를 시간대마다 줄인다: { n = 시세 수, [시] = { 시, 최저가, 하위 10%,
--- 하위 20%, 개수 } }(값마다 그 시간대 시세들의 중앙값. 시세 이력과 같은 순서라 P.SamplePrice 로 값을 꺼낸다).
--- 스캔 시세가 없으면 nil.
function T.HourCells(h, t0, t1)
    local groups, n = {}, 0
    for _, s in ipairs(h) do
        if type(s) == "table" and type(s[1]) == "number" and s[1] >= t0 and s[1] < t1
            and type(s[2]) == "number" and type(s[5]) == "number" then
            local hr = T.Hour(s[1])
            local g = groups[hr]
            if not g then
                g = { {}, {}, {}, {} }
                groups[hr] = g
            end
            for j = 1, HOUR_FIELDS do
                local v = s[j + 1]
                if type(v) == "number" then g[j][#g[j] + 1] = v end
            end
            n = n + 1
        end
    end
    if n == 0 then return nil end
    local out = { n = n }
    for hr, g in pairs(groups) do
        out[hr] = { hr, median(g[1]), median(g[2]), median(g[3]), median(g[4]) }
    end
    return out
end

--- 시간대별 요약 → 저장 글자.
function T.EncodeHours(c)
    local out = { num(c.n or 0) }
    for hr = 0, 23 do
        local cell = c[hr]
        if cell then
            out[#out + 1] = num(hr)
            for j = 2, HOUR_FIELDS + 1 do out[#out + 1] = num(cell[j]) end
        end
    end
    return table.concat(out, " ")
end

--- 저장 글자 → { n = 스캔 시세 수, [시] = { 시, 최저가, 하위 10%, 하위 20%, 개수 } }. 최저가가 없는 칸은 뺀다.
function T.ParseHours(s)
    if type(s) ~= "string" then return nil end
    local v, i = {}, 0
    for tok in s:gmatch("%S+") do
        i = i + 1
        v[i] = tonumber(tok)
    end
    local c = { n = v[1] or 0 }
    for at = 2, i - HOUR_FIELDS, HOUR_FIELDS + 1 do
        local hr = v[at]
        if hr and hr >= 0 and hr <= 23 and hr == math.floor(hr) and v[at + 1] then
            c[hr] = { hr, v[at + 1], v[at + 2], v[at + 3], v[at + 4] }
        end
    end
    return c
end

--- 날 dk([t0, t1))의 시간대별 요약을 이력 h 로 다시 센다(T.Update 가 부른다). 이미 적은 요약이 스캔 시세를 더
--- 많이 봤으면(그사이 이력에서 오래된 시세가 지워짐) 그대로 둔다. @return boolean 적었는가(같은 값이면 그대로 둔
--- 것도 적은 것으로 센다)
function T.UpdateHours(key, id, h, dk, t0, t1, now)
    if dk < T.HourCutoff(now) then return false end
    local c = T.HourCells(h, t0, t1)
    if not c then return false end
    local book = T.HourBook(key, id, true)
    local old = book[dk]
    if type(old) == "string" and (tonumber(old:match("^(%d+)")) or 0) > c.n then return false end
    local new = T.EncodeHours(c)
    if old ~= new then
        if old == nil then T.Prune(book, now, T.HourCutoff(now)) end
        book[dk] = new
        T.ver = T.ver + 1
    end
    return true
end

--- 시간대 효과(가격 기준 m, 최근 T.HOUR_KEEP 일): { h = { [0..23] = { r = 시간대 지수 - 1(비율을 낸 날이 있을 때),
---   days = 비율을 낸 날 수, seen = 본 날 수, v = 본 값(칸)의 중앙값, lo, hi = 본 값의 최저·최고, u = 개수 중앙값 } },
---   days = 본 날 수, hours = 본 시간대 수, scans = 쓴 스캔 시세 수, good = T.HOUR_MIN_DAYS 일 이상 비율을 낸 시간대 수,
---   ready = good 이 T.HOUR_MIN_HOURS 이상, best, worst = 그중 지수가 가장 낮은·높은 시(ready 일 때, 같으면 이른 시) }.
function T.Hours(key, id, m, now)
    now = now or time()
    m = m or P.Method()
    local out = { h = {}, days = 0, hours = 0, scans = 0, good = 0 }
    local cut = T.HourCutoff(now)
    local cells = {}
    for dk, s in pairs(T.HourBook(key, id) or {}) do
        local c = type(dk) == "number" and dk >= cut and T.ParseHours(s)
        if c then
            local base, any = T.DayNum(dk) * 24, false
            for hr = 0, 23 do
                local p = c[hr] and P.SamplePrice(c[hr], m)
                if type(p) == "number" and p > 0 then
                    cells[#cells + 1] = { at = base + hr, hr = hr, p = p, u = c[hr][5] }
                    any = true
                end
            end
            if any then
                out.days = out.days + 1
                out.scans = out.scans + (c.n or 0)
            end
        end
    end
    table.sort(cells, function(a, b) return a.at < b.at end)
    local by = {}
    local from = 1
    for _, c in ipairs(cells) do
        while cells[from].at < c.at - T.HOUR_HALF do from = from + 1 end
        local win, j = {}, from
        while cells[j] and cells[j].at <= c.at + T.HOUR_HALF do
            win[#win + 1] = cells[j].p
            j = j + 1
        end
        local b = by[c.hr]
        if not b then
            b = { rs = {}, ps = {}, us = {} }
            by[c.hr] = b
        end
        b.ps[#b.ps + 1] = c.p
        if type(c.u) == "number" then b.us[#b.us + 1] = c.u end
        local level = #win >= 2 and median(win) or nil
        if level and level > 0 then b.rs[#b.rs + 1] = c.p / level end
    end
    for hr = 0, 23 do
        local b = by[hr]
        if b then
            local e = { days = #b.rs, seen = #b.ps, v = median(b.ps), lo = math.min(unpack(b.ps)),
                hi = math.max(unpack(b.ps)), u = median(b.us) }
            if e.days > 0 then e.r = median(b.rs) - 1 end
            out.h[hr] = e
            out.hours = out.hours + 1
            if e.r and e.days >= T.HOUR_MIN_DAYS then
                out.good = out.good + 1
                if not out.best or e.r < out.h[out.best].r then out.best = hr end
                if not out.worst or e.r > out.h[out.worst].r then out.worst = hr end
            end
        end
    end
    out.ready = out.good >= T.HOUR_MIN_HOURS
    if not out.ready then out.best, out.worst = nil, nil end
    return out
end

--- 시간대별 기록이 있는 날(최근 T.HOUR_KEEP 일, 오래된 것부터): { 날 키, ... }.
function T.HourDays(key, id, now)
    local cut, out = T.HourCutoff(now or time()), {}
    for dk, s in pairs(T.HourBook(key, id) or {}) do
        local c = type(dk) == "number" and dk >= cut and T.ParseHours(s)
        if c then
            for hr = 0, 23 do
                if c[hr] then
                    out[#out + 1] = dk
                    break
                end
            end
        end
    end
    table.sort(out)
    return out
end

--- 하루(dk)의 시간대별 시세(가격 기준 m): { dk, num, wday, h = { [시] = { p = 값, u = 개수, prev = { p, dk, hr } } },
---   hours = 본 시간대 수, scans = 그날 스캔 시세 수, lo, hi = 시간대 값의 최저·최고, loHr, hiHr = 그 시,
---   level = 시간대 값의 중앙값 }. prev = 바로 앞에 본 시간대 값(그날 첫 시간대는 앞 날의 마지막, 4주 안).
function T.DayHours(key, id, dk, m, now)
    now = now or time()
    m = m or P.Method()
    local dn = T.DayNum(dk)
    local out = { dk = dk, num = dn, wday = T.Weekday(dn), h = {}, hours = 0, scans = 0 }
    local cut = T.HourCutoff(now)
    local book = T.HourBook(key, id)
    if not book or dk < cut then return out end
    local function lastOf(c, d)
        for hr = 23, 0, -1 do
            local p = c[hr] and P.SamplePrice(c[hr], m)
            if type(p) == "number" and p > 0 then return { p = p, dk = d, hr = hr } end
        end
    end
    local prev, prevDk
    for d, s in pairs(book) do
        if type(d) == "number" and d >= cut and d < dk and (not prevDk or d > prevDk) then
            local c = T.ParseHours(s)
            local last = c and lastOf(c, d)
            if last then prev, prevDk = last, d end
        end
    end
    local c = T.ParseHours(book[dk])
    if not c then return out end
    out.scans = c.n or 0
    local vals = {}
    for hr = 0, 23 do
        local p = c[hr] and P.SamplePrice(c[hr], m)
        if type(p) == "number" and p > 0 then
            out.h[hr] = { p = p, u = c[hr][5], prev = prev }
            out.hours = out.hours + 1
            vals[#vals + 1] = p
            if not out.lo or p < out.lo then out.lo, out.loHr = p, hr end
            if not out.hi or p > out.hi then out.hi, out.hiHr = p, hr end
            prev = { p = p, dk = dk, hr = hr }
        end
    end
    out.level = median(vals)
    return out
end
