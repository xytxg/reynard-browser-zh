# Reynard Browser ZH · 中文使用说明

> **基于 Firefox Gecko 的 iOS 浏览器。** 本项目基于 [minh-ton/reynard-browser](https://github.com/minh-ton/reynard-browser) 独立维护，保留原作者署名和开源许可。主页、地址栏、标签总览和资料库的使用方法见[客户端改版指南](docs/CLIENT.md)。

**[正式版下载](https://github.com/xytxg/reynard-browser-zh/releases/latest)** · **[更新日志](CHANGELOG.md)** · **[分支差异与维护记录](docs/FORK.md)** · **[English README](README.md)**

Reynard 保留 Gecko、JIT、应用扩展与侧载架构，正式构建最低支持 **iOS 13**，并独立执行 iOS 27 SDK 兼容性编译检查。本分支维护原生界面、搜索和标签管理、网站权限隔离、下载与扩展安装包检查，以及简体中文资源和持续集成测试。

## 选择安装包

| 安装方式 | 文件 | 注意事项 |
| --- | --- | --- |
| 普通 iPhone 或 iPad 侧载 | `Reynard.ipa` | 需要自行签名，安装时保留两个 App 扩展。 |
| 已支持 TrollStore 或 TrollStore Lite 的设备 | `Reynard-TrollStore.tipa` | 包含该环境专用的 JIT 辅助程序。 |
| 越狱设备 | `Reynard-Jailbroken.ipa` | 使用独立编译的 Gecko 和兼容运行库。 |

[正式版下载](https://github.com/xytxg/reynard-browser-zh/releases/latest)提供每个文件对应的 SHA-256 校验文件。[Actions](https://github.com/xytxg/reynard-browser-zh/actions) 中的测试包可能包含尚未发布的改动。构建通过后仍需在目标设备上检查安装、启动和 JIT。

## 上游同步状态

本次同步至 [Reynard 5c10e70](https://github.com/minh-ton/reynard-browser/commit/5c10e7077c0d51a7d9c52acc7da76957d406a655)（2026-12-24，0.26.1 之后），包含先前暂缓的标签栏改版。Gecko 为 Firefox 162.0.2，固定源码提交为 `240969af5975604545e2a230c17bcb3868808f45`。

- 标签栏支持拖放、长按菜单和悬停预览。标签总览保留本分支的查找与筛选入口。
- 首页采用可复用的卡片，支持切换搜索引擎和编辑收藏文件夹。无痕模式只读取已有的常访预览缓存。
- 应用更新仍来自本仓库。保留中文分支的下载校验、配对资源校验和私密会话保护。

具体基线见 `.github/upstream-sync.json`，当前更新见 `CHANGELOG.md`，早期合并记录见
`docs/UPDATE_REPORT_2026-08-28.md`。文档中的“已合并代码”不代表 IPA 已构建成功；
请以对应 GitHub Actions 运行结果和真实产物为准。

## 简体中文

当 iOS 的首选语言为“简体中文”时，Reynard 会自动使用中文；英文资源仍然保留。
主应用、OpenIn 扩展、Reynard Helper 扩展和附加组件界面都包含中文资源。可以运行
`tools/tests/run-static-tests.sh` 检查主界面、附加组件、设置和网页错误页的缺失翻译、源码中的本地化键及格式化占位符；同一脚本还会运行纯 Swift 测试，其中 ZIP 限制测试会按固定版本拉取 ZIPFoundation。

## 签名与扩展

普通版移除了签名信息。可使用 AltStore、SideStore 或兼容的个人开发者签名工具重新签名。TrollStore 版和越狱版保留专用组件的本地签名，适用于对应环境。三种包都没有附带供普通设备直接安装的 Apple 分发证书或描述文件。

安装时必须保留这两个扩展。

- `PlugIns/OpenIn.appex`
- `PlugIns/Reynard Helper.appex`

扩展丢失会导致打开文件、Gecko 进程或其他浏览器能力失效。LiveContainer 受其进程和应用扩展
模型限制，不属于受支持方案；使用分发证书重签也存在 entitlement 和扩展兼容限制。

## 默认浏览器与外部链接

Reynard 已注册 `http`、`https` URL Scheme，并同时处理冷启动和运行中的外部链接。收到链接后会
直接在普通/私密浏览模式当前所选模式中打开网页；`reynard://` 包装链接只允许最终目标为有效的
HTTP/HTTPS 地址，不允许借此打开本地文件或脚本协议。应用内可进入
**设置 → 通用 → 默认浏览器**：iOS 18.3 及以上会直接打开“默认 App”设置，iOS 13–18.2
会打开 Reynard 的应用设置。

能否出现在系统“浏览器 App”列表，最终取决于安装签名中是否真的含有 Apple 管理的
`com.apple.developer.web-browser` 权限：

- 源码的标准 entitlement 已声明该权限，使用获 Apple 批准且包含该权限的 Provisioning Profile
  签名后可供系统识别；申请和要求见 Apple 的
  [默认浏览器准备说明](https://developer.apple.com/documentation/xcode/preparing-your-app-to-be-the-default-browser)与
  [entitlement 参考](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser)。
- 本仓库发布的未签名 IPA 没有任何签名 entitlement；重新签名时必须由签名环境注入获准权限。
- AltStore、SideStore 或普通个人开发证书不能自行创造 Apple 管理权限。此类签名仍可通过分享菜单、
  `reynard://` 或其他明确交付方式打开链接，但 Reynard 不会出现在系统默认浏览器列表中。
- 使用 TrollStore/越狱签名时，可通过 `Reynard.private.entitlements` 保留相应声明；系统是否接受仍取决于
  iOS 版本和安装方式，不能仅靠修改 `Info.plist` 保证。

若设置行显示“需要兼容签名”，表示当前实际安装的 App 签名里没有该权限；这不是界面开关能够绕过的限制。

## 检测和下载更新

进入 **设置 → App 更新 → 检测更新**，Reynard 会请求本仓库公开的 GitHub Releases API，
只识别正式版，草稿和预发行版（例如手动运行产生的 `build-<运行编号>`）一律忽略。更新器只接受
`github.com/xytxg/reynard-browser-zh/releases/download/` 下、名称符合 Reynard 规则的 IPA；下载前
读取 Release 附带的 `.sha256`，下载后同时核对文件大小和 SHA-256，通过后才会打开共享菜单。

普通 iOS App 无权静默安装或覆盖自身，未签名 IPA 也不能直接执行。因此 AltStore、SideStore、
个人证书等安装方式会在校验完成后打开共享菜单，需要手动选择原签名工具重新签名安装。若当前通过
TrollStore 安装，且对应 Release 另附 `.tipa` 及其 `.sha256`，更新器会先下载并校验 `.tipa`，再在共享菜单中交给
TrollStore；不再把未经校验的下载地址直接交给 TrollStore。没有 `.tipa` 时仍会走未签名 IPA 的“校验后分享”。
新更新包保存前会删除旧的更新包。这项限制来自 iOS 代码签名模型，不能通过浏览器代码绕过。

## 在 GitHub Actions 从源码构建

1. 打开本仓库的 **Actions** 页面。
2. 选择 **Build three unsigned IPA variants**。
3. 点击 **Run workflow**。
4. 工作流成功后，在该次运行的 **Artifacts** 分别下载 `Reynard.ipa`、
   `Reynard-TrollStore.tipa` 和 `Reynard-Jailbroken.ipa`。

### 构建与校验

- **Build unsigned IPA from source** 在 PR 和 `main` 推送时检查本地化、Swift 语法、项目配置和自动化测试。手动运行或在同仓库 PR 标题加入 `[build ipa]` 会额外构建普通版和 TrollStore 版，产物保存在 Actions。
- **Build three unsigned IPA variants** 在推送 `sync/**` 或手动运行时构建三个包。它读取 `engine/release.txt`，应用 `patches/`，并复用与源码、补丁和工具链完全匹配的 Gecko 缓存。首次编译可能分多轮完成。普通版和 TrollStore 版共用标准引擎，越狱版使用关闭 jemalloc 的独立引擎。
- 每个包都会检查 ZIP 完整性、arm64 架构、最低系统版本、主程序与扩展构建号、中文资源及对应版本的签名结构。普通版将 `XUL` 改名为 `XUL.dylib` 并更新加载路径，便于工具递归签名。其余两个版本保留 `XUL`，检查各自的 JIT 辅助程序和指定组件的签名加载命令。
- 安装包以 iOS 13.0 为部署目标。`CFBundleVersion` 来自对应工作流的运行编号，跨工作流比较时请同时确认版本号和提交。Xcode 27 独立编译检查采用 iOS 15.0 作为最低目标，验证 iOS 27 SDK 链接结果，不改变上述安装包。
- **Build Nightly** 在主分支没有新提交时跳过打包。正式版由 **Build Release** 发布，可推送 `vX.Y.Z-zh.N` 标签、在 `main` 的提交信息中加入 `[release]` 以读取 `.github/release-tag`，或手动重建已有标签。发布前核对版本号和标签指向，正文读取 `.github/release-notes/<标签>.md`，并附各安装包的 SHA-256。

## 本地源码构建

需要 macOS、Xcode、Python 3、Rust/Cargo、`cbindgen`、支持
`wasm32-wasi` 的 LLVM/Clang 与 LLD（Apple Clang 不包含该目标时可使用 Homebrew LLVM/LLD）、
以及足够的磁盘空间。构建按上游成功配置使用 LLVM/LLD、Rust stable 和 Python 3.12；
Gecko 的 `--enable-bootstrap` 自动选择匹配的 Mozilla/WASI 工具链，不再手工混用 LLVM 版本。
克隆仓库后运行：

```bash
git clone --recursive https://github.com/xytxg/reynard-browser-zh.git
cd reynard-browser-zh
./tools/development/update-gecko.sh
./tools/development/apply-patches.sh
./tools/development/build-deps.sh
./tools/development/build-gecko.sh
./tools/release/build-unsigned-app.sh
version="$(awk -F ' = ' '/^CURRENT_VERSION = / { print $2; exit }' browser/Configuration/Reynard.xcconfig)"
sha="$(git rev-parse --short=7 HEAD)"
./tools/release/create-unsigned-ipa.sh dist/Reynard.app "dist/Reynard-${version}-${sha}-unsigned.ipa"
```

正常的开发签名构建仍可直接在 Xcode 中打开 `browser/Reynard.xcodeproj`，选择 `Reynard`
Scheme。源码构建脚本不会读取或上传 Apple ID、证书、Provisioning Profile 或密码。

## JIT 与安装方式

Gecko 的正常性能依赖当前安装环境允许 JIT。TrollStore 和部分越狱环境可提供更稳定的 JIT；
AltStore、SideStore 或个人证书安装是否能启用 JIT，取决于 iOS 版本、配对服务和当前权限。
“已经安装”不等于“JIT 已启用”，请以应用内 JIT 状态为准。

## 下载与隐私改进

- 按日期清理只删除命中日期范围的已完成下载，不会清空全部记录或删除进行中的任务。
- 服务器文件名会移除路径分隔符、控制字符和双向文本控制符，限制 UTF-8 长度，并验证最终
  路径仍在 Downloads 目录中。
- 下载失败会显示网络、HTTP 响应、空间不足、权限或文件保存错误；普通 URLSession 下载可以重试。
- 普通和 Gecko 捕获下载可在当前进程存活期间暂停/继续；重启后的中断任务标为失败，支持的任务可重试。
- 仅删除已完成记录拥有的文件；清理记录不删除正在下载、暂停的任务或用户手动放入目录的文件。
- 下载确认会显示文件名、来源域名、大小和 MIME 类型；未知大小会明确显示。
- 下载进度界面合并为约 350 毫秒一次刷新，完成和失败仍立即更新。
- favicon 请求会合并同一站点的并发任务、拒绝非 Web URL，并限制压缩图片解码后的最大尺寸。
- 私密标签页、选择状态、导航历史和缩略图不写入会话数据库；升级后会清理旧版遗留的私密
  标签数据。
- “设置 → 主页 → 恢复上次浏览”关闭后会移除已保存的普通标签和导航状态。

## 当前限制

- Gecko 捕获下载使用上游新的暂停/继续接口，不是持久化 Resume Data；应用退出后的 Gecko 下载仍需
  网页重新发起。扩展下载仅在底层提供控制接口时显示暂停操作。
- 当前普通下载仍使用前台 `URLSession`。在没有验证任务重关联、目标路径恢复和 Gecko 捕获
  兼容性前，不会声称支持系统终止后的后台续传。
- GitHub 托管 macOS Runner 冷编译 Gecko（升级 Firefox 或工具链后）单个任务做不完：仅 gkrust 的
  Rust LTO 就要数小时且无法被 sccache 缓存。CI 因此把每种 Gecko 拆成最多 4 段：每段约 5 小时 20 分钟后
  干净停止，把整个对象目录、`~/.mozbuild` 引导工具链和 sccache 打包为 artifact，下一段在相同路径、
  同一 Xcode/Rust/sccache 版本下恢复，并在编译前校验 configure 记录的工具路径（缺失则重新引导），
  再由 make/cargo 接着编译；冷编译通常需要 2–3 段（约 11–17 小时墙钟），每个任务都低于 6 小时。成功的 Gecko 分发文件
  按源码和工具链精确缓存，只改 App 的提交约 30–40 分钟完成。工作流会保留实际日志，不会生成空 IPA。
  若仍超过托管 Runner 限制，建议使用至少 100 GB 可用空间的 self-hosted macOS Runner。
- Gecko 对部分网站权限或 iOS 能力没有可用接口时，Reynard 不会提供无效开关。

## 常见构建失败

- Firefox 标签下载失败：检查 `engine/release.txt` 和上游网络状态。
- 补丁冲突：查看 `dist/logs/apply-patches.log`；CI 会直接失败，不会等待交互输入。
- Gecko 构建超时或磁盘不足：查看 `disk-*.log`，清理 DerivedData/对象缓存或改用 self-hosted Runner。
- Xcode 构建找不到 XUL/GeckoView：确认 `build-gecko.sh` 已成功完成且对象目录没有混用不同 Xcode。
- IPA 校验失败：检查 `Reynard.app/PlugIns`、`Frameworks` 和签名元数据；普通版会拒绝签名残留，专用版会检查对应的辅助程序及签名结构。
