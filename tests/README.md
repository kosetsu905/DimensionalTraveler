# 六轮版验收记录

[六轮版 v0.19.0](https://github.com/kosetsu905/DimensionalTraveler/releases/tag/v0.19.0) · [联机说明与规则裁定](../README.md) · [本次分步提交](#界面改版分步提交) · [六轮规则原始提交](#分步提交)

## 自测结果

Windows x64，Godot 4.6.1，仓库内的 GodotSteam 插件，Steam 测试 App ID 480。本次从 v0.18.0 基线的 19 个场景扩展到 27 个。Windows 发布包从干净的源码目录导入和导出。

| 检查 | 结果 |
| --- | --- |
| 原稿与资源 | 按原稿段落号核对 121 条记录的名称、所属牌堆、份数、选项数和商店原价。核对 25 张角色卡的名称和属性，24 名可选，绵羊仅作临时形态。 |
| 探索 | 自然 43、科技 47、神秘 49 个首层选项都从正式操作入口执行到结算或改选。跨位面同名事件去重后为 46 种、123 个不同选项。 |
| 固定牌序 | [基地事件场景](base_events_test.gd) 共 8,799 项检查，0 失败。两端比分 66 比 4，末轮休整时香氛将蓝眼员工体能恢复到 6。 |
| 随机整局 | 种子 4891–5034 共 144 局，140 局满六轮、4 局由奖杯提前结束。20,711 次决策，43 次发起交易。另跑种子 5035–6034 共 1,000 局，951 局满六轮、49 局由奖杯提前结束，141,181 次决策，261 次发起交易。 |
| 多端对照 | 前 8 局各有 3 或 4 个场景，经真实按钮操作，同一进程内序列化后模拟投递。164,837 项检查通过，包含手中物品、资源、动作、牌堆数量、分数与胜者。另有乱序、重复及过期消息测试。 |
| 同步 | [历史消息测试](history_test.gd) 在两至四端模拟乱序、重复、延迟、漏页和终局补取。抽样共 288,744 字节，最大消息 23,888 字节，独立历史页的内容上限为 16 KiB。未收到确认时重试只扣一次动作。 |
| 回看 | 分支预测机弃置、回溯立方结算、重置 U 盘洗回分布在三轮。清空弃牌堆后仍有三条公开记录。新增 110 多条日志时保留展开项与滚动位置。 |
| 发奖 | 两人都抽到礼物包装盒，依次领取后合并展示。甲先关闭可继续行动，乙处理护身符后回到未关闭奖励。好友物品弃置后仍可查原获得记录。 |
| 界面 | 1152×648、1920×1080、2560×1440、3840×2160、1920×1200、2560×1080 六种尺寸。用 RTX 2070 Super、Vulkan 实际渲染六种尺寸，检查三栏、弹窗、选角与可达性。另用 F11 和 Alt + Enter 切换窗口和全屏，验证邀请面板居中与焦点。 |
| Steam 单账号 | 实际读取好友状态，检查在线优先及离线按钮。创建仅限一人的私密房间，从大厅选角，操作并结束六轮，实际向本账号发送和接收 P2P 快照，核对终局后退出。 |

Windows 导出时排除了 `tests/*`。实际启动 Win64 发布程序，确认 Steam 初始化成功。另使用 Godot 4.6.1 的 `--main-pack` 直接加载导出的 `.pck`，从外部运行 [Steam 单账号脚本](steam_smoke.gd)，验证选角、休息、六轮、计分及私密房间退出。测试工作目录只提供编辑器加载 GodotSteam 所需的扩展配置、调试库与外部脚本。`--packed` 另核对加载了导出的 `project.binary` 和场景重映射，且没有工程源码入口或测试目录。

**仍待跨账号实测。** 单账号回环和多端模拟都不能验证好友电脑上实际收到邀请的体验，也不能覆盖不同网络之间的连接质量。本版没有增加可玩的本地多人模式。

## 重跑测试

安装 Godot 4.6.1，保持 Steam 登录。在工程根目录打开 Windows PowerShell，运行下列命令。默认只执行资源导入和 27 个场景，不建房或发出邀请。日志写入 `.godot/tests`。

```powershell
.\tests\run.ps1
```

使用 `-Godot 'C:\路径\Godot.exe'` 可以指定程序路径。以下命令在默认检查后追加 8 个图形窗口场景、1,000 局和一次单账号 Steam 实测。只有显式指定 `-SteamSelf` 才会创建私密房间。

```powershell
.\tests\run.ps1 -Render -StressGames 1000 -SteamSelf
```

使用 `-Render` 时，Godot 会实际切换一次全屏并恢复窗口。PNG 位于本机 `.godot`，运行日志位于 `.godot/tests/screen-*.log`。图形场景使用测试昵称与固定输入。可直接对照发布页上的[货架](https://github.com/kosetsu905/DimensionalTraveler/releases/download/v0.19.0/shop-station.png)、[奖励](https://github.com/kosetsu905/DimensionalTraveler/releases/download/v0.19.0/giveaway.png)和[回看](https://github.com/kosetsu905/DimensionalTraveler/releases/download/v0.19.0/archive.png)。

首次导入之后，可单独复查某一局。下例只重跑种子 4891，省去多端界面。

```powershell
godot --headless --path . res://tests/matches_test.tscn -- --first=4891 --matches=1 --host-only
```

[整局测试](matches_test.gd) 使用独立的随机数生成器选择合法操作，保留房主的正式洗牌和掷骰。每次回到行动菜单时检查座次、指示物、属性、余额和 178 张实体牌的唯一去向。终局按规则书独立算分，并核对所有并列胜者。随机测试覆盖到的路径有限，关键分支另用固定牌序测试。

## 界面改版分步提交

每行链接到相应测试和提交。游戏使用工程原有字体、系统中文字体、Godot 控件和绘制的纸张底纹。未引入生成式美术或新的外部素材。

| 步骤 | 主要用例 | GitHub |
| --- | --- | --- |
| 01 | [好友行动后保留浏览页、所看对象与阅读位置](reading_test.gd) | [dfc7653](https://github.com/kosetsu905/DimensionalTraveler/commit/dfc7653d3c5c451d6cd3eb956faa221cae548861) |
| 02 | [统一探险手册主题、角色卡与交易控件](layout_test.gd) | [c47feb6](https://github.com/kosetsu905/DimensionalTraveler/commit/c47feb6841aaecee35addf05d4d5ee419b02f38f) |
| 03 | [邀请确认、拒绝、重复回调与全屏切换](invites_test.gd) | [5dcdfc5](https://github.com/kosetsu905/DimensionalTraveler/commit/5dcdfc5caa34520b6fe391b424a82e4ae4b4a438) |
| 04 | [合并人物与物品资料，恢复技能和物品全文](layout_test.gd) | [a93f4a2](https://github.com/kosetsu905/DimensionalTraveler/commit/a93f4a243461148f4203dde11150fcf4f5811aa8) |
| 05 | [七类弃牌与实体副本，显示价格和资源缺口](cards_test.gd) | [022e6e7](https://github.com/kosetsu905/DimensionalTraveler/commit/022e6e7a931a73009c420d2a261db460bab7ea83) |
| 06 | [统一商店，商品下购买、弃置或领取](shop_test.gd) | [f503588](https://github.com/kosetsu905/DimensionalTraveler/commit/f503588b457105b41becf254a9badd92a57ff58d) |
| 07 | [生效卡、选举、关键选票与多来源候选牌](base_full_test.gd) | [71c0626](https://github.com/kosetsu905/DimensionalTraveler/commit/71c0626b083568b751466465fa8d7c9a2f1649c8) |
| 08 | [居中响应、遮罩、收起、恢复与只提交一次](responses_test.gd) | [fe48830](https://github.com/kosetsu905/DimensionalTraveler/commit/fe48830493253302fa04f61ba57d032b7d49d6e3) |
| 09 | [记录重试、选择、骰点和实际变化](myst_test.gd) | [8ee0bfc](https://github.com/kosetsu905/DimensionalTraveler/commit/8ee0bfc7ffe57967ad365294a66717d36650c430) |
| 10 | [按序同步、缺页补取、终局追平与房间版本](history_test.gd) | [66bcf16](https://github.com/kosetsu905/DimensionalTraveler/commit/66bcf162a034e6c35770db7a2aa9bba6f619bc33) |
| 11 | [七类卡的获得、转手、被动、弃置、延迟和终局](effects_test.gd) | [a4ee6c5](https://github.com/kosetsu905/DimensionalTraveler/commit/a4ee6c54cdd2a86f136e52aa00f4a40287eac814) |
| 12 | [常驻摘要与本局回看，三轮跨牌堆追踪](archive_test.gd) | [2ebeb47](https://github.com/kosetsu905/DimensionalTraveler/commit/2ebeb476047f3e399c964a46e4c5e54c913eb944) |
| 13 | [同批合并、个人关闭、好友提示与响应优先](notices_test.gd) | [69f50ff](https://github.com/kosetsu905/DimensionalTraveler/commit/69f50ffe4667352cc586f17f8a696baa99ad0c14) |
| 14 | [过期确认恢复、显卡渲染、整局压力与 Win64 发布](matches_test.gd) | [v0.19.0](https://github.com/kosetsu905/DimensionalTraveler/releases/tag/v0.19.0) |

## 固定牌序实测

蓝眼员工先手，红衣员工前五轮直接结束。表中数值取自两端对照检查。正式对局由房主洗牌。

| 轮次和输入 | 预期 | Godot 实测 |
| --- | --- | --- |
| 第 1 轮不翻牌。蓝眼去自然位面，依次选坠落的陨石 A、海上风暴 A | 体能 3、荒野结晶 1、原石 2 | 3、1、2 |
| 第 2 轮奖金发放。与恐龙相遇 B，返航、充能、去神秘位面，魔典的诱惑 A | 双方通货各 30，蓝眼体能 2、意志 2、原石 3、魔尘 8，动作耗尽 | 各 30，2、2、3、8，剩余 0 主 0 次 |
| 第 3 轮奖金发放。双方直接结束 | 通货各 50 | 各 50 |
| 第 4 轮休闲时光。双方直接结束 | 每人 2 主 4 次 | 均为 2 主 4 次 |
| 第 5 轮放松香氛。蓝眼仍在神秘位面，选魔典的诱惑 A | 体能 2 → 4、意志回满至 4、魔尘 16，倒下自动换人 | 2 → 4、4、16，切换至红衣 |
| 第 6 轮清仓大甩卖。蓝眼休整，红衣购买额外联络器 ζ | 蓝眼体能 6 后跳过行动。红衣支付 7，余额 43。终局 66 比 4 | 6，支付 7，余 43。两端均为蓝眼 66 比红衣 4 |

还覆盖随机牌序、新局重置、乱序与重复消息、换轮时才揭示香氛、全员休整、末位倒下、通讯器和道具返航、检定失败改选、探索弃牌洗回、单项和混合支付、余额不足、补货及三项常驻效果同时显示。

## Steam 多账号复核清单

1. 至少两台电脑登录不同账号，确认大厅右上角的版本号一致。房主检查在线排序，邀请其他玩家。各自尝试忽略、关闭、拒绝后再接受，分别从 Steam 和游戏内确认一次，检查同一邀请不会重复加入。
2. 两人同时选同一角色，核对只有一人选中。全员完成选角才由房主开始。记录各端显示的 d20 降序、角色、通货和初始通讯器。
3. 一人打开商店、付款、使用道具或交易面板，切换全屏，再按 Esc 返回。其余玩家核对资源和动作未被扣除。尝试拒绝一次交易，再接受一次，核对交付和扣费只发生一次。
4. 第 1 轮不翻基地事件，第 2–6 轮开始时各翻 1 张。每次换轮核对在场效果、可见牌堆数量、角色资源与物品。测试奖杯提前结算或打满六轮，各端核对分项、总分与胜者。
5. 甲看商店，乙执行探索或购买。核对甲的页面、阅读位置与已离架提示。甲看记录时，乙触发要求甲回应的事件，检查收起、重开、确认和恢复原页。
6. 甲、乙分别关闭同一次结算。比较两端的实际奖励、弃牌编号和首轮记录。交换房主与客机再测，注明角色、轮次、事件和两端截图。没有遇到的组合单独标明。

## 分步提交

| 步骤 | 验收内容 | GitHub 提交 |
| --- | --- | --- |
| 01 | 邀请只确认一次，拒绝和关闭时不进房 | [f03fa8b](https://github.com/kosetsu905/DimensionalTraveler/commit/f03fa8ba74c366adefc38dae654304f5631e9f5b) |
| 02 | 逐级返回，保留最后一次动作确认 | [a1638e4](https://github.com/kosetsu905/DimensionalTraveler/commit/a1638e4b5a0d1cb2f87293964e4344a516719ba4) |
| 03 | 按窗口比例适配大厅、选角和对局 | [ca4ec78](https://github.com/kosetsu905/DimensionalTraveler/commit/ca4ec78681d8fa8aaf2bd3a9a433bfe80826baeb) |
| 04 | 六轮行动顺序、初始资源和副本编号 | [1b1b1bc](https://github.com/kosetsu905/DimensionalTraveler/commit/1b1b1bcc47a0c4eb2f7171ed4e61b7be4d4ee5ce) |
| 05 | 房主裁定、四人选角、多骰和使用道具 | [ba36cd4](https://github.com/kosetsu905/DimensionalTraveler/commit/ba36cd4f93269d13a9903586c4dc181650d9db0e) · [fbc7d5d](https://github.com/kosetsu905/DimensionalTraveler/commit/fbc7d5deb36e15bd912d9a6a8dae7c79f2e48e71) |
| 06 | 装备、唯一藏品、分项计分和原生资源 | [6d4027d](https://github.com/kosetsu905/DimensionalTraveler/commit/6d4027d8ccbab05b33c903fa68d5078509d5241f) · [3f7a7fb](https://github.com/kosetsu905/DimensionalTraveler/commit/3f7a7fb3fac49049d985b185a8ca5f1e928f9eca) |
| 07 | 双方报价、交易和休整 | [cf5ef0d](https://github.com/kosetsu905/DimensionalTraveler/commit/cf5ef0d81d980798e403a01b445ce7687ee9f9ad) |
| 08 | 指定目标、防护、陷阱和商店弃置 | [86bbccd](https://github.com/kosetsu905/DimensionalTraveler/commit/86bbccd81196a3b7dd18ca36a84e6fca6ea2cb25) |
| 09 | 牌顶、洗回、保留、重置 U 盘与回放 | [b35d628](https://github.com/kosetsu905/DimensionalTraveler/commit/b35d628f276410ab7e4e83792b9a4e1ec7bb6de3) |
| 10 | 宝物、贷款期限、奖杯、倒下替代 | [699aeab](https://github.com/kosetsu905/DimensionalTraveler/commit/699aeab4bf6f51ffc1d1d703262c1b47b56a2e20) |
| 11 | 基地、公共事件、关键选票与货架补货 | [a0bef5a](https://github.com/kosetsu905/DimensionalTraveler/commit/a0bef5a4d73344298aadc4a99963562e065ba611) |
| 12 | 自然位面与森林指示物 | [a5dee45](https://github.com/kosetsu905/DimensionalTraveler/commit/a5dee45d7de6c66992ae66d40d85f03d51df9d89) |
| 13 | 科技位面、秘密集会和双检定 | [c7ec888](https://github.com/kosetsu905/DimensionalTraveler/commit/c7ec88868ed739aaf133626cdde72bb4a9f39df4) |
| 14 | 神秘位面、诅咒藏品和旅人合成 | [ec29d3e](https://github.com/kosetsu905/DimensionalTraveler/commit/ec29d3e5ca2461c31a0fb15557fb844453ae1035) |
| 15 | 经济与恢复技能 | [cac06f4](https://github.com/kosetsu905/DimensionalTraveler/commit/cac06f431531d5e780c2f67c5c1a8759606fa2a2) |
| 16 | 盗宝者等六名角色的牌堆技能 | [1a1084f](https://github.com/kosetsu905/DimensionalTraveler/commit/1a1084f3388029849cbdba89d6c88335c3205755) |
| 17 | 互动角色、镜中人借用和绵羊优先 | [9289115](https://github.com/kosetsu905/DimensionalTraveler/commit/928911570fc62844562e044e445e5ecb32140ea0) |
| 18 | 全量牌堆、原稿对照、整局回归与 Steam 自测 | [97082b7](https://github.com/kosetsu905/DimensionalTraveler/commit/97082b74f5fb6125f3e1b43d87156b27bc2c78e3) · [466bea5](https://github.com/kosetsu905/DimensionalTraveler/commit/466bea51044363a3ae2bcba8924134c968a995f7) · [3295194](https://github.com/kosetsu905/DimensionalTraveler/commit/32951948a52e64047bec30460b017adb6c10aa2a) · [41597e8](https://github.com/kosetsu905/DimensionalTraveler/commit/41597e828558f31866626280faf0c1f2b438cff7) |

[在线好友优先及根目录说明](https://github.com/kosetsu905/DimensionalTraveler/commit/61a51604a1693a02638cf320bc38494a4408f56a) · [从原三人测试版到本版的全部改动](https://github.com/kosetsu905/DimensionalTraveler/compare/1278683...v0.18.0)
