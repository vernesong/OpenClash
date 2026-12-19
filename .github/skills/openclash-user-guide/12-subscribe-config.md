## 配置订阅与配置管理

> **用途**: 配置订阅（自动更新、keyword/Age 等）与配置管理（上传/切换/编辑）页面（§12.1–12.8）。
> **UCI**: 订阅 `openclash.config_subscribe`（多条）；当前配置 `openclash.config.config_path`
> **LuCI 路径**: 服务 → OpenClash → 配置订阅 / 配置管理

### 12.1 订阅更新实现总览

```
Cron 或「更新配置」→ openclash.sh
  ├─ config_download()   按 ua_candidates 逐 UA 下载；router_self_proxy=1 且内核运行时并发代理/直连竞速
  ├─ sub_convert         可选：发往在线订阅转换后端（地址在 convert_address）
  ├─ yaml_sub_prepare()  Ruby 单次解析：校验 + !<str> 归一化 + keyword/ex_keyword 过滤
  ├─ config_test()       clash -t 校验 YAML（竞速候选也先经 yaml_sub_prepare + clash -t 校验）
  ├─ config_su_check()   新旧对比，有变化则原子替换并标记重启
  └─ sub_overwrite_sync() 同步该订阅的专属覆写模块（配置了 sub_overwrite_url 时）
```

订阅更新流程：构建下载 URL（启用 `sub_convert` 时发往 `convert_address` 并追加 `custom_params`），按 `sub_ua` 逐个尝试下载 → `yaml_sub_prepare()` 解析校验并按 `keyword`/`ex_keyword` 过滤 → `config_test()` 通过后写入 `/etc/openclash/config/<name>.yaml`；新旧内容有变化才原子替换并标记重启，随后 `sub_overwrite_sync()` 刷新该订阅的专属模块。

`sub_info_get()` 流程（运行状态页订阅信息）：读取当前配置对应 `config_subscribe` 的 `sub_ua` / `sub_headers`，按 `SUB_INFO_URL` 或订阅链接调用 `fetch_sub_info()` 请求 `subscription-userinfo` 并缓存展示；`sub_ua=auto` 时逐个尝试候选 UA，多来源链接可带 `#name=` / `#ua=` 标记。

**关键字匹配**（`server_key_match()`）：`&` 转正向预查链 `(?=.*kw1)(?=.*kw2)`（AND），`|` 转择一 `(kw1|kw2)`（OR）。

### 12.2 自动更新（每条订阅单独设置）

| 选项 | UCI Key | 默认 | 说明 |
|------|---------|------|------|
| 自动更新 | `auto_update` | 0 | Flag |
| 更新模式 | `config_auto_update_mode` | — | `0` 预约模式（指定周几几点）/ `1` 循环模式（每隔 N 分钟） |
| 更新日 | `config_update_week_time` | — | `*`=每天、`1` 周一 … `0` 周日 |
| 更新时间 | `auto_update_time` | — | 0–23 点 |
| 更新间隔（分钟） | `config_update_interval` | 60 | 仅循环模式，1–525600 |

- **调度**: `add_cron()` 为每条有地址且 `auto_update=1` 的条目生成独立 cron 行（`/usr/share/openclash/openclash.sh '<name>'`），服务启动或 `/etc/init.d/openclash reload cron` 时重建
- **迁移回退**: 旧全局 `openclash.config.auto_update` 等键在条目未写自己的值时生效，编辑保存后写入条目；条目显式 `auto_update=0` 可覆盖全局
- **循环模式表达式**: 整除 60 的间隔用 `*/N * * * *`；整小时用 `0 * * * *` / `0 0-23/H * * *`；整除 1440 的跨小时间隔（45/90 等）用多条 `分钟 起始-23/步长 * * *`；其它任意分钟值由 cron 每分钟调 `openclash.sh '<name>' loop <interval>`，按 `/tmp/openclash_cfg_update_<md5>` 时间戳守卫（刷新完成时写入，间隔从上一次完成算起；未到期退出，到期后等全局锁再查一次时间戳避免重复）
- **串行化**: 所有订阅刷新共用 `openclash.sh` 全局锁排队执行（Ruby 解析、内核校验与防火墙/DNS 回退峰值内存高，且共享任务计数与重启逻辑）

### 12.3 每条订阅 (config_subscribe TypedSection)

| 字段 | UCI Key | 用途 |
|------|---------|------|
| 订阅名称 | `name` | 用于区分，勿重名 |
| 订阅地址 | `address` | 单条 HTTP(S) 订阅 URL；启用在线转换后可用换行或竖线 `\|` 分隔多条链接/协议链接 |
| 自动更新 | `auto_update` / `config_auto_update_mode` / `config_update_week_time` / `auto_update_time` / `config_update_interval` | 见 §12.2 |
| User-Agent | `sub_ua` | 默认 `auto`；预设来自 `/usr/share/openclash/res/sub_ua.list`（上传弹窗另可选 `Custom` 手填） |
| 在线订阅转换 | `sub_convert` | 0/1 开关；启用后可填协议链接与多条地址 |
| 转换后端地址 | `convert_address` | 默认 `https://api.asailor.org/sub`，可选 `api.wcc.best` 或自定义 |
| 订阅转换模板 | `template` | 模板名来自 `/usr/share/openclash/res/sub_ini.list`；空 = Default Template，`0` = Custom Template |
| 自定义模板 URL | `custom_template_url` | `template=0` 时使用；留空用 subconverter 默认配置 |
| 转换选项 | `emoji` / `udp` / `skip_cert_verify` / `sort` / `node_type` / `rule_provider` | `true`/`false` 字符串，仅 `sub_convert=1` 显示；`skip_cert_verify` 默认 `true` |
| 节点筛选 | `keyword_option` / `keyword` / `ex_keyword` / `de_ex_keyword` | `keyword_option=1` 显示筛选；保留/排除关键字；`de_ex_keyword` 可默认排除 Expire/Traffic/Plan/Official |
| 自定义参数 | `custom_params` | 在线转换时追加到订阅 URL（`rename=match@replace` 等） |
| 高级选项 | `ad_option` | 1 时显示自定义请求头、Age 密钥与创建专属模块 |
| 自定义请求头 | `sub_headers` | 每行一个 `Header-Name: value`；用于订阅下载与订阅信息请求 |
| 创建专属模块 | `sub_overwrite_url` | 每行一个 HTTP(S) 链接，可带 `#name=<名称>&ua=<UA>`；见下方说明与 `16-overwrite-module-format.md` §16.1.1 |
| Age 加密密钥 | `config_age_algo` / `config_age_secret` / `config_age_public` | 高级选项；`x25519` 或 `PQ (mlkem768-x25519)`，用于 YAML 配置的 Age 加解密 |

- **User-Agent**: `auto` 下载订阅时先发合并 UA（全部非 `auto` 预设以空格连接），再按预设顺序逐项尝试；流量信息查询按候选逐个请求，取返回 200 且含 `subscription-userinfo` 的响应；指定 UA 时只使用该值
- **自定义请求头**: 每行一个 `Header-Name: value`，随订阅下载与订阅信息请求发送
- **关键字格式**: `香港&01` = 名称同时含「香港」和「01」；`香港|台湾` = 含任一即保留
- **专属覆写模块**: `sub_overwrite_url` 默认镜像订阅地址与 `#name=名称&ua=UA`，手工修改后不再自动同步；提交保存时 `sync_sub_overwrite_modules()` 按 `#name=` → 订阅名称 → URL 末段合并为模块，创建/更新 `config_overwrite`（`dedicated=1`、`type=http`、`enable=1`），标准模块链接原样保存，Clash 订阅链接提取 `dns`/`hosts` 写入带 `#!NAME` 的 YAML 模块；订阅更新后由 `openclash_sub_overwrite.sh sync` 刷新正文，已有模块保留匹配配置与定时设置
- **跳过证书校验**：`skip_cert_verify=1` 仅 `sub_convert` 启用时显示，默认 `true`；配置上传弹窗中的同名选项默认也勾选

### 12.4 配置管理页面 (Config Manage / config)

| 区块 | 功能 | 后端路由 |
|------|------|----------|
| 文件上传 | 配置文件、代理/规则提供商、内核二进制、备份恢复 | `/upload_config`（靠 `file_type` 区分） |
| 配置文件列表 | 查看/切换/编辑/重命名/复制/下载/删除 | `/switch_config`、`/config_file_list`、`/config_file_save` 等 |
| 提供商文件管理 | 跳转代理/规则提供商管理子页 | 跳转链接 |
| 配置文件编辑器 | 双栏 YAML（左可编辑、右只读） | `/config_file_read` + `/config_file_save` |

### 12.5 文件上传

| 上传类型 | `file_type` | 目标目录 | 说明 |
|----------|-------------|----------|------|
| 配置文件 | `config` | `/etc/openclash/config/` | `.yaml`/`.yml`，校验 YAML 后原子写入并自动设为当前配置 |
| 代理集文件 | `proxy-provider` | `/etc/openclash/proxy_provider/` | `proxy-providers` 的节点文件 |
| 规则集文件 | `rule-provider` | `/etc/openclash/rule_provider/` | `rule-providers` 的规则文件 |
| 内核文件 | `clash_meta` | `/etc/openclash/core/` | 支持 `.tar.gz`/`.gz` 自动解压，`chmod 4755` |
| 备份恢复 | `backup-file` | 恢复到 `/etc/openclash/` 与 `/etc/config/openclash` | 上传完整备份，由 `openclash_backup.rb` 校验后原子还原；完整/排除内核备份包含 `./openclash` 设置成员 |

- 配置上传弹窗提供「Upload File」与「Subscribe Link」两个标签：文件标签的高级选项可填写「Create Dedicated Module」创建专属模块；订阅标签可选择预设/自定义 UA，并展开高级选项设置自定义请求头、Age 密钥、订阅转换与专属模块

### 12.6 配置文件列表

| 操作 | 说明 |
|------|------|
| SwiTch（切换） | 改 `config_path` UCI + commit，自动重启核心 |
| Edit（编辑） | 跳转双栏 YAML 编辑器 |
| Rename（重命名） | 输入新名称后 `mv` |
| Copy（复制） | 生成 `<文件名>(N).yaml` |
| Download（下载配置） | 下载原始配置文件 |
| Download Run（下载运行配置） | 下载 `/etc/openclash/<name>.yaml`（经脚本处理后的实际运行配置） |
| Remove（移除） | 删 YAML + 历史缓存 `/etc/openclash/history/<name>.db` + 运行时配置，并自动切换到其它配置 |

### 12.7 配置文件编辑器

| 项 | 说明 |
|----|------|
| 左栏（可编辑） | 读写 `config_path` 指向的配置；保存时自动 `\r\n` → `\n` |
| 右栏（只读） | 显示运行时配置 `/etc/openclash/<name>` 或默认模板 `/usr/share/openclash/res/default.yaml` |
| 按钮 | Commit（保存配置）、Create（新建配置）、Apply（应用配置） |
| 快捷键 | F10 切换 diff、F11 全屏 |

### 12.8 提供商子页面

`servers`（代理节点管理）、`servers-config`（节点配置）、`groups-config`（策略组配置）、`proxy-provider-config`（代理提供商）、`proxy-provider-file-manage`（代理集文件）、`rule-providers-file-manage`（规则集文件）。
