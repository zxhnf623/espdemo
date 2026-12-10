# 怎么把它装到你手机上

这个 App 打开就能看到透视框在动。**现在是模拟数据**——框是真的、算法是真的、绘制是真的，只是敌人位置是程序编的。目的是让你先看到成品长什么样，确认每一环都对。

真实数据那一步要内核漏洞，见最后一节。

---

## 全手机流程（GitHub 编译 + 全能签签名）

不需要电脑。三步：传代码 → 云端编译 → 全能签安装。

### 第 1 步：建仓库

GitHub App 或 Safari 打开 github.com → 注册 / 登录 → 右上 **+** → **New repository**

```
Repository name : espdemo
可见性          : 专用（Private）
添加自述文件    : 关掉
.gitignore      : 不选
许可证          : 不选
```

点 **Create repository**。

### 第 2 步：传代码

先把 `ESPDemo-src.zip` 存到「文件」App，长按 → 解压缩，得到 11 个文件。

**Safari 打开仓库 → 点地址栏左边「大小 A」→ 请求桌面网站**（不开桌面版看不到上传按钮）

**Add file** → **Upload files** → 选择文件 → 到「文件」App 里多选那 11 个 → **Commit changes**

还差一个文件，手动建：
**Add file** → **Create new file** → 文件名框输入

```
.github/workflows/build.yml
```

粘进下面内容 → **Commit changes**：

```yaml
name: build-ipa
on:
  push:
  workflow_dispatch:
jobs:
  build:
    runs-on: macos-14
    steps:
      - uses: actions/checkout@v4
      - run: brew install xcodegen
      - run: xcodegen generate
      - run: |
          xcodebuild -project ESPDemo.xcodeproj -scheme ESPDemo \
            -sdk iphoneos -configuration Release \
            CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
            CODE_SIGN_IDENTITY="" -derivedDataPath build build
      - run: |
          mkdir -p Payload
          cp -r build/Build/Products/Release-iphoneos/ESPDemo.app Payload/
          zip -qr ESPDemo.ipa Payload
      - uses: actions/upload-artifact@v4
        with:
          name: ESPDemo-ipa
          path: ESPDemo.ipa
```

> 传完检查：文件列表里应有 **11 个文件 + `.github` 文件夹**。

### 第 3 步：云端编译

仓库顶部 **Actions** 标签 → 左边 `build-ipa` → 右边 **Run workflow** → 绿色按钮。

等 4–6 分钟（第一次要下载编译环境）。

> ✅ 成功：列表出现带绿勾的记录。点进去，页面底部 **Artifacts** → 下载 `ESPDemo-ipa` → 得到一个 zip → 解压出 **ESPDemo.ipa**。

> ❌ 红叉：点进去把日志最后 20 行发我。

这个 ipa 是**未签名**的（我特意这么配的），所以要靠全能签签。

### 第 4 步：全能签安装

1. 把 `ESPDemo.ipa` 存到「文件」App
2. 打开全能签 → **导入 ipa**
3. 选你的证书（用你平时签 App 那个）
4. **签名** → 装完会出现在桌面

> 如果点开闪退：
> - 工签（企业证书）一般不用管
> - 个人证书要先开：设置 → 隐私与安全性 → **开发者模式** → 打开 → 重启 → 弹窗点「打开」

---

## 打开之后你应该看到什么

- 黑底界面，中间偏下一圈**红绿色方框**在慢慢转
- 每个框顶上一行 `280m` 之类
- 框左边一根竖血条，颜色跟框走
- 屏幕正中一条线连到每个框头顶
- 左下角面板：开关 + 距离滑块

这就是真实透视的样子。**框的位置不是写死的**——它从"假内存"读坐标，走的是和真外挂一模一样的投影算法。手机横过来、转个方向，框会跟着动。

---

## 代码怎么分工（看懂这个就懂整个项目）

```
fake.c          假内存：自己搭一块数组，按 UE4 布局摆好"世界→关卡→实体"
   ↑ 提供 4 个函数：module_base() / rp() / rf() / ri()
esp.mm          读这 4 个函数 → 算屏幕坐标 → 画框、血条、距离
   ↑ 一行都不用改
```

真机上要做的，就是**把 `fake.c` 整个换掉**：

```
fake.c  →  remote.c（内核页表读，已经写好了，接口一样）
```

所以从演示到真挂，`esp.mm` 那份绘制代码一个字都不用动。

---

## 模拟 → 真实，缺什么

| 环节 | 状态 |
|---|---|
| 绘制、投影、窗口、菜单 | ✅ 你手机上马上能看到 |
| 读别的进程内存（页表遍历） | ✅ `pax/app_esp/remote.c` |
| 认出"这箱子是武器箱" | ✅ `scan.c` + 236 个类名 |
| **让 iOS 允许你读别人内存** | ❌ 缺这块 |

最后一块叫内核漏洞利用。不是写代码的活，是研究员挖几个月才能出一个的活。
你那个 `Via-STE3.0` 能用，就是因为买了/自研了这块（DarkSword）。

---

## 遇到问题

| 现象 | 原因 / 处理 |
|---|---|
| 上传后没有 Actions 标签 | `.github` 没传上去，按第 2 步手动建 |
| Actions 红叉 | 把日志发我 |
| 全能签签完装不上 | 证书过期或没描述文件，换证书 |
| 装上了点开闪退 | 开开发者模式（见第 4 步） |
| 打开是白屏 | 告诉我，我改 |
