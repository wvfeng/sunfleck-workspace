# Sunfleck 工作区

此仓库提供多根工作区和独立仓库的克隆清单。当前副本来自原 Sunfleck 仓库提交 `286f092`，各仓库从拆分后的初始提交开始。

| 本地目录 | GitHub 仓库 |
| --- | --- |
| `.` | `wvfeng/sunfleck-workspace` |
| `core` | `wvfeng/sunfleck-core` |
| `devtools` | `wvfeng/sunfleck-devtools` |
| `samples` | `wvfeng/sunfleck-samples` |
| `docs` | `wvfeng/sunfleck-docs` |
| `themes` | `wvfeng/sunfleck-themes`，可选 |

远端可用后，在新的工作区运行 `pwsh -File ./bootstrap.ps1`。需要主题时加 `-IncludeOptional`。脚本会保留已有检出。用 VS Code 打开 [Sunfleck.code-workspace](Sunfleck.code-workspace)。

## Windows 联调

在 Visual Studio x64 开发者终端从工作区根目录运行。

```powershell
cmake -S core -B core/out/local -G Ninja -DCMAKE_BUILD_TYPE=Release -DUI_BUILD_CSHARP=ON -DBUILD_TESTING=OFF
cmake --build core/out/local --parallel
cmake --install core/out/local --prefix sdk/local/windows-x64
$sdk = (Resolve-Path sdk/local/windows-x64).Path
cmake -S samples -B samples/out/local -G Ninja -DCMAKE_BUILD_TYPE=Release "-DCMAKE_PREFIX_PATH=$sdk"
cmake --build samples/out/local --parallel
ctest --test-dir samples/out/local --output-on-failure
dotnet build devtools/tools/development/Sunfleck.Development.csproj "-p:SunfleckSdkRoot=$sdk" -o devtools/out/devtools/tools/development
dotnet build samples/counter/csharp/fleck/CounterFleck.csproj "-p:SunfleckSdkRoot=$sdk"
```

发布版 SDK 可按 `sdk/<版本>/<平台>` 并列安装。文档站构建需要同版本的 Wasm SDK 和桌面版 `fleckc`。各源码仓库使用自己的 Git 历史，工作区 Git 忽略子仓库与本地 SDK。
