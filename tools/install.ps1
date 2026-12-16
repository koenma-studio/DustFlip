<#
.SYNOPSIS
  DustFlip 을 WoW 포에버의 AddOns 폴더에 설치(복사)하거나 지운다. CurseForge 에 올리기 전 시험용.

.DESCRIPTION
  설치할 때마다 저장소의 DustFlip 폴더를 통째로 다시 복사한다(이전에 깐 것은 먼저 지운다).
  그래서 코드를 고친 뒤 다시 설치하면 게임 안의 애드온이 저장소와 똑같아진다.
  지울 때는 AddOns\DustFlip 폴더만 지운다. 저장된 설정(WTF)은 -ResetSettings 를 줄 때만 지운다.

.EXAMPLE
  tools\install.cmd                     설치 또는 업데이트
  tools\uninstall.cmd                   삭제(설정은 남김)
  tools\uninstall.cmd -ResetSettings    삭제하고 저장된 설정·큐·금지 목록·세션 기록까지 삭제(게임을 끈 상태에서)
  tools\install.cmd -ResetSettings      설정을 지우고 새로 설치(처음 쓰는 사람 화면 확인용)
  tools\install.cmd -AddOnsPath "E:\Games\World of Warcraft\_forever_\Interface\AddOns"
#>
[CmdletBinding()]
param(
    [switch]$Uninstall,
    [switch]$ResetSettings,
    [string]$AddOnsPath
)

$ErrorActionPreference = 'Stop'
$AddonName = 'DustFlip'
$Source = Join-Path (Split-Path -Parent $PSScriptRoot) $AddonName

function Test-ForeverFolder([string]$dir) {
    $info = Join-Path $dir '.flavor.info'
    if (Test-Path -LiteralPath $info) {
        # 포에버 클라이언트의 제품 코드는 wowf
        return [bool](Get-Content -LiteralPath $info | Where-Object { $_.Trim() -eq 'wowf' })
    }
    return ((Split-Path -Leaf $dir) -eq '_forever_') -and (Test-Path -LiteralPath (Join-Path $dir 'Wow.exe'))
}

function Find-ForeverAddOns {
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
            if (Test-ForeverFolder $flavor.FullName) { return (Join-Path $flavor.FullName 'Interface\AddOns') }
        }
    }
    return $null
}

function Remove-AddonFolder([string]$path) {
    $item = Get-Item -LiteralPath $path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        [IO.Directory]::Delete($path)   # 링크(정션)면 링크만 지운다. 연결된 원본 폴더는 건드리지 않는다
        return
    }
    if (-not (Test-Path -LiteralPath (Join-Path $path "$AddonName.toc"))) {
        throw "$path 에 $AddonName.toc 가 없습니다. 다른 폴더일 수 있어 지우지 않았습니다."
    }
    Remove-Item -LiteralPath $path -Recurse -Force
}

function Remove-SavedSettings([string]$flavorDir) {
    $account = Join-Path $flavorDir 'WTF\Account'
    if (-not (Test-Path -LiteralPath $account)) { Write-Host '저장된 설정이 없습니다.'; return }
    $names = "$AddonName.lua", "$AddonName.lua.bak"
    # 계정 공통: WTF\Account\<계정>\SavedVariables, 캐릭터별: WTF\Account\<계정>\<서버>\<캐릭터>\SavedVariables
    # (와일드카드 경로는 폴더 자체를 돌려주므로 쓰지 않고, 폴더를 하나씩 따라간다)
    $dirs = @()
    foreach ($acc in @(Get-ChildItem -LiteralPath $account -Directory)) {
        $dirs += Join-Path $acc.FullName 'SavedVariables'
        foreach ($realm in @(Get-ChildItem -LiteralPath $acc.FullName -Directory)) {
            foreach ($char in @(Get-ChildItem -LiteralPath $realm.FullName -Directory)) {
                $dirs += Join-Path $char.FullName 'SavedVariables'
            }
        }
    }
    $files = @()
    foreach ($d in $dirs) {
        foreach ($n in $names) {
            $p = Join-Path $d $n
            if (Test-Path -LiteralPath $p -PathType Leaf) { $files += Get-Item -LiteralPath $p -Force }
        }
    }
    if ($files.Count -eq 0) { Write-Host '저장된 DustFlip 설정이 없습니다.'; return }
    foreach ($f in $files) {
        Remove-Item -LiteralPath $f.FullName -Force
        Write-Host ('  지움: ' + $f.FullName.Substring($flavorDir.Length + 1))
    }
    Write-Host ('저장된 설정 파일 {0}개를 지웠습니다.' -f $files.Count)
}

# ---------------------------------------------------------------- 시작
if (-not $AddOnsPath) { $AddOnsPath = Find-ForeverAddOns }
if (-not $AddOnsPath) {
    throw 'WoW 포에버 설치 폴더를 찾지 못했습니다. -AddOnsPath 로 AddOns 폴더를 알려 주세요.'
}
$AddOnsPath = $AddOnsPath.TrimEnd('\')
$FlavorDir = Split-Path -Parent (Split-Path -Parent $AddOnsPath)
if (-not (Test-Path -LiteralPath $FlavorDir)) { throw "게임 폴더가 없습니다: $FlavorDir" }
$Target = Join-Path $AddOnsPath $AddonName
$wowRunning = [bool](Get-Process -Name 'Wow' -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path.StartsWith($FlavorDir, [StringComparison]::OrdinalIgnoreCase) })

Write-Host "게임 폴더: $FlavorDir"

if ($ResetSettings -and $wowRunning) {
    throw '게임이 켜져 있습니다. 게임은 로그아웃할 때 설정을 다시 저장하므로, 게임을 끈 뒤 다시 실행해 주세요.'
}

if ($Uninstall) {
    if (Test-Path -LiteralPath $Target) {
        Remove-AddonFolder $Target
        Write-Host "삭제했습니다: $Target"
    } else {
        Write-Host '설치돼 있지 않습니다.'
    }
    if ($ResetSettings) { Remove-SavedSettings $FlavorDir }
    elseif (-not $wowRunning) { Write-Host '저장된 설정은 남겨 두었습니다. 설정까지 지우려면: tools\uninstall.cmd -ResetSettings' }
    if ($wowRunning) { Write-Host '게임이 켜져 있습니다. 게임을 다시 시작하면 애드온 목록에서 빠집니다.' }
    exit 0
}

$toc = Join-Path $Source "$AddonName.toc"
if (-not (Test-Path -LiteralPath $toc)) { throw "저장소에 애드온이 없습니다: $toc" }
$versionLine = Select-String -LiteralPath $toc -Pattern '^## Version:\s*(.+)$' | Select-Object -First 1
$version = if ($versionLine) { $versionLine.Matches[0].Groups[1].Value.Trim() } else { '?' }

if (-not (Test-Path -LiteralPath $AddOnsPath)) { New-Item -ItemType Directory -Path $AddOnsPath | Out-Null }
$updating = Test-Path -LiteralPath $Target
if ($updating) { Remove-AddonFolder $Target }
if ($ResetSettings) { Remove-SavedSettings $FlavorDir }
Copy-Item -LiteralPath $Source -Destination $AddOnsPath -Recurse -Force

# 복사 확인: 파일마다 내용이 같은지 본다
$files = @(Get-ChildItem -LiteralPath $Source -Recurse -File)
$bad = 0
foreach ($f in $files) {
    $rel = $f.FullName.Substring($Source.Length).TrimStart('\')
    $dst = Join-Path $Target $rel
    if (-not (Test-Path -LiteralPath $dst) -or
        (Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $f.FullName).Hash) {
        Write-Warning "복사가 맞지 않습니다: $rel"
        $bad++
    }
}
if ($bad -gt 0) { throw "파일 $bad 개가 제대로 복사되지 않았습니다." }

Write-Host ('{0} {1} {2}: 파일 {3}개 → {4}' -f $AddonName, $version, $(if ($updating) { '업데이트' } else { '설치' }), $files.Count, $Target)
if (Test-Path -LiteralPath (Join-Path $AddOnsPath 'DisenchantHelper')) {
    Write-Warning '예전 버전(DisenchantHelper)도 설치돼 있습니다. 둘 다 켜지면 경매장 패널이 두 개 뜹니다. AddOns 에서 DisenchantHelper 폴더를 지워 주세요.'
}
if ($wowRunning) {
    if ($updating) {
        Write-Host '게임이 켜져 있습니다. 게임에서 /reload 를 입력하면 바뀐 코드가 적용됩니다(파일을 새로 추가했거나 .toc 가 바뀌었으면 게임 재시작).'
    } else {
        Write-Host '게임이 켜져 있습니다. 처음 설치한 애드온은 게임을 완전히 껐다 켜야 보입니다.'
    }
} else {
    Write-Host '게임을 실행하면 바로 적용됩니다. 캐릭터 선택 화면의 [애드온] 목록에서 DustFlip 이 켜져 있는지 확인하세요.'
}
