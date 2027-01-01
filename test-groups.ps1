[CmdletBinding()]
param(
    [ValidateSet('Dock','DockWindow','DockGpu','FleckLiterals','NativeBindings','Drawing','DataGrid','Input','InputDesktop','P0','P1','P1Desktop','P2','P2Desktop','Bindings','Components','Commands','Trim','Aot','Rename','Language','EditorRename','WslcRename')]
    [string[]] $Group,
    [ValidateSet('Debug','Release')] [string] $Configuration = 'Debug',
    [string] $SdkRoot,
    [string] $BuildDir,
    [string] $WslcRoot = '../WslcDesktop',
    [string] $CompileCommands,
    [ValidateRange(1,100)] [int] $Repeat = 1,
    [switch] $List
)
$ErrorActionPreference = 'Stop'
$native = [ordered]@{
    Dock = 'dock|dock_theme'
    DockWindow = 'win32_dock|win32_dock_angle|win32_dock_gpu|x11_dock|x11_dock_gpu'
    DockGpu = 'win32_dock_gpu|x11_dock_gpu'
    Input = 'keyboard|text_selection|grid_commit|window_closing|hosted_text|multi_window|property_bindings|visual_state'
    InputDesktop = 'keyboard_desktop|window_closing_desktop|native_editing|win32_tree'
    P1 = 'decimal_bindings_c|decimal_bindings_cpp|decimal_view|decimal_component|editable_choice|window_state|virtual_navigation|text_converter|numeric_box|date_picker|text_editing|control_templates|item_types|modal_window|regional_settings|reverse_binding|collection_groups'
    P1Desktop = 'modal_window_desktop|window_state_desktop|keyboard_desktop|window_closing_desktop|win32_multi_window|native_editing'
    P2 = 'accessible_grid|accessible_text|document|document_pages|document_print|date_picker|pointer_capture|drag_feedback|keyboard|text_selection|hosted_text|editable_choice|virtual_navigation'
    P2Desktop = 'windows_accessibility_patterns|windows_accessibility|pointer_capture_desktop|win32_drop|keyboard_desktop|native_editing|win32_multi_window'
    FleckLiterals = 'fleck_literals|value_literals|fleck_validation|fleck_compiled_resource|fleck_components|fleck_binary_bindings|fleck_binary_selector|property_system|property_bindings|observable_collection|development_metadata'
    Drawing = 'drawing_context|adorner_layer|native_control_host|visual_layout|hosted_runtime'
    DataGrid = 'grid_commit|grid_editors|grid_frozen|grid_selection|grid_row_commit|virtual_navigation'
    NativeBindings = 'observable_collection|mvvm_contracts|scoped_bindings|scoped_binding_sources|property_bindings|property_system|extended_properties|routed_events|node_children|binding_group_c|binding_group_cpp|priority_binding_c|priority_binding_cpp|decimal|decimal_bindings_c|decimal_bindings_cpp'
}
$managed = [ordered]@{ Bindings='--property-bindings'; Components='--components'; Commands='--async-commands' }
if ($List -or !$Group) {
    $native; $managed
    'P0           NativeBindings、Drawing、DataGrid、安装版 SDK 的 C# Consumer、Bindings、Components、Commands'
    'Trim / Aot   Toolkit Release win-x64 发布、IL 警告和真实运行'
    'Rename       Roslyn、Toolkit 和 libclang 重命名'
    'Language     语言服务器集成'
    'EditorRename VS Code 扩展打包、重命名预览与未保存头文件'
    'WslcRename   WslcDesktop 真实工程只读预览，可用 -CompileCommands 指定编译数据库'
    return
}
function Invoke-Checked([string]$Tool, [string[]]$Arguments) {
    & $Tool @Arguments
    if ($LASTEXITCODE) { throw "$Tool 失败，退出码 $LASTEXITCODE" }
}
$previous = @{}
foreach ($key in 'SunfleckSdkRoot','SunfleckTestFont','SUNFLECK_TOOLKIT','SUNFLECK_REQUIRE_MSBUILD') {
    $previous[$key] = [Environment]::GetEnvironmentVariable($key)
}
Push-Location $PSScriptRoot
try {
    if (!$BuildDir) { $BuildDir = if ($Configuration -eq 'Debug') { 'core/out/dscope' } else { 'core/out/relscope' } }
    $suffix = if ($Configuration -eq 'Debug') { '-debug' } else { '' }
    $testDotnet = 'dotnet'
    $testOptions = @()
    $testBin = "devtools/tests/csharp/bin/$Configuration/net10.0"
    if ($Group -contains 'P0') {
        $suite = 'NativeBindings','Drawing','DataGrid','P0','Bindings','Components','Commands'
        $Group = $suite + @($Group | Where-Object { $_ -notin $suite })
    }
    $nativeGroups = @($Group | Where-Object { $native.Contains($_) })
    if ($nativeGroups.Count) {
        $cache = @(Get-Content -LiteralPath "$BuildDir/CMakeCache.txt")
        $command = $cache -match '^CMAKE_CTEST_COMMAND:INTERNAL='
        if (!$command) { throw "在 $BuildDir/CMakeCache.txt 中找不到 CTest，请重新配置构建目录。" }
        $ctest = $command[0].Split('=',2)[1]
        # Dock 的候选用例跨平台，只有当前平台及已启用后端的用例是必需的。
        if ($nativeGroups -contains 'DockWindow' -or $nativeGroups -contains 'DockGpu') {
            $windows = $env:OS -eq 'Windows_NT'
            $gles = $cache -match '^UI_ENABLE_GLES3:BOOL=(ON|TRUE|YES|1)$'
            $d3d = $cache -match '^UI_ENABLE_D3D11:BOOL=(ON|TRUE|YES|1)$'
            $dock = if ($windows) { 'win32_dock' } else { 'x11_dock' }
            $native.DockGpu = "${dock}_gpu"
            $native.DockWindow = $dock
            if ($windows -and $gles) { $native.DockWindow += '|win32_dock_angle' }
            if ($gles -or ($windows -and $d3d)) { $native.DockWindow += '|' + $native.DockGpu }
        }
        # --no-tests=error 只能发现整组为空。运行前逐项检查，避免旧构建目录漏跑部分用例。
        $inventory = Invoke-Checked $ctest @('--test-dir',$BuildDir,'-C',$Configuration,'--show-only=json-v1') | ConvertFrom-Json
        $enabled = foreach ($case in $inventory.tests) {
            if (!($case.properties | Where-Object { $_.name -eq 'DISABLED' -and $_.value })) { $case.name }
        }
        foreach ($name in $nativeGroups) {
            $missing = @($native[$name].Split('|') | Where-Object { $_ -cnotin $enabled })
            if ($missing.Count) { throw "[$name] 缺少或禁用了原生测试 $($missing -join ', ')，请重新配置并构建 $BuildDir。" }
        }
    }
    $testsBuilt = $false
    $languageBuilt = $false
    foreach ($name in $Group) {
        $publish = $name -in 'Trim','Aot'
        $mode = if ($publish) { 'Release win-x64' } else { $Configuration }
        Write-Host "[$name] $mode"
        if ($native.Contains($name)) {
            Invoke-Checked $ctest @('--test-dir',$BuildDir,'-C',$Configuration,'-j','1','--no-tests=error','--output-on-failure','-R',("^(" + $native[$name] + ')$'),'--repeat',"until-fail:$Repeat")
            if ($name -notin 'P1','P2' -or $Group -contains 'P0' -or ($name -eq 'P2' -and $Group -contains 'P1')) { continue }
        }
        $sdk = if ($SdkRoot) { $SdkRoot } elseif ($publish) { 'sdk/local/windows-x64' } else { "sdk/local/windows-x64$suffix" }
        $env:SunfleckSdkRoot = (Resolve-Path $sdk).Path
        if ($publish) {
            $kind = if ($name -eq 'Trim') { 'Trimmed' } else { 'Aot' }
            $out = "core/out/groups-$kind"
            Invoke-Checked dotnet @('publish','samples/toolkit/Services.csproj','-c','Release','-r','win-x64','--self-contained',"-p:Publish$kind=true",'-p:TrimmerSingleWarn=false','-p:ILLinkTreatWarningsAsErrors=true','-p:NuGetAudit=false','--artifacts-path',$out,'-o',"$out/app") | Tee-Object "$out.log"
            if (Select-String 'warning IL\d+|警告 IL\d+' "$out.log" -Quiet) { throw "发现裁剪警告，参见 $out.log" }
            Invoke-Checked "./$out/app/Services.exe" @('--test')
        } elseif ($name -in 'P0','P1','P2') {
            $examples = "$env:SunfleckSdkRoot/share/sunfleck/examples"
            foreach ($file in 'Consumer.csproj','Program.cs','ExtendedPropertyChecks.cs','RoutedEventChecks.cs','NodeChildrenChecks.cs','DrawingChecks.cs','AdornerChecks.cs',
                    'NativeControlChecks.cs','GridCommitChecks.cs','GridEditorChecks.cs','GridFrozenChecks.cs','GridSelectionChecks.cs','GridRowCommitChecks.cs',
                    'TextEditingChecks.cs','ControlTemplateChecks.cs','ItemTypeChecks.cs','ModalWindowChecks.cs',
                    'RegionalSettingsChecks.cs','ReverseBindingChecks.cs','CollectionGroupChecks.cs','DocumentPageChecks.cs',
                    'AccessibleGridChecks.cs','AccessibleTextChecks.cs') {
                if (!(Test-Path -LiteralPath "$examples/$file" -PathType Leaf) -or
                    (Get-FileHash -LiteralPath "$examples/$file").Hash -ne (Get-FileHash -LiteralPath "core/tests/sdk/consumer/$file").Hash) {
                    throw "安装版 SDK 的 $file 缺失或与当前源码不一致，请重新安装 SDK 并检查 -SdkRoot。"
                }
            }
            $runtime = (Select-String '^DOTNET_EXECUTABLE:FILEPATH=' "$BuildDir/CMakeCache.txt").Line
            if ($runtime) { $testDotnet = $runtime.Split('=',2)[1] }
            $out = Join-Path (Resolve-Path -LiteralPath $BuildDir).Path "groups-$($name.ToLowerInvariant())/$Configuration"
            $testOptions = @('--artifacts-path',"$out/artifacts",'--no-incremental',"-p:SunfleckSdkRoot=$env:SunfleckSdkRoot")
            Write-Host "[$name] SDK $env:SunfleckSdkRoot"
            Invoke-Checked $testDotnet (@('build',"$examples/Consumer.csproj",'-c',$Configuration,'-p:NuGetAudit=false','-o',"$out/consumer") + $testOptions)
            Invoke-Checked $testDotnet @("$out/consumer/Consumer.dll")
            Write-Host "[$name] SDK Consumer 通过"
            $testBin = "$out/tests"
            $testOptions += @('-o',$testBin)
        } elseif ($managed.Contains($name)) {
            if (!$testsBuilt) {
                if (!$env:SunfleckTestFont -and (Test-Path docs/site/assets/fonts/NotoSansMono.ttf)) {
                    $env:SunfleckTestFont = (Resolve-Path docs/site/assets/fonts/NotoSansMono.ttf).Path
                }
                if ($IsWindows -and $Group -contains 'Components' -and
                    (!$env:SunfleckTestFont -or !(Test-Path -LiteralPath $env:SunfleckTestFont -PathType Leaf))) {
                    throw 'Components 需要 Noto Sans Mono。请设置 SunfleckTestFont 或按 docs/site/assets/fonts/README.md 准备字体。'
                }
                Invoke-Checked $testDotnet (@('build','devtools/tests/csharp','-c',$Configuration,'-p:NuGetAudit=false') + $testOptions)
                $testsBuilt = $true
            }
            Invoke-Checked $testDotnet @("$testBin/Sunfleck.Tests.dll",$managed[$name])
            Write-Host "[$name] 通过"
        } else {
            if (!$languageBuilt) {
                Invoke-Checked dotnet @('build','devtools/tools/development','-c',$Configuration,'-p:NuGetAudit=false')
                $languageBuilt = $true
            }
            if ($name -eq 'EditorRename') {
                Push-Location devtools/editors/vscode
                try { Invoke-Checked node @('scripts/bundle.js') } finally { Pop-Location }
                $server = "devtools/tools/development/bin/$Configuration/net10.0/Sunfleck.Development.dll"
                ./devtools/tests/development/vscode-symbols.ps1 -Extension devtools/editors/vscode -RenameServer $server
                continue
            }
            $env:SUNFLECK_REQUIRE_MSBUILD = '1'
            $env:SUNFLECK_TOOLKIT = (Resolve-Path samples/toolkit/MainWindow.fleck).Path
            if ($name -eq 'Language') {
                # Roslyn 从示例工程的默认 obj 读取 Toolkit 源生成器，Trim/Aot 的独立输出不能替代此还原。
                Invoke-Checked dotnet @('restore','samples/toolkit/Services.csproj',"-p:Configuration=$Configuration",'-p:NuGetAudit=false')
            }
            $parameters = @('devtools/tests/development/lsp-smoke.js',"devtools/tools/development/bin/$Configuration/net10.0/Sunfleck.Development.dll")
            if ($name -eq 'Rename') { $parameters += '--rename' }
            if ($name -eq 'WslcRename') {
                $parameters += @('--wslc',(Resolve-Path -LiteralPath $WslcRoot).Path)
                if ($CompileCommands) { $parameters += (Resolve-Path -LiteralPath $CompileCommands).Path }
            }
            Invoke-Checked node $parameters
        }
    }
} finally {
    foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key,$previous[$key]) }
    Pop-Location
}
