# Sunfleck 工作区

**[开发路线图](ROADMAP.md)** · 查看当前任务、P0 至 P3 的开发顺序、能力边界和验收标准。

此仓库提供多根工作区和独立仓库的克隆清单。当前副本来自原 Sunfleck 仓库提交 `286f092`，各仓库从拆分后的初始提交开始。

| 本地目录 | GitHub 仓库 |
| --- | --- |
| `.` | `wvfeng/sunfleck-workspace` |
| `core` | `wvfeng/sunfleck-core` |
| `devtools` | `wvfeng/sunfleck-devtools` |
| `samples` | `wvfeng/sunfleck-samples` |
| `docs` | `wvfeng/sunfleck-docs` |
| `themes` | `wvfeng/sunfleck-themes`，可选 |

各仓库独立发布。[Core SDK 1.3.5](https://github.com/wvfeng/sunfleck-core/releases/tag/v1.3.5) 与本工作区 1.3.5 配套。可下载对应平台的 SDK 或按下方步骤从源码安装，再查看[迁移清单](core/docs/sdk-migration.md)、[绑定指南](docs/guides/bindings.md)和[示例索引](samples/README.md)。

| 想试用的功能 | 工作区入口 |
|---|---|
| 表单校验、金额、选择与日期 | [报价单](samples/form_editor)、[分组提交与优先级绑定](samples/toolkit) |
| 键盘、指针、拖放和窗口关闭 | [桌面交互](samples/desktop_interaction)、[窗口互操作](core/docs/window-interop.md) |
| 表格编辑、排序与定位 | [C++ 库存](samples/mvvm-cpp)、[C# 库存](samples/mvvm-csharp) |

在新的工作区运行 `pwsh -File ./bootstrap.ps1`。需要主题时加 `-IncludeOptional`。脚本会保留已有检出。用 VS Code 打开 [Sunfleck.code-workspace](Sunfleck.code-workspace)。

## 版本发布

按 [GitHub Release 正文要求](core/docs/distribution.md#github-release-正文要求)撰写中文更新说明，先将 `.github/release-notes/<完整标签>.md` 提交到对应仓库，再创建并推送标签。发布后逐仓核对 Release 页面，确保正文写明主要变化及其影响，不能只有 `Full Changelog` 链接。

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

## 按改动选择回归组

在工作区根目录用 PowerShell 运行 `./test-groups.ps1 -List`。脚本使用已构建的原生测试和已安装的 SDK。改动原生代码后先构建对应目标，改动 SDK 后先更新本地安装或用 `-SdkRoot` 指向本次安装。托管测试和语言服务器会在各自的组内构建。Windows 的 `Components` 组需要 Noto Sans Mono，按[字体说明](https://github.com/wvfeng/sunfleck-docs/blob/v1.3.5/site/assets/fonts/README.md)准备文件或将 `SunfleckTestFont` 环境变量设为字体路径。

| 改动 | 建议组 |
| --- | --- |
| Fleck 字面量、编译资源与属性映射 | `FleckLiterals` |
| 自定义属性、附加属性、路由事件、动态子节点、自绘、装饰层、原生控件宿主和 DataGrid | `P0`，包含原生、安装版 SDK 和 DevTools 回归 |
| DataGrid 模板编辑、冻结列、单元格选区、行级提交和虚拟导航 | `DataGrid`，原生非交互回归 |
| 节点自绘、装饰层、原生控件宿主、视觉布局和宿主绘制 | `Drawing`，涉及 C# 接口或安装包时运行 `P0` |
| 属性、集合、选择与订阅 | `Bindings`，涉及原生实现时加 `NativeBindings` |
| 按键、焦点、选区、表格提交、关闭确认 | `Input`，桌面交互另跑 `InputDesktop` |
| 文本编辑、控件及项模板、区域设置、模态窗口、反向绑定、集合分组及原 P1 用例 | `P1`，桌面窗口另跑 `P1Desktop` |
| DataGrid 与文本无障碍、文档分页、打印参数、安装版 SDK、日期控件、指针捕获与拖入反馈 | `P2`，Windows UI 自动化、真实窗口与系统投放另跑 `P2Desktop` |
| 组件值转换、命令 | `Components`、`Commands` |
| 反射、生成绑定、验证元数据 | `Bindings,Trim,Aot` |
| 工程引用、生成符号、C++ 引用 | `Rename`，涉及公共索引或协议时加 `Language`。后者会先还原 `samples/toolkit/Services.csproj` 的依赖，供 Roslyn 加载源生成器 |
| VS Code 缓冲区与重命名预览 | `EditorRename`，在隔离配置中运行真实宿主 |
| WslcDesktop 嵌套路径预览 | `WslcRename`，只读检查表单绑定、字段声明和赋值 |
| 停靠布局、主题 | `Dock` |
| 捕获、拖动、浮窗、预览层 | `DockWindow`，排查偶发问题用 `DockGpu` |

### P0 回归

沿用上面的 Windows 联调目录时，先开启原生测试，重新构建并安装当前源码。Windows 上按 `Components` 的要求准备字体。

```powershell
cmake -S core -B core/out/local -G Ninja -DCMAKE_BUILD_TYPE=Release -DUI_BUILD_CSHARP=ON -DBUILD_TESTING=ON
cmake --build core/out/local --parallel
cmake --install core/out/local --prefix sdk/local/windows-x64
./test-groups.ps1 -Group P0 -Configuration Release -BuildDir core/out/local -SdkRoot sdk/local/windows-x64
```

`P0` 依次运行 `NativeBindings`、`Drawing`、`DataGrid`、已安装 SDK 中的 C# `Consumer.csproj`、`Bindings`、`Components` 和 `Commands`。脚本会检查原生用例是否齐全，并对照源码检查安装的 Consumer 入口与 P0 测试源码。托管构建输出位于 `-BuildDir` 下的 `groups-p0/<配置>`，不会写入 SDK。组合指定上述组时，每组只运行一次。

### P1 回归

使用同一次本地构建的原生测试和安装版 SDK。所有原生组在运行前统一检查 CTest 清单，缺少或禁用预期用例时会报告组名和用例名并停止。Dock 窗口组按当前平台和构建启用的渲染后端检查。联合运行 P0、P1 时只执行一次安装版 C# Consumer。P1Desktop 需要交互桌面，覆盖模态窗口输入隔离、键盘、窗口状态和关闭流程。

```powershell
./test-groups.ps1 -Group P0,P1 -Configuration Release -BuildDir core/out/local -SdkRoot sdk/local/windows-x64
./test-groups.ps1 -Group P1Desktop -Configuration Release -BuildDir core/out/local
```

Windows 交互桌面上可另跑原生子窗口集成、装饰层拖动与取消、自绘窗口和 D3D11 像素对照。D3D11 用例要求配置时启用 `UI_ENABLE_D3D11` 并具备可用设备。

```powershell
ctest --test-dir core/out/local -C Release -R '^native_control_host_(desktop|d3d11)$' --no-tests=error --output-on-failure
ctest --test-dir core/out/local -C Release -R '^adorner_layer_desktop$' --no-tests=error --output-on-failure
ctest --test-dir core/out/local -C Release -R '^drawing_context_desktop$' --no-tests=error --output-on-failure
ctest --test-dir core/out/local -C Release -R '^drawing_context_d3d11$' --no-tests=error --output-on-failure
```

### P2 回归

使用本地源码安装的 SDK。单跑 `P2` 时会检查原生用例清单和已安装的 C# Consumer，再编译运行。与 P0、P1 联合运行时共用一次 Consumer。

```powershell
./test-groups.ps1 -Group P2 -Configuration Release -BuildDir core/out/local -SdkRoot sdk/local/windows-x64
./test-groups.ps1 -Group P2Desktop -Configuration Release -BuildDir core/out/local
```

无障碍回归包含 [DataGrid 查询](core/docs/accessible-grid.md)、[文本范围](core/docs/uia-text.md)和 [Windows UI Automation 滚动](core/docs/uia-scroll.md)。`P2Desktop` 从独立进程读取表头、定位虚拟单元格、验证编辑焦点、操作 Unicode 文本范围，并核对文档滚动后的可见文本。若只需运行 Windows 客户端验收，可单独执行以下命令。

```powershell
ctest --test-dir core/out/local -C Release -R '^windows_accessibility(_patterns)?$' --no-tests=error --output-on-failure
```

两个组均不会提交打印作业。要核对实际输出，可按[分页与打印说明](core/docs/document-print.md)手动指定全新的 PDF 路径。桌面组在解锁的 Windows 交互会话中串行执行，包含真实 UI Automation 客户端。

### 其他回归示例

```powershell
./test-groups.ps1 -Group Rename,Language
./test-groups.ps1 -Group Bindings,Components,Commands
./test-groups.ps1 -Group WslcRename -CompileCommands core/out/s5-app-Release/compile_commands.json
./test-groups.ps1 -Group DockGpu -Repeat 6
./test-groups.ps1 -Group Trim,Aot
```

原生组默认用 Debug 的 `core/out/dscope`，Release 用 `core/out/relscope`，可用 `-BuildDir` 另选。CTest 串行运行，`-Repeat` 只用于原生组，首次失败即停。锁屏等造成的 Skipped 单独记录。真实窗口组和其他应用回归请串行运行。重命名组需要 .NET 10、Node.js、CommunityToolkit.Mvvm 8.4.2 和 libclang。裁剪与 AOT 组固定使用 Release win-x64，分别在 `core/out/groups-*` 发布并执行示例，检测到 IL 警告或非零退出码会报错。

发布版 SDK 可按 `sdk/<版本>/<平台>` 并列安装。文档站构建需要同版本的 Wasm SDK 和桌面版 `fleckc`。各源码仓库使用自己的 Git 历史，工作区 Git 忽略子仓库与本地 SDK。
