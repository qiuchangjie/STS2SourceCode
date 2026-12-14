param(
    [string] $GodotPath,
    [switch] $VerifyOnly
)

$ErrorActionPreference = 'Stop'
$projectRoot = $PSScriptRoot
$previousWorkloadResolver = $env:MSBuildEnableWorkloadResolver

# 以工程的版本为准，避免升级引擎后仍使用旧版本检查。
[xml] $projectDefinition = Get-Content -LiteralPath (Join-Path $projectRoot 'sts2.csproj') -Raw
$requiredGodotVersionText = ([string] $projectDefinition.Project.Sdk) -replace '^Godot\.NET\.Sdk/', ''
$requiredGodotVersion = [version] $requiredGodotVersionText
$targetFramework = [string] $projectDefinition.Project.PropertyGroup.TargetFramework
if ($targetFramework -notmatch '^net(\d+)\.\d+$') {
    throw "无法识别工程的目标框架：$targetFramework"
}
$requiredDotNetMajor = $Matches[1]

if (-not $GodotPath) {
    $godotCommand = Get-Command 'godot', 'godot-mono' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($godotCommand) {
        $GodotPath = $godotCommand.Source
    } elseif (Test-Path -LiteralPath 'C:\GodotHub') {
        $godotFolderVersionPattern = [regex]::Escape($requiredGodotVersionText)
        if ($requiredGodotVersion.Build -eq 0) {
            $godotFolderVersionPattern = [regex]::Escape("$($requiredGodotVersion.Major).$($requiredGodotVersion.Minor)") + '(?:\.0)?'
        }
        $godotDirectory = Get-ChildItem -LiteralPath 'C:\GodotHub' -Directory |
            Where-Object { $_.Name -match "^$godotFolderVersionPattern(?:_|-)" -and $_.Name -match 'mono' } |
            Select-Object -First 1
        if ($godotDirectory) {
            $GodotPath = Get-ChildItem -LiteralPath $godotDirectory.FullName -Recurse -Filter '*_console.exe' |
                Select-Object -First 1 -ExpandProperty FullName
        }
    }
}

if (-not $GodotPath -or -not (Test-Path -LiteralPath $GodotPath)) {
    throw "未找到 Godot $requiredGodotVersionText .NET 版本。请用 -GodotPath 指定本地 Godot 可执行文件。"
}

# 控制台版本可以让 PowerShell 等待 Godot 完成资源导入和退出。
$consolePath = $GodotPath -replace '(?<!_console)\.exe$', '_console.exe'
if (Test-Path -LiteralPath $consolePath) {
    $GodotPath = $consolePath
}
$godotGuiPath = $GodotPath -replace '_console\.exe$', '.exe'
if (-not (Test-Path -LiteralPath $godotGuiPath)) {
    $godotGuiPath = $GodotPath
}
$godotVersion = & $GodotPath --version
if ($LASTEXITCODE -ne 0 -or $godotVersion -notmatch '^(?<version>\d+\.\d+(?:\.\d+)?)(?=[.\s-]).*mono') {
    throw "本项目需要 Godot $requiredGodotVersionText .NET 版本。"
}
$installedGodotVersionText = $Matches['version']
if (($installedGodotVersionText -split '\.').Count -eq 2) {
    $installedGodotVersionText += '.0'
}
if ([version] $installedGodotVersionText -ne $requiredGodotVersion) {
    throw "本项目需要 Godot $requiredGodotVersionText .NET 版本，当前为 $godotVersion。"
}

Push-Location $projectRoot
try {
    $env:MSBuildEnableWorkloadResolver = 'false'
    Write-Host '正在从项目内的离线包还原依赖……'
    & dotnet restore sts2.csproj --locked-mode --verbosity quiet
    if ($LASTEXITCODE -ne 0) { throw "离线依赖还原失败。请确认 .offline/packages 目录完整，并已安装 .NET $requiredDotNetMajor SDK。" }

    Write-Host '正在构建游戏……'
    & dotnet build sts2.csproj --no-restore --verbosity quiet '-clp:ErrorsOnly;Summary'
    if ($LASTEXITCODE -ne 0) { throw '游戏构建失败。' }

    Write-Host '正在导入本地游戏资源……'
    # Godot 4.8 的 Windows 无头编辑器在本项目导入时会崩溃，使用正常显示驱动完成导入。
    $importProcess = Start-Process -FilePath $godotGuiPath -ArgumentList @('--path', ('"' + $projectRoot + '"'), '--editor', '--import', '--audio-driver', 'Dummy', '--', '--offline') -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput '.offline/import-run.log' -RedirectStandardError '.offline/import-run-errors.log'
    if ($importProcess.ExitCode -ne 0) {
        Get-Content '.offline/import-run-errors.log'
        throw "游戏资源导入失败（退出码 $($importProcess.ExitCode)）。"
    }

    if ($VerifyOnly) {
        & $GodotPath --headless --path $projectRoot res://tests/offline_services_smoke.tscn -- --offline
        if ($LASTEXITCODE -ne 0) { throw '离线服务验证失败。' }
        & $GodotPath --headless --path $projectRoot --script res://tests/spine_smoke.gd -- --offline
        if ($LASTEXITCODE -ne 0) { throw 'Spine 资源验证失败。' }
        & $GodotPath --headless --path $projectRoot res://tests/offline_game_smoke.tscn -- --offline --clientId=9001
        if ($LASTEXITCODE -ne 0) { throw '离线单人游戏验证失败。' }
        Write-Host '离线运行验证通过。'
    } else {
        Write-Host '正在启动离线游戏……'
        $gameProcess = Start-Process -FilePath $godotGuiPath -ArgumentList @('--path', ('"' + $projectRoot + '"'), '--', '--offline') -Wait -PassThru
        if ($gameProcess.ExitCode -ne 0) { throw '游戏进程异常退出。' }
    }
} finally {
    $env:MSBuildEnableWorkloadResolver = $previousWorkloadResolver
    Pop-Location
}
