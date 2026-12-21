# 同步 core 源码到本目录并运行引擎单元测试（Node >= 22，原生 TS 类型擦除）
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$core = Join-Path $here '..\..\entry\src\main\ets\core'

Copy-Item (Join-Path $core 'Dec.ets') (Join-Path $here 'Dec.ts') -Force
(Get-Content (Join-Path $core 'Functions.ets') -Raw) -replace "'\./Dec'", "'./Dec.ts'" |
  Set-Content (Join-Path $here 'Functions.ts') -Encoding utf8
(Get-Content (Join-Path $core 'CalcEngine.ets') -Raw) -replace "'\./Dec'", "'./Dec.ts'" -replace "'\./Functions'", "'./Functions.ts'" |
  Set-Content (Join-Path $here 'CalcEngine.ts') -Encoding utf8

Push-Location $here
try {
  Write-Host '--- Dec / Functions ---'
  node test.ts
  Write-Host '--- CalcEngine ---'
  node engine_test.ts
} finally {
  Pop-Location
}
