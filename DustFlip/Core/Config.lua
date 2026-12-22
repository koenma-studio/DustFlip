-- DustFlip: 설정 기본값과 저장 데이터.
--   DustFlipDB      계정 공통: 설정, 재료 시세와 시세 이력(v0.6.13), 분해 금지 목록, 경매장 구매가(v0.6.12: 부캐로
--                   사서 보낸 아이템도)
--   DustFlipCharDB  캐릭터별: 분해 큐, 세션 기록, 분해 기록, 가방 아이템이 처음 보인 시각(가방은 캐릭터마다 다르다),
--                   분해 기록의 시세를 시세 이력에 옮겼는지(histSeeded)
--
-- 포에버 클라이언트는 로그아웃 때 저장한 SavedVariables 를 다음 접속에서 못 불러오는 경우가 보고돼 있다.
-- 그래서 모든 값의 기본값을 여기 두고, 저장된 값이 없으면 기본값으로 돌아간다.
local _, ns = ...

ns.DEFAULTS = {
    version = 8,
    lang = nil,                 -- nil = 클라이언트 언어, "koKR" / "enUS"

    -- 기대값
    salvager = true,            -- 고급(녹색) 기대값에 비전 수거기(아케인 샐비저) 보너스를 넣는다
    dealSortBy = "profit",      -- 매물 목록 순서(열 제목 클릭): "profit"(기준 이익 열) / "ilvl" / "price" / "name"
    dealSortDesc = true,        -- 큰 것(가나다는 뒤)부터
    sellHouse = "faction",      -- 기대값에 쓸 판매 수수료: "faction"(5%) / "neutral"(15%)
    priceHouse = "faction",     -- 어느 경매장 시세로 계산할지: "faction" / "neutral" / "current"
    -- 구매 기준(v0.6.16: 분해 기록으로 다시 정함, 0.6.15 까지는 85% · 0). 2026-12-09~15 에 산 아이템 4,325개를 구매가 /
    -- 기대값으로 나눠 보니 94% 를 넘게 산 것은 본전이거나 손해였고(94~97% -2.8%), 0.6.13 의 기대값부터는 90~94% 도
    -- +7% 로 얇았다(기대값이 몇 % 틀리면 본전). 기대 이익 0.3골드 미만은 모두 합쳐 손해, 0.3~0.5골드는 개당 0.17골드만
    -- 남았다(분해 한 번에 9초쯤이라 시간당 70골드 안팎, 평균은 시간당 355골드).
    capRatio = 0.90,            -- 매입 상한 = 기대값 × 이 비율
    minProfit = 5000,           -- 매입 상한 = 기대값 - 최소 이익(동, 0.5골드),  둘 중 낮은 쪽
    -- 경매장 이득 매물·[스캔]·[다음 매물 구매]에 넣는 등급: 고급(녹색)·희귀(파랑)·영웅(보라)
    ahQuality = { green = true, blue = true, epic = false },
    -- 찾을 장비(v0.6.25, 구매 기준 창 맨 위): 종류와 템렙 범위. 끈 종류는 [매물]이 검색하지 않고, 범위 밖 템렙은 매물
    -- 목록·[다음 매물 구매]에서 뺀다(다시 스캔하지 않아도 바로). 템렙 최대 0 = 제한 없음.
    ahClass = { armor = true, weapon = true },
    ahMinItemLevel = 1,
    ahMaxItemLevel = 0,
    -- 기준 밖 매물 숨기기(v0.6.25): 켜면 매물 목록에 구매 기준 이하(초록 가격) 매물만 둔다. 지금 살피는 매물은 둔다.
    hideOverCap = false,

    -- 시세(DustFlip 자체 스캔만 쓴다)
    priceMethod = "p10",        -- 재료 가격 기준: "min"(최저가) / "p10" / "p20"(올라온 개수 중 가장 싼 10%·20%의 평균)
    autoScan = false,           -- 경매장을 열 때 자동 스캔: 매물(무기·방어구)과, 오래됐으면 재료 시세(v0.6.16: 기본 끔)
    autoScanMinutes = 10,       -- 마지막 스캔 후 이만큼 지나야 다시 자동으로(0 = 열 때마다)
    verifyDeals = true,         -- 매물 확인: 목록 맨 위 매물의 경매 목록을 알아서 받아 입찰만 되는 매물을 뺀다(v0.6.11)
    spikeGuard = true,          -- 급등 상한(v0.6.13): 지금 시세가 평소(시세 이력)보다 크게 높으면 평소 값 쪽으로 낮춰 센다
    spikeRatio = 1.25,          -- 평소 값의 몇 배까지 셀지(1~3). 지금 매물이 얇으면(20개 미만) 1배, 평소만큼 있으면 2배(이 값이 더 크면 이 값)
    skipMats = {},              -- 재료 스캔에서 뺀 재료(v0.6.13, [재료] 왼쪽 톱니): [itemID] = true. 마지막 시세를 쓴다
    natureItems = {},           -- 분해해서 유연한 자연의 정수가 나온 아이템(v0.6.22): [itemID] = true. 목록에 없던 것만

    -- 구매 안전장치
    maxPrice = 100000,          -- 한 개 최대 가격(동). 10골드. 0 = 제한 없음
    budgetMode = "gold",        -- 구매 예산: "gold"(가진 골드, 경매장을 열 때마다 새로) / "fixed"(sessionBudget)
    sessionBudget = 4000000,    -- 고정 예산(동). 400골드. budgetMode = "fixed" 일 때만 쓴다
                                -- 사용 금액은 경매장을 열 때마다 0부터 다시 센다

    -- 판매(v0.6.24, UI/SellGuard.lua): 기본 경매장 [판매] 탭에서 올릴 가격이 이 경매장의 최근 24시간 스캔 최저가보다
    -- drop % 이상 낮으면 판매 버튼을 3초 덮는다(설정 창 맨 위 "재료 판매", 10~90%). 기본 50%: 사용자가 낚시로 느낀 것은
    -- 2026-12-15 밤 영원의 정수 4.50g에 올라온 1.50g(67% 낮음) 한 번뿐이었다. 스캔 기록의 35%·30% 낮은 두 건은 싸게 팔려는
    -- 단순 하락으로 봤다. 스캔 374번(12-10~16)을 되짚으면 50%는 2번만 막는다(25%는 20번).
    sellGuard = { enabled = true, drop = 50 },

    -- 분해
    deMinItemLevel = 1,         -- [가방에서 채우기] 템렙 범위
    deMaxItemLevel = 999,
    deRequireBuff = false,      -- 비전 수거기 버프가 없으면 분해 버튼을 잠근다
    fill = { green = true, blue = true, epic = false, boundOnly = false },    -- [가방에서 채우기] 조건
    protect = {},               -- [itemID] = true: 절대 분해하지 않음(분해 금지 목록)
    learnedNoDE = {},           -- [itemID] = true: 게임이 분해를 거부한 아이템(분해를 시도했다가 배움)
    protectEquipSets = true,    -- 장비 구성(장비 관리자)에 든 아이템은 큐에 넣지 않는다
    altClick = true,            -- 가방에서 Alt+클릭으로 큐에 넣기/빼기
    autoOpenQueue = true,       -- 큐에 아이템이 들어오면 가방 패널(분해 큐)을 연다

    -- 화면
    panel = { shown = true },
    bagPanel = { shown = true },
    guide = {},                 -- 사용법 안내(v0.6.16, UI/Guide.lua): [패널 키 "ah" / "bag"] = true 면 끝냄(다시 안 띄움)
    overlay = { enabled = true, offset = -150 },
    tooltip = { enabled = true },
    bagMarks = true,            -- 기본 가방 칸에 분해 큐 표시(분해 아이콘·큐 순서, 다음 차례는 금색 테두리)
    frames = {},                -- [창 키] = { point, relPoint, x, y }
    -- 시세 추이 창(v0.6.13): 보는 날 수(14·28, 0.6.13 의 84 는 28 로), 보는 차트(view = "hour" 면 시간대별, v0.6.14),
    --   경매장("faction"/"neutral", 없으면 가격을 고르는 경매장), 고른 재료
    trend = { days = 28 },

    -- 시세: prices[경매장 키][itemID] = { lo = 최저가, pct = { [10] = 하위 10% 평균, [20] }, thin, units, listed,
    --   base = 하위 n% 의 기준 개수, t = 시각, stale = 마지막 스캔에서 새로 받지 못한 시각, empty = 그때 매물 없음 }
    --   (v0.6.6 까지의 기록에는 pct 대신 a = { [20], [50], [100] } 가 있다)
    prices = {},
    scans = {},                 -- [경매장 키] = 마지막으로 재료 스캔을 끝낸 시각
    -- 시세 이력(v0.6.13, AH/Prices.lua): priceHist[경매장 키][itemID] = { { 시각, 최저가, 하위 10%, 하위 20%, 개수 }, ... }
    --   경매장·재료마다 20분 칸에 하나, 7일·150개까지. 급등 상한의 평소 값을 여기서 낸다
    priceHist = {},
    -- 날마다 요약(v0.6.13, AH/Trend.lua): priceDay[경매장 키][itemID][20261213] = "시세 수 개수 처음 마지막 | 기준마다
    --   시가 고가 저가 종가 중앙값". 90일까지. 시세 추이 창(UI/TrendFrame.lua)이 보여 준다(값은 고치지 않는다)
    priceDay = {},
    -- 시간대별 요약(v0.6.14, AH/Trend.lua): priceHour[경매장 키][itemID][20261214] = "스캔 수 | 시간대마다 시 최저가
    --   하위10% 하위20% 개수". 28일까지. 시세 추이 창의 [시간대]가 하루 중 몇 시에 싸고 비싼지 보여 준다
    priceHour = {},
    -- 경매장에서 산 장비의 구매가(AH/Bought.lua): 분해하면 분해 기록으로 옮긴다. 0.6.11 까지는 캐릭터마다 따로
    -- 적었다(DustFlipCharDB.bought). 그 목록은 그 캐릭터로 접속할 때 여기로 옮긴다(Bought.Adopt).
    bought = {},
    -- 캐릭터마다 최근 구매를 템렙별로 더한 값(v0.6.13, Disenchant/Log.lua Log.PublishLevels): deLevels[이름] =
    --   { at = 적은 시각, n = 구매 수, lv = { [템렙] = 구매가 합(동) } }. 분해 기록은 캐릭터마다 있어서, 접속하고 나갈 때
    --   여기 적어 둔다. 경매장을 보는 부캐의 재료 고르기 창이 마부 캐릭터가 산 템렙으로 끌 재료를 추천할 수 있게
    deLevels = {},
}

ns.CHAR_DEFAULTS = {
    version = 2,
    queue = {},                 -- { { guid, id, link }, ... } 분해할 순서대로
    stats = nil,                -- 지금 세션(Disenchant/Stats.lua): 번호, 시작·마지막 활동 시각, 경매장 구매 금액
    sessionSeq = 0,             -- 마지막 세션 번호
    log = {},                   -- 분해 기록(Disenchant/Log.lua): 분해할 때마다 하나, 오래된 것부터
    seen = {},                  -- 가방 아이템이 처음 보인 시각 [GUID] = 시각: 구매가는 산 뒤에 들어온 아이템에만 붙인다
}

local function merge(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            merge(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

--- 저장된 설정을 지금 형식으로 옮긴다. merge 는 빈 값만 채우므로, 기본값이 바뀐 것은 여기서 직접 바꾼다.
--- from = 저장돼 있던 version (처음이면 0).
local function migrate(db, from)
    if from < 3 then
        -- 0.3.0: 파란템을 기본으로 넣고(경매장 매물·가방에서 채우기), 구매 예산은 가진 골드로.
        db.includeBlue = true
        db.fill.blue = true
        db.budgetMode = "gold"
    end
    if from < 4 then
        -- 0.4.0: "파란템 포함" 한 칸이 등급 세 칸(고급·희귀·영웅)으로 바뀌었다. 파랑 칸은 예전 값을 따른다.
        -- 시세 출처 설정(priceSource, freshHours)이 없어졌다.
        if db.includeBlue ~= nil then db.ahQuality.blue = db.includeBlue and true or false end
        db.includeBlue, db.priceSource, db.freshHours = nil, nil, nil
    end
    if from < 5 then
        -- 0.5.0: 분해 큐 창이 없어지고 가방 패널에 합쳐졌다. 그 창의 표시 여부와 위치를 지운다.
        db.deFrame = nil
        if type(db.frames) == "table" then db.frames.queue = nil end
    end
    if from < 6 then
        -- 0.6.7: 가격 기준이 개수(가장 싼 20·50·100개 평균)에서 비율(하위 10%·20%)로 바뀌었다. 최저가는 그대로.
        local old = { avg20 = "p10", avg50 = "p20", avg100 = "p20" }
        if old[db.priceMethod] then db.priceMethod = old[db.priceMethod] end
    end
    if from < 7 then
        -- 0.6.8: 비전 수거기 기대값(수거기 열)을 기본 기준으로. 이익 열 제목을 눌러 꺼 둔 설정도 한 번 다시 켠다.
        db.salvager = true
    end
    if from < 8 then
        -- 0.6.16: 구매 기준의 상한 비율과 최소 이익을 분해 기록으로 다시 정했다(위 DEFAULTS). 바꿔 둔 값도 한 번 새
        -- 기본값으로 맞춘다(그 뒤로는 고른 대로). 한 개 최대 가격(10골드)은 그대로 둔다.
        -- 경매장을 열 때 자동 스캔도 기본 끔으로 바꿨다: 한 번 끈다(켜려면 패널의 칸이나 /df auto on).
        -- 사용법 안내(UI/Guide.lua)는 전부터 쓰던 사람에게도 한 번 뜬다(db.guide 는 merge 가 빈 표로 채운다).
        db.capRatio, db.minProfit = ns.DEFAULTS.capRatio, ns.DEFAULTS.minProfit
        db.autoScan = false
    end
    db.version = ns.DEFAULTS.version
end

--- 캐릭터 저장 데이터를 지금 형식으로 옮긴다. from = 저장돼 있던 version (처음이면 0).
local function migrateChar(char, from)
    if from < 2 then
        -- 0.6.0: 분해한 것은 분해 기록(log)에 쌓고, 세션은 그 기록 중 자기 번호의 것을 센다.
        -- 0.5 세션에 있던 분해 기록(최근 100개)을 분해 기록으로 옮기고, 세션에 번호를 붙인다.
        local s = char.stats
        if type(s) == "table" and s.start then
            local seq = (tonumber(char.sessionSeq) or 0) + 1
            char.sessionSeq = seq
            s.id = seq
            for _, rec in ipairs(type(s.done) == "table" and s.done or {}) do
                if type(rec) == "table" then
                    rec.sid = seq
                    char.log[#char.log + 1] = rec
                end
            end
            s.done, s.de, s.expected, s.mats = nil, nil, nil, nil
        end
    end
    char.version = ns.CHAR_DEFAULTS.version
end

function ns.InitDB()
    if type(DustFlipDB) ~= "table" then DustFlipDB = {} end
    local from = tonumber(DustFlipDB.version) or 0
    merge(DustFlipDB, ns.DEFAULTS)
    migrate(DustFlipDB, from)
    ns.db = DustFlipDB
    if type(DustFlipCharDB) ~= "table" then DustFlipCharDB = {} end
    local charFrom = tonumber(DustFlipCharDB.version) or 0
    merge(DustFlipCharDB, ns.CHAR_DEFAULTS)
    migrateChar(DustFlipCharDB, charFrom)
    ns.char = DustFlipCharDB
end

-- 접속할 때마다 새로 시작하는 값(저장하지 않음).
ns.session = {
    spent = 0,          -- 이번에 경매장을 연 뒤 구매로 쓴 금액(동). 고정 예산은 이 값으로 지킨다
    bought = 0,         -- 같은 기간의 구매 건수
    attempted = {},     -- [auctionID] = { ks, n, ask, total, done }: 버튼으로 구매를 보낸 경매(AH/Buy.lua B.Tried)
    pending = {},       -- [auctionID] = 금액: 응답을 기다리는 구매
}

-- ADDON_LOADED 전에 다른 파일이 ns.db 를 읽어도 터지지 않도록 기본값을 먼저 걸어 둔다.
ns.db = setmetatable({}, { __index = ns.DEFAULTS })
ns.char = setmetatable({}, { __index = ns.CHAR_DEFAULTS })
