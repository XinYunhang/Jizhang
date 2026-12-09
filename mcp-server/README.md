# 记账 MCP Server（Cloudflare Workers 免费部署）

完全基于 **Cloudflare Workers + KV 免费额度**（每天 100,000 次免费请求），用于在 iPhone「记账」App 与你的 **Personal Agent**（Claude / Antigravity / Cursor / OpenClaw 等）之间双向同步日常消费。

## 3 分钟免费部署步骤

```bash
cd mcp-server
npm install

# 1. 登录 Cloudflare（免费账号即可）
npx wrangler login

# 2. 创建免费 KV 命名空间，把输出的 id 填进 wrangler.toml
npx wrangler kv namespace create LEDGER_KV

# 3. 设置你自己的访问密钥
npx wrangler secret put MCP_API_TOKEN

# 4. 一键部署
npx wrangler deploy
```

部署完成后你会得到一个永久免费 HTTPS 地址，例如：
`https://jizhang-mcp.<你的子域>.workers.dev`

## 接入 iPhone「记账」App
打开 **概览右上角 ⚙️ 设置 -> MCP / Agent 同步**：
- 填入你的 Worker 地址与 `MCP_API_TOKEN`
- 开启「记账后自动双向同步」并点一次「立即双向同步」

## 接入 Personal Agent（MCP 客户端配置）

```json
{
  "mcpServers": {
    "jizhang": {
      "url": "https://jizhang-mcp.<你的子域>.workers.dev/mcp",
      "headers": {
        "Authorization": "Bearer <你的 MCP_API_TOKEN>"
      }
    }
  }
}
```

### 已暴露的 7 个 MCP 工具
- `jizhang_get_summary`：查询月度支出、收入、净收益、净资产与待扣账单数
- `jizhang_list_transactions`：按关键词/收支类型查询账单流水
- `jizhang_add_transaction`：让 Personal Agent 直接帮你记一笔（保留精确时分并自动同步回 iPhone）
- `jizhang_add_batch`：一次性批量写入多笔账单（适合一句话拆分多笔或对账补录）
- `jizhang_weekly_insights`：获取近 7 天/指定天数消费洞察、分类与商户排行及预算余量
- `jizhang_list_accounts`：查询各钱包账户与余额
- `jizhang_list_recurring`：查询在扣周期订阅账单
