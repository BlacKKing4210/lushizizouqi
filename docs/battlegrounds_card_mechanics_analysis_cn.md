# 炉石战旗卡牌效果机制拆解 v0.1

日期：2026-06-22  
数据基线：官方 Card Library 主列表 966 条，额外按 `childIds`、`heroPowerId`、`companionId`、`upgradeId` 补齐关联子卡 763 条，共 1729 条战旗相关卡牌记录。  
用途：为原创战旗式自走棋建立“卡牌效果机制语法”和实现风险清单，不复刻名称、文案、美术或具体卡牌。

## 0. 重要边界

本分析收集的是公开卡牌库中的机制结构，而不是复制卡牌文本。随附 CSV 索引只保存官方 ID、名称、类型、酒馆等级、关键词和机制标签，不保存完整效果文本。这样后续可以分析“有哪些机制”，而不是把现有游戏内容搬进项目。

官方卡牌库文本部分存在数值占位缺失的情况，例如部分成长效果会显示成 `+ /+`。因此本轮适合做机制分类和实现拆解，不适合直接做精确数值复刻。精确数值需要在下一轮用实机观察、补丁公告或二级数据库逐条校验。

## 1. 数据收集概览

| 项目 | 数量 |
|---|---|
| official_battlegrounds_cards | 1729 |
| official_main_list_cards | 966 |
| related_child_cards_added | 763 |
| related_child_ids_requested | 781 |
| cards_with_effect_text | 1601 |
| golden_upgrade_cards | 397 |
| heroes | 119 |
| hero_powers | 142 |
| companions | 103 |
| primary_non_golden_non_hero_objects | 759 |
| combat_relevant_primary_objects | 324 |
| economy_shop_primary_objects | 385 |

字段解释：

- `official_main_list_cards`：官方战旗卡牌库列表直接返回的记录。
- `related_child_cards_added`：通过主记录引用的英雄技能、伙伴、金色升级、衍生物等子卡。
- `primary_non_golden_non_hero_objects`：排除英雄壳和金色升级后，用于机制设计参考的主要对象。
- `combat_relevant_primary_objects`：带有战斗、召唤、伤害、关键词、亡语等标签的主要对象。
- `economy_shop_primary_objects`：带有经济、商店、发现、法术、购买/出售/刷新等标签的主要对象。

## 2. 卡牌类型分布

| 类型 | 数量 |
|---|---|
| Minion | 818 |
| Trinket | 218 |
| Timewarp | 158 |
| HeroPower | 142 |
| Hero | 119 |
| Tavern Spell | 118 |
| Anomaly/Rule | 75 |
| Spell | 43 |
| Reward | 38 |

## 3. 酒馆等级分布

| 酒馆等级 | 数量 |
|---|---|
| 1 | 31 |
| 2 | 42 |
| 3 | 137 |
| 4 | 75 |
| 5 | 162 |
| 6 | 42 |
| 7 | 17 |

说明：这里包含普通形态与金色升级形态，后续做原创内容设计时应以“非金色主对象”为主要参考。

## 4. 机制语法总览

战旗卡牌效果可以拆成以下语法：

```text
触发器 Trigger
  + 条件 Condition
  + 目标 Target
  + 行为 Action
  + 数值/次数 Amount
  + 持续时间 Duration
  + 结算区域 Zone
```

例子不是复刻具体卡牌，而是说明设计结构：

- `招募阶段触发 -> 购买/出售/刷新/施放法术 -> 给单位永久成长`
- `战斗阶段触发 -> 开战/攻击/受伤/死亡 -> 召唤、伤害、复制、加关键词`
- `经济触发 -> 回合开始/升级/商店刷新 -> 获得金币、折扣、额外商品`
- `构筑触发 -> 某种族/不同类型/已施放次数 -> 持续扩大收益`

## 5. 触发器体系

| 触发器标签 | 命中数 | 示例卡 |
|---|---|---|
| conditional_counter | 355 | Abyssal Bruiser, Air Revenant, Ancestral Automaton, Banana Slamma, Brazen Buccaneer |
| deathrattle | 206 | Alert Alarmist, Auto Assembler, Barrens Conjurer, Buzzing Vermin, Cadaver Caretaker |
| battlecry | 150 | Aureate Laureate, Barrens Conjurer, Black Chromadrake, Blue Chromadrake, Briarback Drummer |
| passive_aura | 109 | Abyssal Bruiser, Ancestral Automaton, Bronze Chromadrake, Champion of Sargeras, Dustbone Devastator |
| end_of_turn | 96 | Archlich Kel'Thuzad, Bottom Feeder, Brazen Buccaneer, Cataclysmic Harbinger, Cousin Errgl |
| start_of_combat | 94 | Amber Guardian, Choral Mrrrglr, Costume Enthusiast, Diremuck Forager, Fire-forged Evoker |
| start_of_turn | 80 | Accord-o-Tron, Plunder Pal, Golden Forge, Hidden Treasure Vault, Magicfin Relic |
| after_play | 77 | Bream Counter, Darkgaze Elder, Geomagus Roogug, Greymane's Champion, Groundbreaker |
| spellcraft | 58 | Deep Blue Crooner, Deep-Sea Angler, Glowscale, Lava Lurker, Private Chef |
| during_combat | 52 | Banana Slamma, Deathly Striker, Deflect-o-Bot, Diremuck Forager, Expert Aviator |
| avenge | 47 | Bristlebach, Deathly Striker, Dreaming Thornweaver, Drustfallen Butcher, Eternal Tycoon |
| after_buy | 45 | Magicfin Mycologist, Mirror Monster, Stone Age Slab, Cooked Book, Golganneth's Tempest |
| after_cast_spell | 43 | Charging Czarina, Felboar, Fire-forged Evoker, Forsaken Weaver, Nalaa the Redeemer |
| after_sell | 43 | Dark Dazzler, Fire Baller, Gathering Stormer, Jumping Jack, Patient Scout |
| after_refresh | 38 | En-Djinn Blazer, Waveling, Wyvern Outrider, Blood Gem Barrage, Easterly Winds |
| after_summon | 35 | Banana Slamma, Catacomb Crasher, Deflect-o-Bot, Diremuck Forager, Lurking Leviathan |
| combat_damage_taken | 31 | Ashen Corruptor, Hardy Orca, Iridescent Skyblazer, Silky Shimmermoth, Soul Rewinder |
| combat_attack | 25 | Defiant Shipwright, Ring Bearer, Roaring Recruiter, Spacefarer, Wildfire Elemental |

### 5.1 招募阶段触发器

招募阶段触发器是构筑和经济深度的主要来源，包括：

- 回合开始：发金币、生成资源、结算长期成长。
- 回合结束：对场面进行成长、复制、触发重复效果。
- 购买：奖励买入行为，推动特定种族或商店流派。
- 出售：把临时买牌转化成经济或成长。
- 打出：单位或法术进入场面/被使用时触发。
- 施放酒馆法术：当前卡池中很重要的成长计数器。
- 刷新商店：把找牌行为变成可构筑资源。
- 升级酒馆：把贪经济行为和战力补偿挂钩。

### 5.2 战斗阶段触发器

战斗阶段触发器决定自动战斗的复杂度：

- 开战：战斗开始时先结算，适合临时增益、召唤、复制、攻击目标设定。
- 攻击前/攻击后：影响攻击顺序、目标、溅射、额外攻击。
- 受伤/破盾：需要在伤害结算后、死亡检测前后明确时机。
- 死亡/亡语：必须使用队列处理，避免多个死亡同时发生时顺序混乱。
- 复生/召唤：会改变攻击队列和场面空位。
- 复触发：例如“触发两次”“额外一次”，需要事件系统支持倍增器。

## 6. 行为体系

| 行为标签 | 命中数 | 示例卡 |
|---|---|---|
| stat_gain | 621 | Amber Guardian, Ashen Corruptor, Banana Slamma, Black Chromadrake, Blade Collector |
| golden_upgrade | 397 | Brann Bronzebeard, Wrath Weaver, Goldrinn, the Great Wolf, Kangor's Apprentice, Primalfin Lookout |
| shop_modify | 282 | Abyssal Bruiser, Alert Alarmist, Ashen Corruptor, Black Chromadrake, Blue Chromadrake |
| tribe_scaling | 275 | Amber Guardian, Archlich Kel'Thuzad, Banana Slamma, Bile Spitter, Brazen Buccaneer |
| keyword_grant | 252 | Abyssal Bruiser, Accord-o-Tron, Alert Alarmist, Amber Guardian, Annoy-o-Module |
| hand_or_spell | 246 | Abyssal Bruiser, Air Revenant, Alert Alarmist, Balinda Stonehearth, Blue Chromadrake |
| trigger_multiplier | 221 | Balinda Stonehearth, Black Chromadrake, Brann Bronzebeard, Brazen Buccaneer, Drakkari Enchanter |
| generate_to_hand | 170 | Barrens Conjurer, Blue Chromadrake, Briarback Drummer, Bristlemane Scrapsmith, Cataclysmic Harbinger |
| economy_gold | 136 | Accord-o-Tron, Air Revenant, Darkgaze Elder, Dual-Wield Corsair, Feisty Freshwater |
| summon | 122 | Archlich Kel'Thuzad, Auto Assembler, Banana Slamma, Buzzing Vermin, Cadaver Caretaker |
| hero_shell | 118 | A. F. Kay, Al'Akir, Alexstrasza, Ambassador Faelin, Aranna Starseeker |
| hero_power_link | 116 | Galakrond's Greed, Smart Savings, Boon of Light, Sharpen Blades, Stay Frosty |
| copy | 107 | Archlich Kel'Thuzad, Cataclysmic Harbinger, Disguised Graverobber, Flighty Scout, Kangor's Apprentice |
| discover | 104 | Clunker Junker, Hunting Tiger Shark, Imposing Percussionist, Mirror Monster, Patient Scout |
| damage | 103 | Archlich Kel'Thuzad, Ashen Corruptor, Devout Hellcaller, Disguised Graverobber, Eternal Tycoon |
| hero_companion | 103 | Spirit of Air, Vaelastrasz, Sklibb, Demon Hunter, Loyal Henchman, Dagwik Stickytoe |
| tavern_spell | 71 | Abyssal Bruiser, Alert Alarmist, Blue Chromadrake, Cataclysmic Harbinger, Charging Czarina |
| teammate_duos | 62 | Bottom Feeder, Dark Dazzler, Doting Dracthyr, Feisty Freshwater, Friendly Saloonkeeper |

### 6.1 数值成长

数值成长是最大的一类机制。它包括：

- 给单个单位增加攻击/生命。
- 给多个友方单位增加属性。
- 按计数器增长，例如已施放法术、已召唤、已购买、已死亡。
- 动态拥有属性，例如“本局每达成一次条件，拥有更多属性”。
- 战斗临时属性与招募永久属性必须分层。

实现要求：

- 状态来源必须可追踪：基础属性、永久增益、光环、战斗临时、金色倍率。
- 战斗副本和真实阵容必须隔离。
- 光环不要写死进面板值，应动态重算。

### 6.2 召唤与复生

召唤机制影响场面容量、攻击队列和亡语队列。需要定义：

- 满场时召唤失败还是排队。
- 召唤位置：最右、死亡位置、相邻位置或指定位置。
- 召唤物是否拥有战斗临时状态。
- 召唤物是否参与后续攻击。
- 召唤物是否计入伤害。
- 召唤物是否来自共享池。

### 6.3 复制、金色、变形

复制类机制是战旗复杂度高发区：

- 复制基础版本、完整增益版本、还是普通白板版本。
- 复制是否保留关键词、附着物、光环来源。
- 复制出的单位是否可三连。
- 金色化是替换对象、生成对象，还是赋予状态。
- 战斗中复制是否战后清除。

### 6.4 伤害、攻击和移除

这类机制直接改变战斗结算：

- 指定攻击目标。
- 随机伤害。
- 对最低/最高生命目标造成伤害。
- 立即攻击。
- 消灭或剧毒/烈毒式击杀。
- 溅射或相邻伤害。

实现要求：

- 伤害、破盾、死亡检测、亡语入队必须拆开。
- 同时死亡必须先收集，再按规则出队。
- 动画只播放模拟结果，不能反向决定结算。

### 6.5 经济与商店

经济/商店机制虽然不全是战斗效果，但会决定卡牌体系：

- 获得金币。
- 降低刷新、购买、升级或法术费用。
- 发现单位或法术。
- 额外刷新、冻结收益、商店商品加成。
- 从酒馆拿牌、生成酒馆法术、改变商店等级。

实现要求：

- 经济变动要进入招募阶段事务系统。
- 商店生成和共享池扣除要有单独服务。
- 发现池是否消耗共享池必须明确。

## 7. 目标、区域与持续时间

### 7.1 目标选择器

| 目标标签 | 命中数 | 示例卡 |
|---|---|---|
| self | 401 | Abyssal Bruiser, Ancestral Automaton, Archlich Kel'Thuzad, Ashen Corruptor, Aureate Laureate |
| all | 301 | Abyssal Bruiser, Ancestral Automaton, Bottom Feeder, Brazen Buccaneer, Bristlebach |
| tavern | 274 | Abyssal Bruiser, Alert Alarmist, Ashen Corruptor, Black Chromadrake, Blue Chromadrake |
| friendly | 260 | Amber Guardian, Balinda Stonehearth, Bile Spitter, Bristlemane Scrapsmith, Bronze Chromadrake |
| random | 195 | Barrens Conjurer, Bigwig Bandit, Blue Chromadrake, Bottom Feeder, Coldlight Diver |
| left_right | 193 | Air Revenant, Archlich Kel'Thuzad, Brazen Buccaneer, Darkgaze Elder, Dual-Wield Corsair |
| highest_lowest | 98 | Brazen Buccaneer, Costume Enthusiast, Diremuck Forager, Expert Aviator, Flaming Enforcer |
| hand | 75 | Bream Counter, Choral Mrrrglr, Costume Enthusiast, Deathly Striker, Diremuck Forager |
| teammate | 38 | Bottom Feeder, Dark Dazzler, Doting Dracthyr, Feisty Freshwater, Friendly Saloonkeeper |
| enemy | 31 | Sharing is Caring, Upper Hand, Round Up the Suspects, Doppelganger's Locket, Timewarped Radio Star |
| adjacent | 29 | Obsidian Ravager, Persistent Poet, Rylak Metalhead, Surfing Sylvar, Tide Raiser |

目标选择器必须做成独立模块，而不是写在每张卡里。战旗常见目标包括：

- 自身：当前效果来源单位。
- 友方：全部友方、随机友方、某种族友方、相邻友方、其他友方。
- 敌方：随机敌方、最低生命敌方、最高攻击敌方、嘲讽优先敌方。
- 酒馆：商店中的单位、商店格子、酒馆法术、刷新结果。
- 手牌：手牌中的单位、法术、临时资源。
- 全局：本局计数器、回合计数器、玩家生命/护甲、队友区域。

### 7.2 持续时间

| 持续时间标签 | 命中数 | 示例卡 |
|---|---|---|
| this_game | 139 | Abyssal Bruiser, Ancestral Automaton, Black Chromadrake, Champion of Sargeras, Dancing Barnstormer |
| permanent_implied | 65 | Catacomb Crasher, Devout Hellcaller, Dustbone Devastator, Fire-forged Evoker, Forsaken Weaver |
| next_turn | 40 | Deep Blue Crooner, Deep-Sea Angler, Glowscale, Mantid King, Pufferquil |
| this_combat | 22 | Deathly Striker, Diremuck Forager, Expert Aviator, Goldrinn, the Great Wolf, Humming Bird |
| until_next_turn | 22 | Deep Blue Crooner, Deep-Sea Angler, Glowscale, Mantid King, Pufferquil |
| this_turn | 21 | Ashen Corruptor, Brazen Buccaneer, Consummate Conqueror, Lovesick Balladist, Roving Sailor |

持续时间决定效果是否写回真实阵容：

- 永久：招募阶段属性、手牌/场上永久成长、局内长期计数器。
- 本战斗：只存在于战斗副本，战斗结束全部清理。
- 本回合：招募阶段临时资源或折扣，回合结束清理。
- 下回合：需要延迟任务系统。
- 本局：需要挂在玩家档案或全局记忆上。
- 光环：不写入单位面板，按条件动态重算。

### 7.3 区域模型

为了覆盖当前卡池机制，至少需要这些区域：

| 区域 | 用途 | 关键风险 |
|---|---|---|
| 玩家真实场面 | 招募阶段阵容与永久状态 | 不能被战斗临时效果污染 |
| 战斗副本场面 | 自动战斗模拟 | 召唤、死亡、临时增益全部在副本内 |
| 手牌 | 待打出单位、法术、奖励 | 满手牌、三连、临时牌清理 |
| 酒馆/商店 | 商品、法术、刷新结果 | 共享池扣除、冻结、补格 |
| 发现池 | 三选一或多选一候选 | 是否消耗共享池 |
| 死亡队列 | 亡语、复生、离场效果 | 同时死亡顺序 |
| 全局记忆 | 本局计数器、已施放次数 | 存档、回放和断线恢复 |
| 队友区域 | 双人模式传递与协同 | MVP 暂缓 |

## 8. 关键词体系

| 关键词 | 命中数 |
|---|---|
| Deathrattle | 219 |
| Battlecry | 159 |
| Buddy | 110 |
| Discover | 104 |
| Taunt | 101 |
| Divine Shield | 89 |
| Blood Gem | 84 |
| Refresh | 73 |
| Spellcraft | 60 |
| Rally | 58 |
| Reborn | 49 |
| Magnetic | 48 |
| Avenge (X) | 47 |
| Pass | 32 |
| 259 | 25 |
| 379 | 18 |
| 414 | 16 |
| Windfury | 16 |
| Venomous | 12 |
| 253 | 12 |
| Stealth | 7 |
| 241 | 6 |
| Secret | 2 |
| Immune | 2 |

关键词可以分成三类：

- 战斗基础关键词：嘲讽、圣盾、风怒、复生、亡语、剧毒/烈毒、潜行等。
- 招募行为关键词：战吼、磁力、塑造法术等。
- 模式专用关键词：复仇、酒馆法术、饰品、任务奖励等。

对我们项目的建议：先实现一组小而稳定的关键词，不追全量。MVP 优先级为守卫、护罩、阵亡、登场、开战、复生、连击、穿刺、磁附、复仇。

## 9. 种族/类型体系

| 种族/类型 | 命中数 |
|---|---|
| Beast | 124 |
| Undead | 118 |
| Elemental | 105 |
| Mech | 101 |
| Murloc | 99 |
| Dragon | 98 |
| Naga | 96 |
| Pirate | 91 |
| Quilboar | 91 |
| Demon | 88 |
| All | 14 |

战旗卡牌的种族系统不是装饰，而是构筑路由器。它承担：

- 限制效果目标。
- 形成流派核心。
- 驱动商店池和禁用种族。
- 提供混合种族和不同类型收益。
- 作为 AI 选择流派的主要特征。

对我们项目的建议：MVP 先做 5-6 个原创阵营，每个阵营必须有早期过渡、中期组件、后期核心、反制点。

## 10. 效果系统类型全集

从当前卡池抽象后，效果系统可以分为 12 个机制族：

| 机制族 | 说明 | MVP 取舍 |
|---|---|---|
| 静态关键词 | 单位天然拥有守卫、护罩、连击等 | 必做 |
| 登场触发 | 打出单位时触发一次 | 必做 |
| 离场触发 | 死亡、亡语、复生、召唤后续 | 必做 |
| 开战触发 | 战斗开始前批量结算 | 必做 |
| 攻击触发 | 攻击前、攻击后、额外攻击、指定目标 | 分阶段做 |
| 受伤触发 | 受伤、破盾、承伤后反应 | 分阶段做 |
| 招募操作触发 | 买、卖、刷新、升本、施法 | 必做 |
| 经济修改 | 金币、费用、折扣、免费刷新 | 必做 |
| 商店修改 | 改变商品、发现、刷新、冻结、生成法术 | 必做 |
| 复制/变形 | 复制、金色化、变成其他对象 | 延后高复杂部分 |
| 触发倍增 | 触发两次、额外触发、重复结算 | MVP 只做简单倍增 |
| 全局规则 | 异常、任务、饰品、时空规则 | MVP 暂缓 |

## 11. 条件系统

条件系统是卡牌效果的“开关”。当前卡池常见条件包括：

- 种族条件：只影响某阵营，或按不同类型数量计数。
- 等级条件：按酒馆等级、单位等级、发现等级限制。
- 关键词条件：拥有护罩、守卫、亡语、磁附等。
- 位置条件：相邻、最左、最右、前后排概念。
- 计数条件：本回合第几次、本局累计次数、每 N 次触发。
- 资源条件：金币、法术、鲜血宝石、手牌数量、商店数量。
- 战斗条件：攻击、受伤、死亡、召唤、破盾、存活。
- 模式条件：单人、双人、队友、任务/饰品/异常。

实现上建议统一为：

```text
Condition = Scope + Predicate + Comparator + Value + ResetRule
```

例如：

- `Scope: player_this_turn, Predicate: spells_cast, Comparator: >=, Value: 1`
- `Scope: friendly_board, Predicate: minion_type_count, Comparator: >=, Value: 3`
- `Scope: combat_event, Predicate: shield_broken, Comparator: ==, Value: true`

## 12. 战斗机制深拆

### 12.1 需要进入战斗模拟器的机制

本轮识别到 324 个主要对象带有战斗相关标签。战斗模拟器至少需要支持：

- 开战队列。
- 攻击队列。
- 目标选择器。
- 伤害包。
- 护盾破坏事件。
- 死亡收集与亡语队列。
- 召唤队列。
- 复生/回场。
- 触发倍增器。
- 战斗临时状态清理。
- 防死循环上限。

### 12.2 最关键的结算顺序

推荐战斗事件顺序：

```text
创建战斗快照
-> 开战触发
-> 光环重算
-> 选择先手
-> 选择攻击者
-> 攻击前触发
-> 选择目标
-> 伤害包结算
-> 护盾/受伤事件
-> 死亡收集
-> 死亡/亡语队列
-> 召唤/复生队列
-> 光环重算
-> 切换攻击方
-> 战斗结束与临时状态清理
```

### 12.3 卡牌效果对实现的压力

战旗效果不是“一个卡牌一个脚本”能稳定承载的。必须有：

- 统一事件总线。
- 条件过滤器。
- 目标选择器。
- 行为执行器。
- 持续时间层。
- 来源追踪。
- 随机种子。
- 战斗日志。
- 可回放快照。

## 13. 招募/经济机制深拆

本轮识别到 385 个主要对象带有经济/商店相关标签。它们会要求系统支持：

- 商店生成池。
- 购买事务。
- 出售事务。
- 刷新事务。
- 冻结状态。
- 升级事务。
- 发现池。
- 酒馆法术池。
- 手牌/临时资源。
- 每局计数器。
- 每回合计数器。

关键风险：

- “本局已施放 X 次”的计数器要跨回合保留。
- “本回合第一次/每回合一次”要在回合边界重置。
- “下回合”效果需要延迟任务系统。
- “商店中的单位”与“玩家场上的单位”是不同区域。

## 14. 对原创项目的机制取舍

### 14.1 MVP 必须支持

- 静态关键词：守卫、护罩、连击、复生、磁附。
- 触发关键词：登场、阵亡、开战、复仇。
- 招募触发：购买、出售、刷新、施放法术、回合开始/结束。
- 目标选择：自身、友方、随机友方、敌方、随机敌方、相邻、商店。
- 行为：加属性、召唤、造成伤害、获得金币、发现、生成资源。
- 持续时间：永久、战斗临时、本回合、下回合、本局。

### 14.2 MVP 暂缓

- 完整任务/伙伴/饰品系统。
- 全量酒馆法术池。
- 复杂复制保留规则。
- 多层触发倍增叠加。
- 需要特殊 UI 的长文本机制。
- 队友传递和双人专属机制。

### 14.3 设计原则

- 每张单位图保持静态。
- 复杂性放在机制层，不放在动作资源层。
- 卡牌文本短句化、关键词化。
- 同一机制族使用同一个事件模板。
- 每个机制族先做 2-3 张验证牌，再扩内容。

## 15. 产物

- `data/battlegrounds_card_mechanism_index.csv`：966 条官方战旗卡牌记录的机制标签索引，不含完整效果文本。
- `data/battlegrounds_mechanism_summary.json`：机制统计摘要。
- `docs/battlegrounds_card_mechanics_analysis_cn.md`：本分析文档。

## 16. 下一步

下一步建议做《战旗效果 DSL 设计》：

- 定义 Trigger、Condition、Selector、Action、Duration、Zone 的数据结构。
- 用 20 张“机制样板牌”覆盖当前识别出的高频机制。
- 做战斗模拟器的 P0 自动化测试。
- 做招募阶段事务系统和计数器系统。
- 用原创关键词和原创单位替代所有参考内容。

## 17. 来源

- Hearthstone 官方 Card Library：https://hearthstone.blizzard.com/en-us/cards?set=battlegrounds
- Hearthstone 官方 Card API：https://hearthstone.blizzard.com/en-us/api/cards?gameMode=battlegrounds
- HearthstoneJSON：https://api.hearthstonejson.com/v1/latest/enUS/cards.json
