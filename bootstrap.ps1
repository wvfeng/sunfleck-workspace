[CmdletBinding(SupportsShouldProcess)]
param([switch]$IncludeOptional)

$ErrorActionPreference = 'Stop'
$repositories = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'repositories.json') -Raw | ConvertFrom-Json
foreach ($repo in $repositories) {
    if ($repo.optional -and !$IncludeOptional) { continue }
    if ($repo.path -notmatch '^[a-z][a-z0-9-]*$') { throw "无效的仓库目录 $($repo.path)" }
    $destination = Join-Path $PSScriptRoot $repo.path
    if (Test-Path -LiteralPath $destination) {
        if (!(Test-Path -LiteralPath (Join-Path $destination '.git'))) {
            throw "目标目录已存在且没有 Git 元数据：$destination"
        }
        Write-Host "已存在 $($repo.path)"
        continue
    }
    if ($PSCmdlet.ShouldProcess($destination, "克隆 $($repo.url)")) {
        & git clone -- $repo.url $destination
        if ($LASTEXITCODE -ne 0) { throw "克隆 $($repo.path) 失败，退出码 $LASTEXITCODE" }
    }
}
