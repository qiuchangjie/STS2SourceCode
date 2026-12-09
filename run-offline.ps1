param(
    [string] $GodotPath,
    [switch] $VerifyOnly
)

$ErrorActionPreference = 'Stop'
$projectRoot = $PSScriptRoot
$previousWorkloadResolver = $env:MSBuildEnableWorkloadResolver

if (-not $GodotPath) {
    $godotCommand = Get-Command 'godot', 'godot-mono' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($godotCommand) {
        $GodotPath = $godotCommand.Source
    } elseif (Test-Path -LiteralPath 'C:\GodotHub\4.7.1_Mono') {
        $GodotPath = Get-ChildItem -LiteralPath 'C:\GodotHub\4.7.1_Mono' -Recurse -Filter '*_console.exe' |
            Select-Object -First 1 -ExpandProperty FullName
    }
}

if (-not $GodotPath -or -not (Test-Path -LiteralPath $GodotPath)) {
    throw '未找到 Godot 4.7.1 .NET 版本。请用 -GodotPath 指定本地 Godot 可执行文件。'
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
if ($LASTEXITCODE -ne 0 -or $godotVersion -notmatch '^4\.7\.1\..*mono') {
    throw '本项目需要 Godot 4.7.1 .NET 版本。'
}

Push-Location $projectRoot
try {
    $env:MSBuildEnableWorkloadResolver = 'false'
    Write-Host '正在从项目内的离线包还原依赖……'
    & dotnet restore sts2.csproj --locked-mode --verbosity quiet
    if ($LASTEXITCODE -ne 0) { throw '离线依赖还原失败。请确认 .offline/packages 目录完整，并已安装 .NET 9 SDK。' }

    Write-Host '正在构建游戏……'
    & dotnet build sts2.csproj --no-restore --verbosity quiet '-clp:ErrorsOnly;Summary'
    if ($LASTEXITCODE -ne 0) { throw '游戏构建失败。' }

    Write-Host '正在导入本地游戏资源……'
    # 当前控制台包装程序可能在导入后等待不退出，直接等待编辑器本体。
    $importProcess = Start-Process -FilePath $godotGuiPath -ArgumentList @('--headless', '--path', ('"' + $projectRoot + '"'), '--editor', '--import', '--quit') -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput '.offline/import-run.log' -RedirectStandardError '.offline/import-run-errors.log'
    if ($importProcess.ExitCode -ne 0) {
        Get-Content '.offline/import-run-errors.log'
        throw '游戏资源导入失败。'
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
