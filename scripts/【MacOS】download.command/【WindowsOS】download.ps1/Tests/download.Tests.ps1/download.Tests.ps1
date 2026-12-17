#requires -Version 5.1
# Windows 入口回归。仅在本轮临时目录写入假媒体和插件，传 -Run 执行。
param([switch]$Run)
$ErrorActionPreference = 'Stop'
if (-not $Run) {
    Write-Host '请传 -Run 执行 download 隔离回归。测试不会联网或安装依赖。'
    exit 2
}
$base = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$entry = Join-Path $base '【WindowsOS】download.ps1'
. $entry
# 检查 CMD 及 5.1 脚本编码，避免中文源码在默认代码页损坏。
function Test-JobsLauncher {
    $cmd = [IO.File]::ReadAllBytes((Join-Path $base 'download.cmd'))
    $text = [Text.Encoding]::ASCII.GetString($cmd)
    if (($cmd | Where-Object { $_ -gt 127 }) -or $text -match '(?<!\r)\n' -or
        $text -match '\bpause\b' -or $text -notmatch 'DisableDelayedExpansion' -or $text -notmatch '-File "%jobs_script%" %\*') {
        throw 'CMD 启动或编码约定不符。'
    }
    if (([IO.File]::ReadAllBytes($entry)[0..2] -join ',') -ne '239,187,191') { throw 'PowerShell 缺少 UTF-8 BOM。' }
}
# 将工具调用替换为测试函数，保留生产参数和插件生成流程。
function Resolve-JobsDownloadTool {
    return 'Invoke-JobsFakeDownloader'
}
# 核对严格复用限定和传递给插件的模式，不启动浏览器或外部程序。
function Invoke-JobsFakeDownloader {
    if ($env:JOBS_DOWNLOAD_SCAN -ne $script:ExpectedMode) { throw '扫描模式传递失败。' }
    if (($args -contains '--force-generic-extractor') -ne ($script:ExpectedMode -eq 'tab')) {
        throw '严格复用应强制使用通用解析器，其它模式应保留默认解析器。'
    }
    $work = $env:JOBS_DOWNLOAD_WORK
    $script:LastWork = $work
    $plugins = Join-Path $work 'plugins'
    $files = @(Get-ChildItem -LiteralPath $plugins -File -Recurse -Filter '*.py')
    if ($files.Count -ne 2) { throw '插件数量不正确。' }
    foreach ($file in $files) {
        if ($file.Length -lt 100 -or [IO.File]::ReadAllBytes($file.FullName)[0] -eq 239) { throw '插件缺失或带有 BOM。' }
    }
    if ($script:Marker) { [IO.File]::WriteAllText((Join-Path $Work $script:Marker), '') }
    $script:LASTEXITCODE = $script:FakeCode
}
# 模拟已配置的 API，核实传递的是完整签名网址。
function Invoke-RestMethod {
    param($Body)
    $script:ApiCalls++
    $request = [Text.Encoding]::UTF8.GetString($Body) | ConvertFrom-Json
    if ($request.url -cne $script:Page) { throw '签名地址发生变化。' }
    return @{ status='picker'; picker=@(
        @{ type='video'; url='https://example.invalid/one.mp4' },
        @{ type='video'; url='https://example.invalid/two.mp4' }
    ) }
}
# 为 cobalt 项目生成本地小文件，不发出请求。
function Invoke-WebRequest {
    param($Uri, $OutFile)
    [IO.File]::WriteAllText($OutFile, $Uri)
}
# 验证参数透传、取消、普通失败兜底和不允许兜底的情形。
function Test-JobsRoutes {
    param([string]$Sandbox)
    $script:Page = 'https://example.invalid/page?part=1&token=fixture%2B1'
    $items = @('--backend=auto','--cobalt-api','https://example.invalid/api','--no-browser-scan',
               '-P','中文 (目录)!','--no-cookies-from-browser','-o','%(title)s.%(ext)s',$script:Page)
    $config = Get-JobsOptions $items
    Read-JobsUrl $config
    if ($config.Scan -ne 'off' -or $config.Url -cne $script:Page -or
        ($config.Forward -join '|') -cne ($items[4..9] -join '|')) { throw '参数顺序或内容有误。' }
    $tab = Get-JobsOptions ($items + '--current-tab')
    $alias = Get-JobsOptions ($items + '--browser-login')
    $fresh = Get-JobsOptions ($items + '--new-browser-login')
    $prior = $env:JOBS_DOWNLOAD_SCAN
    try {
        $env:JOBS_DOWNLOAD_SCAN = 'login'
        $old = Get-JobsOptions @('--yt-dlp', $script:Page)
    } finally {
        [Environment]::SetEnvironmentVariable('JOBS_DOWNLOAD_SCAN', $prior)
    }
    if ($tab.Scan -ne 'tab' -or $alias.Scan -ne 'tab' -or $old.Scan -ne 'tab' -or $fresh.Scan -ne 'fresh') {
        throw '旧登录参数必须复用标签，只有显式新窗口模式使用 fresh。'
    }
    foreach ($choice in @('--current-tab','--browser-login','--new-browser-login')) {
        try {
            [void](Get-JobsOptions @('--cobalt', $choice, $script:Page))
            throw '不能显式转交登录模式给 cobalt。'
        } catch [ArgumentException] { }
    }
    $auto = Get-JobsOptions $items
    $auto.Scan = 'auto'
    $multiple = Get-JobsOptions ($items + @('--referer','https://example.invalid/origin'))
    Read-JobsUrl $multiple
    if ($multiple.Url) { throw '多个 HTTP 参数时不应推测原始网址。' }
    $script:ApiCalls = 0
    foreach ($case in @(
        @{ Code=0 }, @{ Code=130 }, @{ Code=1; Marker='grouped' }, @{ Code=1; Marker='login-required' },
        @{ Code=1; Marker='current-tab'; Route=$auto }, @{ Code=1; Route=$tab }, @{ Code=1; Route=$alias },
        @{ Code=1; Route=$fresh }, @{ Code=1; Fallback=$true }
    )) {
        $script:FakeCode = $case.Code
        $script:Marker = $case.Marker
        $route = if ($case.Route) { $case.Route } else { $config }
        Read-JobsUrl $route
        $script:ExpectedMode = $route.Scan
        Invoke-JobsDownload $route
        if ([IO.Directory]::Exists($script:LastWork)) { throw '暂存目录残留。' }
        if (-not $case.Fallback -and ($script:ApiCalls -or $script:DownloadCode -ne $case.Code)) {
            throw '不应调用 API 或更改失败状态。'
        }
    }
    $dirs = @(Get-ChildItem -LiteralPath $Sandbox -Directory -Force)
    $files = @(Get-ChildItem -LiteralPath $Sandbox -File -Recurse -Force)
    if ($script:ApiCalls -ne 1 -or $script:DownloadCode -ne 0 -or $dirs.Count -ne 1 -or $files.Count -ne 2) {
        throw '普通失败未按预期执行一次 cobalt 兜底。'
    }
    foreach ($file in $files) {
        if ($file.DirectoryName -ne $dirs[0].FullName -or $file.Extension -ne '.mp4') { throw '同页媒体散落。' }
    }
}
# 用单行输入和下载替身覆盖续下控制流，不读取真实控制台。
function Test-JobsContinuousDownload {
    $first = 'https://example.invalid/first'
    $second = 'https://example.invalid/中文?sig=abc%2B%3D&raw=$(literal)'
    $arguments = @('--current-tab','--backend','yt-dlp','--ignore-config','-P','测试 目录',$first,'--retries','0')
    $config = Get-JobsOptions $arguments
    Read-JobsUrl $config
    $index = Get-JobsRepeatIndex $config
    if ($index -ne 3) { throw '未找到唯一网址。' }
    foreach ($extra in @('-aFILE','--batch-file=FILE','--load-info-json','--version','-s','--simulate','--skip-download',
                        '-F','--list-formats','--list-subs','-g','--get-url','-j','-J','--dump-json','--dump-single-json',
                        '--print','-O','--update','-U','--add-header=x','--add-headers','--username','-u','--password',
                        '-p','--video-password','--proxy','--exec','-', $second)) {
        $once = Get-JobsOptions ($arguments + $extra)
        Read-JobsUrl $once
        if ((Get-JobsRepeatIndex $once) -ne -1) { throw "该参数应保持单轮 $extra" }
    }
    # 只改变下一轮的目标网址，不重新解释参数。
    function Invoke-JobsDownload {
        param($Options)
        $seen.Add($Options.Url)
        if ($Options.Scan -ne 'tab' -or $Options.Backend -ne 'yt-dlp' -or
            ($Options.Forward -join '|') -cne "--ignore-config|-P|测试 目录|$($Options.Url)|--retries|0") {
            throw [OperationCanceledException]::new('原参数未保留或旧网址被重复执行。')
        }
        $script:DownloadCode = $codes.Dequeue()
    }
    # 输入队列为空时模拟 EOF，也可模拟用户主动中止。
    function Read-JobsDownloadLine {
        param($Prompt)
        if ($prompts.Count -gt 30) { throw '模拟输入已结束，不能继续重问。' }
        $prompts.Add($Prompt)
        if ($lines.Count) { return $lines.Dequeue() }
    }
    $seen = [Collections.Generic.List[string]]::new()
    $prompts = [Collections.Generic.List[string]]::new()
    $lines = [Collections.Queue]::new()
    $codes = [Collections.Queue]::new()
    foreach ($line in @('', '', '   ', 'bad', "  $first  ")) { $lines.Enqueue($line) }
    $initial = Get-JobsOptions @('--yt-dlp')
    Read-JobsUrl $initial
    if ($prompts.Count -ne 5 -or $initial.Url -cne $first) { throw '首次网址为空或无效时应继续等待。' }
    $prompts.Clear()
    foreach ($line in @('', '', '   ', 'y', '--cobalt', 'https:///broken', 'https://a https://b', "  $second  ", '', ' ')) {
        $lines.Enqueue($line)
    }
    $codes.Enqueue(7)
    $codes.Enqueue(0)
    Invoke-JobsDownloadSession $config $index
    if (($seen -join '|') -cne "$first|$second" -or $script:DownloadCode -ne 0 -or $prompts.Count -ne 11) {
        throw '失败后重问、续下或成功退出异常。'
    }
    if ($prompts[0] -cne '是否继续下载？粘贴下一个 URL 后回车，按 Ctrl+C 退出：') { throw '续下提示不符。' }
    foreach ($code in 7,129,130,143) {
        $prompts.Clear()
        $codes.Enqueue($code)
        Invoke-JobsDownloadSession $config $index
        if ($script:DownloadCode -ne $code -or $prompts.Count -ne [int]($code -eq 7)) { throw "中止或 EOF 处理异常 $code" }
    }
    $prompts.Clear()
    $codes.Enqueue(0)
    Start-JobsDownload $arguments
    if ($prompts.Count -or $codes.Count) { throw '直接点加载调用不应追问。' }
}
$root = Join-Path ([IO.Path]::GetTempPath()) ('download 测试 (独立)!-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
Push-Location -LiteralPath $root
try {
    Test-JobsLauncher
    Test-JobsRoutes $root
    Test-JobsContinuousDownload
    Write-Host 'download Windows 包装层隔离回归通过。'
} finally {
    Pop-Location
    [IO.Directory]::Delete($root, $true)
}
