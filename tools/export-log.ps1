<#
.SYNOPSIS
  DustFlip 분해 기록(게임의 [분해 기록] 창, /df log)을 저장소의 records 폴더에 파일로 내보낸다.

.DESCRIPTION
  게임이 캐릭터마다 저장한 분해 기록(WTF\Account\<계정>\<서버>\<캐릭터>\SavedVariables\DustFlip.lua)을 읽어
  records 폴더에 다음을 쓴다. 개인 기록이라 .gitignore 에 넣어 저장소에는 올리지 않는다.
    README.md             캐릭터별 전체 합계와 날짜별 합계
    2026-12-10.md 처럼     그날 분해한 아이템(날짜마다 파일 하나)
    disenchant-log.json   기록 원본(기록 하나가 한 줄)
  게임 파일은 읽기만 한다. 실행할 때마다 위 파일을 새로 쓴다(게임에서 지운 기록은 여기서도 빠진다).
  게임은 로그아웃하거나 /reload 할 때 기록을 파일에 쓴다. 게임이 켜져 있으면 마지막으로 저장된 데까지만 나온다.

  값은 게임의 [분해 기록] 창(DustFlip\Disenchant\Log.lua)과 같게 센다.
    결과 골드  분해해서 나온 재료의 값(판매 수수료 뺀 값). 분해한 순간의 시세를 지금 가격 기준으로 쓴다.
               v0.6.7 전 기록은 그때 센 값 그대로다.
    이익       결과 골드 - 구매가. 경매장에서 산 아이템(구매가가 있는 것)만 센다.
    추정       v0.6.12 부터 구매 기록 없이 분해한 거래 가능 아이템은 추정 구매가(estCost)로 센다. 게임 창처럼 그 값과
               그것이 섞인 합계 앞에 ~ 를 붙인다(마크다운에서 취소선이 되지 않게 \~ 로 쓴다).
  게임 창과 다른 점 하나: 분해할 때 시세가 없던 재료를 게임 창은 지금 시세로 채우지만, 여기서는 빼고 세고 * 를 붙인다.

.EXAMPLE
  tools\export-log.cmd
  tools\export-log.cmd -GamePath "E:\Games\World of Warcraft\_forever_"
#>
[CmdletBinding()]
param(
    [string]$GamePath,    # WoW 포에버 폴더(…\World of Warcraft\_forever_). 안 주면 install.ps1 과 같은 방법으로 찾는다
    [string]$OutDir       # 내보낼 폴더. 기본은 저장소의 records
)

$ErrorActionPreference = 'Stop'
$Inv = [Globalization.CultureInfo]::InvariantCulture
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Repo = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $Repo 'records' }

$MethodName = @{ min = '최저가'; p10 = '하위 10%'; p20 = '하위 20%' }
$HouseName = @{ faction = '진영 경매장'; neutral = '중립 경매장' }
$Weekdays = '일', '월', '화', '수', '목', '금', '토'

# ---------------------------------------------------------------- 게임 폴더 찾기(tools\install.ps1 과 같은 방법)
function Test-ForeverFolder([string]$dir) {
    $info = Join-Path $dir '.flavor.info'
    if (Test-Path -LiteralPath $info) {
        # 포에버 클라이언트의 제품 코드는 wowf
        return [bool](Get-Content -LiteralPath $info | Where-Object { $_.Trim() -eq 'wowf' })
    }
    return ((Split-Path -Leaf $dir) -eq '_forever_') -and (Test-Path -LiteralPath (Join-Path $dir 'Wow.exe'))
}

function Find-ForeverFolder {
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft',
                     'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
        $p = (Get-ItemProperty -Path $key -Name InstallPath -ErrorAction SilentlyContinue).InstallPath
        if ($p) { $roots.Add($p) }
    }
    foreach ($drive in [IO.DriveInfo]::GetDrives()) {
        if ($drive.DriveType -ne 'Fixed' -or -not $drive.IsReady) { continue }
        foreach ($rel in 'World of Warcraft', 'Blizzard\World of Warcraft', 'Games\World of Warcraft',
                         'Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft') {
            $roots.Add((Join-Path $drive.RootDirectory.FullName $rel))
        }
    }
    foreach ($r in $roots) {
        $root = $r.TrimEnd('\')
        if ((Split-Path -Leaf $root) -like '_*_') { $root = Split-Path -Parent $root }   # _retail_ 같은 하위 폴더를 가리킬 때
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($flavor in Get-ChildItem -LiteralPath $root -Directory -Filter '_*_' -ErrorAction SilentlyContinue) {
            if (Test-ForeverFolder $flavor.FullName) { return $flavor.FullName }
        }
    }
    return $null
}

# ---------------------------------------------------------------- 저장 파일(Lua 표) 읽기
# 게임이 쓰는 모양만 읽는다: 이름 = { ["키"] = 값, [123] = 값, 값, -- [1] }, "문자열", 숫자, true, false.
# 표는 모두 순서 있는 사전으로 읽고 키는 문자열이다. 이름 없는 칸(목록)은 "1", "2", … 가 키가 된다.
# 모르는 글자가 나오면 멈춘다(잘못 읽은 채로 내보내지 않게).
$script:Tok = $null
$script:Pos = 0

function ConvertFrom-LuaString([string]$tok) {
    $s = $tok.Substring(1, $tok.Length - 2)
    if ($s.IndexOf([char]92) -lt 0) { return $s }
    return [regex]::Replace($s, '\\(\d{1,3}|[\s\S])', {
        param($m)
        $c = $m.Groups[1].Value
        if ($c -ceq 'n') { return "`n" }
        if ($c -ceq 't') { return "`t" }
        if ($c -ceq 'r') { return "`r" }
        if ($c -match '^\d+$') { return [string][char][int]$c }
        return $c   # \"  \\  \'  그리고 \ 뒤의 줄바꿈
    })
}

function Read-LuaValue {
    $t = $script:Tok[$script:Pos]
    if ($null -eq $t) { throw '저장 파일이 중간에 끝났습니다.' }
    $script:Pos++
    if ($t -eq '{') { return (Read-LuaTable) }
    if ($t.StartsWith('"')) { return (ConvertFrom-LuaString $t) }
    if ($t -ceq 'true') { return $true }
    if ($t -ceq 'false') { return $false }
    if ($t -ceq 'nil') { return $null }
    if ($t -match '^-?\d+$') { return [long]$t }
    if ($t -match '^-?\d') { return [double]::Parse($t, $Inv) }
    throw "저장 파일에서 읽을 수 없는 값: $t"
}

function Read-LuaTable {
    $tbl = [ordered]@{}
    $n = 0
    while ($true) {
        $t = $script:Tok[$script:Pos]
        if ($null -eq $t) { throw '저장 파일이 중간에 끝났습니다.' }
        if ($t -eq '}') { $script:Pos++; return $tbl }
        if ($t -eq ',' -or $t -eq ';') { $script:Pos++; continue }
        if ($t -eq '[') {
            $script:Pos++
            $key = Read-LuaValue
            if ($script:Tok[$script:Pos] -ne ']' -or $script:Tok[$script:Pos + 1] -ne '=') { throw '저장 파일의 키 모양이 이상합니다.' }
            $script:Pos += 2
            $tbl[[string]$key] = Read-LuaValue
        } elseif ($t -match '^[A-Za-z_]\w*$' -and $script:Tok[$script:Pos + 1] -eq '=') {
            $script:Pos += 2
            $tbl[$t] = Read-LuaValue
        } else {
            $n++
            $tbl[[string]$n] = Read-LuaValue
        }
    }
}

#- 저장 파일 하나 → @{ 변수 이름 = 값 }
function Read-SavedVariables([string]$path) {
    $text = [IO.File]::ReadAllText($path, $Utf8)
    $toks = New-Object System.Collections.Generic.List[string]
    $pattern = '--[^\n]*|"(?:[^"\\]|\\[\s\S])*"|-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?|[A-Za-z_]\w*|\S'
    foreach ($m in [regex]::Matches($text, $pattern)) {
        if (-not $m.Value.StartsWith('--')) { $toks.Add($m.Value) }
    }
    $script:Tok = $toks.ToArray()      # 배열은 끝을 넘겨 읽으면 $null 이다(목록은 예외를 던진다)
    $script:Pos = 0
    $vars = @{}
    while ($script:Pos -lt $script:Tok.Count) {
        $name = $script:Tok[$script:Pos]
        if ($name -notmatch '^[A-Za-z_]\w*$' -or $script:Tok[$script:Pos + 1] -ne '=') { throw "저장 파일 모양이 이상합니다: $path" }
        $script:Pos += 2
        $vars[$name] = Read-LuaValue
    }
    return $vars
}

#- 계정 공통 설정에서 가격 기준과 판매 수수료(어느 경매장에 파는지). 못 읽으면 기본값(Core\Config.lua 와 같게).
function Read-AccountSettings([string]$path) {
    $s = [pscustomobject]@{ Method = 'p10'; SellHouse = 'faction' }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $s }
    try {
        $db = (Read-SavedVariables $path)['DustFlipDB']
    } catch {
        Write-Warning "계정 설정을 읽지 못해 기본값(하위 10%, 진영 경매장)으로 셉니다: $($_.Exception.Message)"
        return $s
    }
    if ($db -is [System.Collections.IDictionary]) {
        $m = [string]$db['priceMethod']
        $old = @{ avg20 = 'p10'; avg50 = 'p20'; avg100 = 'p20' }   # 0.6.6 까지의 이름(Core\Config.lua 의 옮기기와 같게)
        if ($old.ContainsKey($m)) { $m = $old[$m] }
        if ($MethodName.ContainsKey($m)) { $s.Method = $m }
        if ($db['sellHouse'] -eq 'neutral') { $s.SellHouse = 'neutral' }
    }
    return $s
}

# ---------------------------------------------------------------- 재료 이름·판매 수수료(DustFlip\Core\Data.lua)
function Read-AddonData {
    $text = [IO.File]::ReadAllText((Join-Path $Repo 'DustFlip\Core\Data.lua'), $Utf8)
    $groups = @{}    # DUST/ESS/SHARD → { 이름 = id }
    foreach ($m in [regex]::Matches($text, 'local\s+(\w+)\s*=\s*\{([^{}]*)\}')) {
        $ids = @{}
        foreach ($p in [regex]::Matches($m.Groups[2].Value, '(\w+)\s*=\s*(\d+)')) { $ids[$p.Groups[1].Value] = $p.Groups[2].Value }
        $groups[$m.Groups[1].Value] = $ids
    }
    $names, $order = @{}, @{}
    foreach ($m in [regex]::Matches($text, '\{\s*id\s*=\s*(\w+)\.(\w+)\s*,\s*en\s*=\s*"[^"]*"\s*,\s*ko\s*=\s*"([^"]*)"')) {
        $g = $groups[$m.Groups[1].Value]
        if (-not $g -or -not $g[$m.Groups[2].Value]) { continue }
        $id = $g[$m.Groups[2].Value]
        $names[$id] = $m.Groups[3].Value
        $order[$id] = $order.Count
    }
    $cut = @{ faction = 0.05; neutral = 0.15 }
    $c = [regex]::Match($text, 'Data\.CUT\s*=\s*\{\s*faction\s*=\s*([\d.]+)\s*,\s*neutral\s*=\s*([\d.]+)')
    if ($c.Success) {
        $cut.faction = [double]::Parse($c.Groups[1].Value, $Inv)
        $cut.neutral = [double]::Parse($c.Groups[2].Value, $Inv)
    }
    return [pscustomobject]@{ Names = $names; Order = $order; Cut = $cut }
}

# ---------------------------------------------------------------- 값 세기(Disenchant\Log.lua 와 같게)
#- 결과 골드. Value 가 $null 이면 전리품을 못 읽은 기록, Missing 이면 시세가 없던 재료가 있었음.
function Get-RecordValue($rec, [string]$method, [double]$keep) {
    $mats = $rec['mats']
    if ($mats -isnot [System.Collections.IDictionary]) { return [pscustomobject]@{ Value = $null; Missing = $false } }
    $px = $rec['px']
    if ($px -is [System.Collections.IDictionary]) {
        # v0.6.7 부터: 분해한 순간의 시세(가격 기준마다)를 지금 기준으로
        $value = 0.0
        $missing = $false
        foreach ($id in @($mats.Keys)) {
            $s = $px[$id]
            $p = $null
            if ($s -is [System.Collections.IDictionary]) { $p = $s[$method] }
            if ($null -ne $p) { $value += [double]$mats[$id] * [double]$p * $keep } else { $missing = $true }
        }
        return [pscustomobject]@{ Value = [long][Math]::Floor($value); Missing = $missing }
    }
    # v0.6.6 까지: 그때 센 값
    return [pscustomobject]@{ Value = $rec['value']; Missing = [bool]$rec['missing'] }
}

function Get-RecordExpected($rec, [string]$method) {
    $ex = $rec['ex']
    if ($ex -is [System.Collections.IDictionary] -and $null -ne $ex[$method]) { return $ex[$method] }
    return $rec['expected']
}

#- Log.Cost 와 같게: 실제 구매가, 없으면 추정 구매가(estCost, v0.6.12). Est 면 추정.
function Get-RecordCost($rec) {
    if ($null -ne $rec['cost']) { return [pscustomobject]@{ Cost = [long]$rec['cost']; Est = $false } }
    if ($null -ne $rec['estCost']) { return [pscustomobject]@{ Cost = [long]$rec['estCost']; Est = $true } }
    return [pscustomobject]@{ Cost = $null; Est = $false }
}

function New-Sum {
    return [pscustomobject]@{ N = 0; Value = [long]0; Missing = $false; Bought = 0; BoughtValue = [long]0; Cost = [long]0
        Est = 0; EstCost = [long]0; Free = 0; FreeValue = [long]0; Profit = $null }
}

#- Log.AddTo 와 같게. 구매가(추정 구매가 포함)가 있으면(0 이어도) 산 아이템이다.
function Add-ToSum($sum, $rec, $calc) {
    $sum.N++
    $v = [long]0
    if ($null -ne $calc.Value) { $v = [long]$calc.Value }
    $sum.Value += $v
    if ($calc.Missing) { $sum.Missing = $true }
    $c = Get-RecordCost $rec
    if ($null -ne $c.Cost) {
        $sum.Bought++
        $sum.BoughtValue += $v
        $sum.Cost += $c.Cost
        $sum.Profit = $sum.BoughtValue - $sum.Cost
        if ($c.Est) {
            $sum.Est++
            $sum.EstCost += $c.Cost
        }
    } else {
        $sum.Free++
        $sum.FreeValue += $v
    }
}

# ---------------------------------------------------------------- 글자로
#- 동(copper)의 2진수 값 c/10000 이 정확한 c/10000 보다 큰가(1) 작은가(-1) 같은가(0).
function Compare-BinaryGold([long]$c) {
    $bits = [BitConverter]::DoubleToInt64Bits([double]$c / 10000)
    $exp = [int](($bits -shr 52) -band 0x7FF)
    $man = $bits -band 0xFFFFFFFFFFFFF
    if ($exp -gt 0) { $man = $man -bor 0x10000000000000 } else { $exp = 1 }
    $lhs = [decimal]$man * 10000       # (2진수 값 × 10000) × 2^shift
    $rhs = [decimal]$c                 # c × 2^shift
    for ($i = 0; $i -lt 1075 - $exp; $i++) { $rhs *= 2 }
    return $lhs.CompareTo($rhs)
}

#- 게임의 ns.Gold 와 같은 "1.47g". Lua 의 string.format("%.2f")는 c/10000 의 실제 2진수 값을 반올림하므로,
#- 끝 두 자리가 50인 값(0.2950g 처럼 반올림 경계)은 2진수 값이 경계의 위인지 아래인지로 정하고, 딱 경계면 짝수 쪽으로 간다.
#- (Windows PowerShell 의 ToString('F2')는 15자리에서 먼저 반올림해 이런 값이 게임과 0.01g 다르게 나온다.)
function Format-Gold($copper, [switch]$Signed, [switch]$Est) {
    if ($null -eq $copper) { return '-' }
    if ($Est) { return '\~' + (Format-Gold $copper -Signed:$Signed) }    # 추정 구매가(게임의 "~1.20g")
    $c = [long][Math]::Abs([double]$copper)
    $h = [long][Math]::Floor($c / 100)
    $rem = $c % 100
    if ($rem -gt 50) {
        $h++
    } elseif ($rem -eq 50) {
        $cmp = Compare-BinaryGold $c
        if ($cmp -gt 0 -or ($cmp -eq 0 -and ($h % 2) -eq 1)) { $h++ }
    }
    $sign = ''
    if ([double]$copper -lt 0) { $sign = '-' } elseif ($Signed -and [double]$copper -gt 0) { $sign = '+' }
    return '{0}{1}.{2:00}g' -f $sign, [long][Math]::Floor($h / 100), ($h % 100)
}

function Format-Value($calc) {
    if ($null -eq $calc.Value) { return '...' }
    $s = Format-Gold $calc.Value
    if ($calc.Missing) { $s += '\*' }
    return $s
}

function Get-DayLabel($date) {
    return '{0} ({1})' -f $date.ToString('yyyy-MM-dd', $Inv), $Weekdays[[int]$date.DayOfWeek]
}

function Get-ItemName($rec) {
    $name = $null
    if ($rec['link'] -is [string]) {
        $m = [regex]::Match($rec['link'], '\|h\[(.*?)\]\|h')
        if ($m.Success) { $name = $m.Groups[1].Value }
    }
    if (-not $name) {
        if ($null -ne $rec['id']) { $name = "아이템 #$($rec['id'])" } else { $name = '알 수 없는 아이템' }
    }
    return $name.Replace('|', '\|')
}

function Format-Mats($mats) {
    if ($mats -isnot [System.Collections.IDictionary]) { return '-' }
    $ids = @($mats.Keys | Sort-Object { if ($Data.Order.ContainsKey($_)) { $Data.Order[$_] } else { 1000 } }, { [long]$_ })
    $parts = foreach ($id in $ids) {
        $name = $Data.Names[$id]
        if (-not $name) { $name = "#$id" }
        '{0} ×{1}' -f $name, $mats[$id]
    }
    return ($parts -join ', ')
}

#- "241개 · 결과 61.23g · 구매가 50.00g · 순이익 +11.23g · 구매가 없는 아이템 1개 0.10g"
#- 추정 구매가가 섞였으면 구매가·순이익 앞에 \~ 와 "그중 추정 구매가 3개 2.10g".
function Format-SumLine($sum) {
    $line = '{0}개 · 결과 {1}' -f $sum.N, (Format-Value ([pscustomobject]@{ Value = $sum.Value; Missing = $sum.Missing }))
    if ($sum.Bought -gt 0) {
        $est = $sum.Est -gt 0
        $line += ' · 구매가 {0} · 순이익 {1}' -f (Format-Gold $sum.Cost -Est:$est), (Format-Gold $sum.Profit -Signed -Est:$est)
        if ($est) { $line += ' (그중 추정 구매가 {0}개 {1})' -f $sum.Est, (Format-Gold $sum.EstCost) }
    }
    if ($sum.Free -gt 0) { $line += ' · 구매가 없는 아이템 {0}개 {1}' -f $sum.Free, (Format-Gold $sum.FreeValue) }
    return $line
}

# ---------------------------------------------------------------- JSON(기록 원본)
function ConvertTo-JsonString([string]$s) {
    $body = [regex]::Replace($s, '[\\"\x00-\x1f]', {
        param($m)
        if ($m.Value -eq '"') { return '\"' }
        if ($m.Value -eq '\') { return '\\' }
        return ('\u{0:x4}' -f [int][char]$m.Value)
    })
    return '"' + $body + '"'
}

#- 키가 "1", "2", … 차례대로면 목록이다.
function Test-ListKeys([string[]]$keys) {
    if ($keys.Count -eq 0) { return $false }
    for ($i = 0; $i -lt $keys.Count; $i++) { if ($keys[$i] -ne [string]($i + 1)) { return $false } }
    return $true
}

#- 값 하나를 한 줄 JSON 으로. 사전의 키는 이름순(내보낼 때마다 같은 글자가 나오게).
function ConvertTo-JsonText($v) {
    if ($null -eq $v) { return 'null' }
    if ($v -is [bool]) { if ($v) { return 'true' } else { return 'false' } }
    if ($v -is [string]) { return (ConvertTo-JsonString $v) }
    if ($v -is [long] -or $v -is [int]) { return $v.ToString($Inv) }
    if ($v -is [double]) { return $v.ToString('R', $Inv) }
    if ($v -is [System.Collections.IDictionary]) {
        [string[]]$keys = @($v.Keys)
        if (Test-ListKeys $keys) {
            $items = foreach ($k in $keys) { ConvertTo-JsonText $v[$k] }
            return '[' + ($items -join ',') + ']'
        }
        [Array]::Sort($keys, [StringComparer]::Ordinal)
        $items = foreach ($k in $keys) { (ConvertTo-JsonString $k) + ':' + (ConvertTo-JsonText $v[$k]) }
        return '{' + ($items -join ',') + '}'
    }
    throw "JSON 으로 바꿀 수 없는 값: $v"
}

# ---------------------------------------------------------------- 시작
if (-not $GamePath) { $GamePath = Find-ForeverFolder }
if (-not $GamePath) { throw 'WoW 포에버 폴더를 찾지 못했습니다. -GamePath 로 알려 주세요(예: "E:\Games\World of Warcraft\_forever_").' }
$GamePath = $GamePath.TrimEnd('\')
$AccountRoot = Join-Path $GamePath 'WTF\Account'
if (-not (Test-Path -LiteralPath $AccountRoot)) { throw "저장된 게임 데이터가 없습니다: $AccountRoot" }
$wowRunning = [bool](Get-Process -Name 'Wow' -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path.StartsWith($GamePath, [StringComparison]::OrdinalIgnoreCase) })

$Data = Read-AddonData
$now = Get-Date

# 캐릭터마다: WTF\Account\<계정>\<서버>\<캐릭터>\SavedVariables\DustFlip.lua
$chars = New-Object System.Collections.Generic.List[object]
foreach ($acc in @(Get-ChildItem -LiteralPath $AccountRoot -Directory)) {
    $settings = Read-AccountSettings (Join-Path $acc.FullName 'SavedVariables\DustFlip.lua')
    foreach ($realm in @(Get-ChildItem -LiteralPath $acc.FullName -Directory)) {
        if ($realm.Name -eq 'SavedVariables') { continue }
        foreach ($charDir in @(Get-ChildItem -LiteralPath $realm.FullName -Directory)) {
            $sv = Join-Path $charDir.FullName 'SavedVariables\DustFlip.lua'
            if (-not (Test-Path -LiteralPath $sv -PathType Leaf)) { continue }
            $db = (Read-SavedVariables $sv)['DustFlipCharDB']
            if ($db -isnot [System.Collections.IDictionary]) { continue }
            $log = $db['log']
            if ($log -isnot [System.Collections.IDictionary] -or $log.Count -eq 0) { continue }
            $chars.Add([pscustomobject]@{ Name = $charDir.Name; Realm = $realm.Name; Settings = $settings; Log = $log
                Days = $null; Total = $null })
        }
    }
}
# 이름이 같은 캐릭터가 여러 서버에 있으면 서버 폴더 이름을 붙인다
$seen = @{}
foreach ($ch in $chars) { $seen[$ch.Name] = 1 + [int]$seen[$ch.Name] }
foreach ($ch in $chars) {
    if ($seen[$ch.Name] -gt 1) { $ch.Name = $ch.Realm + '/' + $ch.Name }
}
$chars = @($chars | Sort-Object Name)

# 날짜별로 묶는다(최근 날짜부터, 그날 안에서도 최근 기록부터 = 게임 창과 같은 순서)
$allDays = @{}
foreach ($ch in $chars) {
    $keep = 1 - $Data.Cut[$ch.Settings.SellHouse]
    $days = @{}
    $ch.Total = New-Sum
    $keys = @($ch.Log.Keys | Where-Object { $_ -match '^\d+$' } | Sort-Object { [long]$_ } -Descending)
    foreach ($k in $keys) {
        $rec = $ch.Log[$k]
        if ($rec -isnot [System.Collections.IDictionary]) { continue }
        $calc = Get-RecordValue $rec $ch.Settings.Method $keep
        $t = [long]0
        if ($null -ne $rec['t']) { $t = [long]$rec['t'] }
        $time = [DateTimeOffset]::FromUnixTimeSeconds($t).ToLocalTime()
        $day = $time.ToString('yyyy-MM-dd', $Inv)
        if (-not $days.ContainsKey($day)) {
            $days[$day] = [pscustomobject]@{ Day = $day; Date = $time; Sum = (New-Sum)
                Rows = (New-Object System.Collections.Generic.List[object]) }
        }
        $d = $days[$day]
        Add-ToSum $d.Sum $rec $calc
        Add-ToSum $ch.Total $rec $calc
        $d.Rows.Add([pscustomobject]@{ Rec = $rec; Calc = $calc; Time = $time })
        if (-not $allDays.ContainsKey($day)) { $allDays[$day] = $time }
    }
    $ch.Days = @($days.Values | Sort-Object Day -Descending)
}
$dayKeys = @($allDays.Keys | Sort-Object -Descending)

# ---------------------------------------------------------------- 쓰기
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }
function Write-TextFile([string]$name, $lines) {
    [IO.File]::WriteAllText((Join-Path $OutDir $name), (($lines -join "`n") + "`n"), $Utf8)
}

$basis = @($chars | ForEach-Object { $_.Settings } | Sort-Object Method, SellHouse -Unique)
if ($basis.Count -eq 0) { $basis = @([pscustomobject]@{ Method = 'p10'; SellHouse = 'faction' }) }
$basisText = ($basis | ForEach-Object {
    '{0} · 판매 수수료 {1}%({2})' -f $MethodName[$_.Method], [Math]::Round($Data.Cut[$_.SellHouse] * 100, 2), $HouseName[$_.SellHouse]
}) -join ' / '
$anyMissing = [bool]@($chars | Where-Object { $_.Total.Missing }).Count

# README.md: 캐릭터별 전체 합계와 날짜별 합계
$md = New-Object System.Collections.Generic.List[string]
$md.Add('# DustFlip 분해 기록')
$md.Add('')
$md.Add('게임의 [분해 기록] 창(`/df log`)을 옮겨 적은 것입니다. 날짜를 누르면 그날 분해한 아이템이 나옵니다.')
$md.Add('')
$md.Add(('- 내보낸 때: {0} · `tools\export-log.cmd`로 새로 만듭니다(게임 파일은 읽기만 합니다).' -f $now.ToString('yyyy-MM-dd HH:mm', $Inv)))
$md.Add("- 계산 기준: $basisText")
$md.Add('- 결과 골드는 분해해서 나온 재료의 값입니다(판매 수수료를 뺀 값, 분해한 순간의 시세). v0.6.7 전에 분해한 기록은 그때 센 값입니다.')
$md.Add('- 순이익은 경매장에서 산 아이템(구매가가 있는 것)만 셉니다. 직접 얻은 아이템은 "구매가 없는 아이템"으로 따로 적습니다.')
$anyEst = [bool]@($chars | Where-Object { $_.Total.Est -gt 0 }).Count
if ($anyEst) {
    $md.Add('- `~`: 구매 기록 없이 분해한 거래 가능 아이템의 추정 구매가(v0.6.12)와, 그 값이 섞인 구매가·순이익입니다.')
}
if ($anyMissing) { $md.Add('- `*`: 분해할 때 시세가 없던 재료가 있어, 그 재료를 빼고 센 값입니다.') }
$md.Add('- 원본: [disenchant-log.json](disenchant-log.json)(기록 하나가 한 줄)')
if ($chars.Count -eq 0) {
    $md.Add('')
    $md.Add('분해 기록이 없습니다.')
}
foreach ($ch in $chars) {
    $tot = $ch.Total
    $md.Add('')
    $md.Add("## $($ch.Name)")
    $md.Add('')
    $profit = '-'
    $est = $tot.Est -gt 0
    if ($null -ne $tot.Profit) { $profit = Format-Gold $tot.Profit -Signed -Est:$est }
    $md.Add(('전체 {0}개 · 결과 {1} · 구매가 {2} · 순이익 {3}' -f $tot.N,
        (Format-Value ([pscustomobject]@{ Value = $tot.Value; Missing = $tot.Missing })), (Format-Gold $tot.Cost -Est:$est), $profit))
    if ($est) { $md.Add(''); $md.Add(('그중 추정 구매가 {0}개 {1}' -f $tot.Est, (Format-Gold $tot.EstCost))) }
    $md.Add('')
    $md.Add('| 날짜 | 개수 | 결과 골드 | 구매가 | 순이익 | 구매가 없는 아이템 |')
    $md.Add('|---|---:|---:|---:|---:|---:|')
    foreach ($d in $ch.Days) {
        $s = $d.Sum
        $cost, $profit, $free = '-', '-', '-'
        $est = $s.Est -gt 0
        if ($s.Bought -gt 0) { $cost = Format-Gold $s.Cost -Est:$est }
        if ($null -ne $s.Profit) { $profit = Format-Gold $s.Profit -Signed -Est:$est }
        if ($s.Free -gt 0) { $free = '{0}개 · {1}' -f $s.Free, (Format-Gold $s.FreeValue) }
        $md.Add(('| [{0}]({1}.md) | {2} | {3} | {4} | {5} | {6} |' -f (Get-DayLabel $d.Date), $d.Day, $s.N,
            (Format-Value ([pscustomobject]@{ Value = $s.Value; Missing = $s.Missing })), $cost, $profit, $free))
    }
}
Write-TextFile 'README.md' $md

# 날짜마다 파일 하나: 그날 분해한 아이템(캐릭터별, 최근 것부터)
$written = @{}
foreach ($day in $dayKeys) {
    $md = New-Object System.Collections.Generic.List[string]
    $md.Add("# $(Get-DayLabel $allDays[$day]) 분해 기록")
    $md.Add('')
    $md.Add("[← 날짜별 합계](README.md) · 계산 기준: $basisText")
    foreach ($ch in $chars) {
        $d = $ch.Days | Where-Object { $_.Day -eq $day } | Select-Object -First 1
        if (-not $d) { continue }
        $md.Add('')
        $md.Add("## $($ch.Name)")
        $md.Add('')
        $md.Add((Format-SumLine $d.Sum))
        $md.Add('')
        $md.Add('| 시각 | 아이템 | 템렙 | 결과 골드 | 구매가 | 이익 | 기대값 | 나온 재료 |')
        $md.Add('|---|---|---:|---:|---:|---:|---:|---|')
        foreach ($row in $d.Rows) {
            $rec = $row.Rec
            $cost, $profit, $ilvl = '-', '-', '-'
            $c = Get-RecordCost $rec
            if ($null -ne $c.Cost) {
                $cost = Format-Gold $c.Cost -Est:$c.Est
                $profit = ''    # 구매가는 있는데 전리품을 못 읽음(게임 창처럼 비운다)
                if ($null -ne $row.Calc.Value) { $profit = Format-Gold ([long]$row.Calc.Value - $c.Cost) -Signed -Est:$c.Est }
            }
            if ($null -ne $rec['ilvl']) { $ilvl = [string]$rec['ilvl'] }
            $md.Add(('| {0} | {1} | {2} | {3} | {4} | {5} | {6} | {7} |' -f $row.Time.ToString('HH:mm', $Inv),
                (Get-ItemName $rec), $ilvl, (Format-Value $row.Calc), $cost, $profit,
                (Format-Gold (Get-RecordExpected $rec $ch.Settings.Method)), (Format-Mats $rec['mats'])))
        }
    }
    Write-TextFile "$day.md" $md
    $written["$day.md"] = $true
}
# 지난번에 쓴 날짜 파일 가운데 이번에 없는 날짜(게임에서 지운 날짜)는 지운다
foreach ($f in @(Get-ChildItem -LiteralPath $OutDir -File -Filter '*.md')) {
    if ($f.Name -match '^\d{4}-\d{2}-\d{2}\.md$' -and -not $written.ContainsKey($f.Name)) { Remove-Item -LiteralPath $f.FullName }
}

# disenchant-log.json: 기록 원본(게임이 저장한 칸 그대로, 기록 하나가 한 줄)
$json = New-Object System.Collections.Generic.List[string]
$json.Add('{')
$json.Add(('  "exported": {0},' -f (ConvertTo-JsonString $now.ToString('yyyy-MM-dd HH:mm', $Inv))))
$json.Add('  "characters": [')
for ($ci = 0; $ci -lt $chars.Count; $ci++) {
    $ch = $chars[$ci]
    $json.Add('    {')
    $json.Add(('      "name": {0},' -f (ConvertTo-JsonString $ch.Name)))
    $json.Add(('      "priceMethod": {0},' -f (ConvertTo-JsonString $ch.Settings.Method)))
    $json.Add(('      "sellHouse": {0},' -f (ConvertTo-JsonString $ch.Settings.SellHouse)))
    $json.Add('      "log": [')
    $keys = @($ch.Log.Keys | Where-Object { $_ -match '^\d+$' } | Sort-Object { [long]$_ })
    for ($i = 0; $i -lt $keys.Count; $i++) {
        $comma = ','
        if ($i -eq $keys.Count - 1) { $comma = '' }
        $json.Add('        ' + (ConvertTo-JsonText $ch.Log[$keys[$i]]) + $comma)
    }
    $json.Add('      ]')
    $comma = ','
    if ($ci -eq $chars.Count - 1) { $comma = '' }
    $json.Add('    }' + $comma)
}
$json.Add('  ]')
$json.Add('}')
Write-TextFile 'disenchant-log.json' $json

# ---------------------------------------------------------------- 알림
$count = 0
foreach ($ch in $chars) { $count += $ch.Total.N }
if ($count -eq 0) {
    Write-Host "분해 기록이 없습니다. 빈 기록을 썼습니다: $OutDir"
} else {
    Write-Host ('분해 기록 {0}개(캐릭터 {1}명, {2} ~ {3})를 내보냈습니다: {4}' -f $count, $chars.Count,
        $dayKeys[$dayKeys.Count - 1], $dayKeys[0], $OutDir)
    Write-Host ('  README.md(날짜별 합계) · 날짜별 파일 {0}개 · disenchant-log.json(원본)' -f $dayKeys.Count)
}
if ($wowRunning) {
    Write-Host '게임이 켜져 있습니다. 게임은 로그아웃하거나 /reload 할 때 기록을 저장하므로, 그 뒤에 분해한 것은 빠졌을 수 있습니다.'
}
