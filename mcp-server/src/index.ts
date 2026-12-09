interface Env {
  LEDGER_KV: KVNamespace;
  MCP_API_TOKEN?: string;
}

interface TransactionRecord {
  id: string;
  kind: "支出" | "收入" | "转账";
  amount: number;
  currency: string;
  date: string;
  categoryID: string;
  accountID?: string | null;
  toAccountID?: string | null;
  title: string;
  merchantName?: string | null;
  brandID?: string | null;
  note: string;
  isAutoCharged?: boolean;
}

interface AccountRecord {
  id: string;
  name: string;
  kind: string;
  currency: string;
  balance: number;
  countsTowardNetWorth?: boolean;
}

interface RecurringBillRecord {
  id: string;
  name: string;
  amount: number;
  currency: string;
  cycle: string;
  nextDueDate: string;
  status: string;
}

interface LedgerSnapshot {
  version: number;
  exportedAt: string;
  accounts: AccountRecord[];
  categories: Array<{ id: string; name: string; kind: string }>;
  transactions: TransactionRecord[];
  recurringBills: RecurringBillRecord[];
  quickLogs: unknown[];
  exchangeRates: Record<string, number>;
  ratesUpdatedAt: string;
  settings: Record<string, unknown>;
}

const SNAPSHOT_KEY = "ledger_snapshot_v2";
const AGENT_PENDING_KEY = "agent_added_txs_v2";

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    },
  });
}

function checkAuth(request: Request, env: Env): boolean {
  if (!env.MCP_API_TOKEN) return true;
  const auth = request.headers.get("Authorization") || "";
  const url = new URL(request.url);
  const qToken = url.searchParams.get("token") || "";
  return auth === `Bearer ${env.MCP_API_TOKEN}` || qToken === env.MCP_API_TOKEN;
}

async function loadSnapshot(env: Env): Promise<LedgerSnapshot> {
  const raw = await env.LEDGER_KV.get(SNAPSHOT_KEY);
  if (raw) {
    try {
      return JSON.parse(raw) as LedgerSnapshot;
    } catch {}
  }
  return {
    version: 2,
    exportedAt: new Date().toISOString(),
    accounts: [],
    categories: [],
    transactions: [],
    recurringBills: [],
    quickLogs: [],
    exchangeRates: { CNY: 1, USD: 6.674 },
    ratesUpdatedAt: new Date().toISOString(),
    settings: { monthlyBudget: 5000, baseCurrency: "CNY" },
  };
}

const MCP_TOOLS = [
  {
    name: "jizhang_get_summary",
    description: "获取用户记账软件的本月/指定月份收支汇总、净收益、预算进度与净资产。",
    inputSchema: {
      type: "object",
      properties: {
        month: { type: "string", description: "可选月份 YYYY-MM，默认当前月" },
      },
    },
  },
  {
    name: "jizhang_list_transactions",
    description: "查询记账流水列表，可按关键词、收支类型或条数筛选。",
    inputSchema: {
      type: "object",
      properties: {
        keyword: { type: "string", description: "按标题/商户/备注模糊搜索" },
        kind: { type: "string", enum: ["支出", "收入", "转账"], description: "交易类型" },
        limit: { type: "number", description: "返回条数，默认 20" },
      },
    },
  },
  {
    name: "jizhang_add_transaction",
    description: "由 Personal Agent 直接写入一笔新账单（下次 iPhone 同步时自动合入）。",
    inputSchema: {
      type: "object",
      required: ["title", "amount"],
      properties: {
        title: { type: "string", description: "消费或收入标题，如 瑞幸咖啡" },
        amount: { type: "number", description: "正数金额" },
        kind: { type: "string", enum: ["支出", "收入"], default: "支出" },
        categoryID: { type: "string", description: "分类 ID（food/coffee/traffic/shop/daily/sub/salary 等）", default: "food" },
        currency: { type: "string", default: "CNY" },
        date: { type: "string", description: "日期或时间（ISO 8601 或 YYYY-MM-DD HH:mm），默认当前时间" },
        note: { type: "string", description: "备注" },
      },
    },
  },
  {
    name: "jizhang_add_batch",
    description: "一次性批量写入多笔账单（例如把用户一句话拆出的多笔消费或账单明细同步到 iPhone）。",
    inputSchema: {
      type: "object",
      required: ["items"],
      properties: {
        items: {
          type: "array",
          description: "账单条目列表",
          items: {
            type: "object",
            required: ["title", "amount"],
            properties: {
              title: { type: "string" },
              amount: { type: "number" },
              kind: { type: "string", enum: ["支出", "收入"], default: "支出" },
              categoryID: { type: "string", default: "food" },
              currency: { type: "string", default: "CNY" },
              date: { type: "string" },
              note: { type: "string" },
            },
          },
        },
      },
    },
  },
  {
    name: "jizhang_weekly_insights",
    description: "获取近 7 天与本月消费洞察：日均支出、分类排行、高频商户、预算安全余量与待扣账单预警。",
    inputSchema: {
      type: "object",
      properties: {
        days: { type: "number", description: "统计最近天数，默认 7，最大 31" },
      },
    },
  },
  {
    name: "jizhang_list_accounts",
    description: "查询用户钱包里的所有账户与当前余额。",
    inputSchema: { type: "object", properties: {} },
  },
  {
    name: "jizhang_list_recurring",
    description: "查询所有在扣的周期订阅账单及下次扣款日。",
    inputSchema: { type: "object", properties: {} },
  },
];

function normalizeISO(input: unknown): string {
  if (typeof input === "string" && input.trim().length >= 10) {
    const raw = input.trim();
    if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}/.test(raw)) {
      const iso = raw.replace(" ", "T");
      return iso.length === 16 ? `${iso}:00Z` : `${iso}Z`;
    }
    if (/^\d{4}-\d{2}-\d{2}T/.test(raw)) {
      return raw.endsWith("Z") || /[+-]\d{2}:\d{2}$/.test(raw) ? raw : `${raw}Z`;
    }
    if (/^\d{4}-\d{2}-\d{2}$/.test(raw)) {
      return `${raw}T12:00:00Z`;
    }
  }
  return new Date().toISOString();
}

async function handleToolCall(name: string, args: Record<string, unknown>, env: Env): Promise<string> {
  const snap = await loadSnapshot(env);

  if (name === "jizhang_get_summary") {
    const monthPrefix = typeof args.month === "string" && args.month.length >= 7
      ? args.month.slice(0, 7)
      : new Date().toISOString().slice(0, 7);
    const monthTxs = snap.transactions.filter((t) => (t.date || "").startsWith(monthPrefix));
    const expense = monthTxs.filter((t) => t.kind === "支出").reduce((s, t) => s + t.amount, 0);
    const income = monthTxs.filter((t) => t.kind === "收入").reduce((s, t) => s + t.amount, 0);
    const netWorth = snap.accounts
      .filter((a) => a.countsTowardNetWorth !== false)
      .reduce((s, a) => s + a.balance * (snap.exchangeRates[a.currency] ?? 1), 0);

    return JSON.stringify({
      month: monthPrefix,
      transactionCount: monthTxs.length,
      expense: Number(expense.toFixed(2)),
      income: Number(income.toFixed(2)),
      netIncome: Number((income - expense).toFixed(2)),
      netWorthCNY: Number(netWorth.toFixed(2)),
      activeRecurringCount: snap.recurringBills.filter((b) => b.status === "在扣").length,
      lastSyncedAt: snap.exportedAt,
    }, null, 2);
  }

  if (name === "jizhang_list_transactions") {
    const kw = typeof args.keyword === "string" ? args.keyword.toLowerCase() : "";
    const kind = typeof args.kind === "string" ? args.kind : "";
    const limit = typeof args.limit === "number" ? Math.min(Math.max(args.limit, 1), 100) : 20;

    const list = snap.transactions
      .filter((t) => (!kind || t.kind === kind))
      .filter((t) => !kw || `${t.title} ${t.merchantName ?? ""} ${t.note}`.toLowerCase().includes(kw))
      .slice(0, limit);
    return JSON.stringify(list, null, 2);
  }

  if (name === "jizhang_add_transaction") {
    const title = String(args.title || "Agent 记账");
    const amount = Math.abs(Number(args.amount || 0));
    if (!amount || Number.isNaN(amount)) {
      return JSON.stringify({ error: "amount 必须为大于 0 的数字" });
    }
    const dateStr = normalizeISO(args.date);

    const newTx: TransactionRecord = {
      id: crypto.randomUUID().toUpperCase(),
      kind: args.kind === "收入" ? "收入" : "支出",
      amount,
      currency: String(args.currency || "CNY"),
      date: dateStr,
      categoryID: String(args.categoryID || "food"),
      accountID: snap.accounts[0]?.id ?? null,
      title,
      merchantName: title,
      note: String(args.note || "由 Personal Agent 添加"),
      isAutoCharged: false,
    };

    snap.transactions.unshift(newTx);
    snap.exportedAt = new Date().toISOString();
    await env.LEDGER_KV.put(SNAPSHOT_KEY, JSON.stringify(snap));

    const pendingRaw = await env.LEDGER_KV.get(AGENT_PENDING_KEY);
    const pending: TransactionRecord[] = pendingRaw ? JSON.parse(pendingRaw) : [];
    pending.push(newTx);
    await env.LEDGER_KV.put(AGENT_PENDING_KEY, JSON.stringify(pending));

    return JSON.stringify({ status: "ok", added: newTx }, null, 2);
  }

  if (name === "jizhang_add_batch") {
    const rawItems = Array.isArray(args.items) ? (args.items as Record<string, unknown>[]) : [];
    if (rawItems.length === 0) {
      return JSON.stringify({ error: "items 不能为空数组" });
    }
    const pendingRaw = await env.LEDGER_KV.get(AGENT_PENDING_KEY);
    const pending: TransactionRecord[] = pendingRaw ? JSON.parse(pendingRaw) : [];
    const added: TransactionRecord[] = [];

    for (const item of rawItems.slice(0, 50)) {
      const amount = Math.abs(Number(item.amount || 0));
      if (!amount || Number.isNaN(amount)) continue;
      const title = String(item.title || "Agent 记账");
      const tx: TransactionRecord = {
        id: crypto.randomUUID().toUpperCase(),
        kind: item.kind === "收入" ? "收入" : "支出",
        amount,
        currency: String(item.currency || "CNY"),
        date: normalizeISO(item.date),
        categoryID: String(item.categoryID || "food"),
        accountID: snap.accounts[0]?.id ?? null,
        title,
        merchantName: title,
        note: String(item.note || "由 Personal Agent 批量添加"),
        isAutoCharged: false,
      };
      snap.transactions.unshift(tx);
      pending.push(tx);
      added.push(tx);
    }

    snap.exportedAt = new Date().toISOString();
    await env.LEDGER_KV.put(SNAPSHOT_KEY, JSON.stringify(snap));
    await env.LEDGER_KV.put(AGENT_PENDING_KEY, JSON.stringify(pending));

    return JSON.stringify({ status: "ok", addedCount: added.length, added }, null, 2);
  }

  if (name === "jizhang_weekly_insights") {
    const days = typeof args.days === "number" ? Math.min(Math.max(Math.round(args.days), 1), 31) : 7;
    const now = Date.now();
    const cutoff = now - days * 86_400_000;
    const catNameMap = new Map(snap.categories.map((c) => [c.id, c.name]));

    const recentTxs = snap.transactions.filter((t) => {
      const ts = Date.parse(t.date || "");
      return !Number.isNaN(ts) && ts >= cutoff;
    });
    const expenses = recentTxs.filter((t) => t.kind === "支出");
    const incomes = recentTxs.filter((t) => t.kind === "收入");
    const totalSpent = expenses.reduce((s, t) => s + t.amount * (snap.exchangeRates[t.currency] ?? 1), 0);
    const totalIncome = incomes.reduce((s, t) => s + t.amount * (snap.exchangeRates[t.currency] ?? 1), 0);

    const byCat = new Map<string, { name: string; amount: number; count: number }>();
    const byMerchant = new Map<string, { name: string; amount: number; count: number }>();
    for (const tx of expenses) {
      const base = tx.amount * (snap.exchangeRates[tx.currency] ?? 1);
      const cname = catNameMap.get(tx.categoryID) || tx.categoryID;
      const cEntry = byCat.get(tx.categoryID) || { name: cname, amount: 0, count: 0 };
      cEntry.amount += base;
      cEntry.count += 1;
      byCat.set(tx.categoryID, cEntry);

      const mname = (tx.merchantName || tx.title || "未分类").trim();
      const mEntry = byMerchant.get(mname) || { name: mname, amount: 0, count: 0 };
      mEntry.amount += base;
      mEntry.count += 1;
      byMerchant.set(mname, mEntry);
    }

    const topCategories = Array.from(byCat.values())
      .sort((a, b) => b.amount - a.amount)
      .slice(0, 5)
      .map((x) => ({ ...x, amount: Number(x.amount.toFixed(2)) }));

    const topMerchants = Array.from(byMerchant.values())
      .sort((a, b) => b.amount - a.amount)
      .slice(0, 5)
      .map((x) => ({ ...x, amount: Number(x.amount.toFixed(2)) }));

    const monthlyBudget = Number(snap.settings?.monthlyBudget ?? 5000);
    const curMonthPrefix = new Date().toISOString().slice(0, 7);
    const monthSpent = snap.transactions
      .filter((t) => t.kind === "支出" && (t.date || "").startsWith(curMonthPrefix))
      .reduce((s, t) => s + t.amount * (snap.exchangeRates[t.currency] ?? 1), 0);

    return JSON.stringify({
      windowDays: days,
      transactionCount: recentTxs.length,
      windowExpenseCNY: Number(totalSpent.toFixed(2)),
      windowIncomeCNY: Number(totalIncome.toFixed(2)),
      dailyAvgExpenseCNY: Number((totalSpent / days).toFixed(2)),
      monthSpentCNY: Number(monthSpent.toFixed(2)),
      monthlyBudgetCNY: monthlyBudget,
      budgetRemainingCNY: Number(Math.max(monthlyBudget - monthSpent, 0).toFixed(2)),
      topCategories,
      topMerchants,
      activeRecurringCount: snap.recurringBills.filter((b) => b.status === "在扣").length,
    }, null, 2);
  }

  if (name === "jizhang_list_accounts") {
    return JSON.stringify(snap.accounts, null, 2);
  }

  if (name === "jizhang_list_recurring") {
    return JSON.stringify(snap.recurringBills.filter((b) => b.status === "在扣"), null, 2);
  }

  return JSON.stringify({ error: `Unknown tool: ${name}` });
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return jsonResponse({ ok: true });
    }
    if (!checkAuth(request, env)) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const url = new URL(request.url);

    // Health check
    if (url.pathname === "/" && request.method === "GET") {
      return jsonResponse({ name: "jizhang-mcp", status: "ok", endpoints: ["/mcp", "/sync"] });
    }

    // Bidirectional iPhone App Sync Endpoint
    if (url.pathname === "/sync" && request.method === "POST") {
      const incoming = (await request.json()) as LedgerSnapshot;
      const pendingRaw = await env.LEDGER_KV.get(AGENT_PENDING_KEY);
      const pending: TransactionRecord[] = pendingRaw ? JSON.parse(pendingRaw) : [];

      const existingIDs = new Set(incoming.transactions.map((t) => t.id));
      for (const tx of pending) {
        if (!existingIDs.has(tx.id)) {
          incoming.transactions.unshift(tx);
          existingIDs.add(tx.id);
        }
      }

      await env.LEDGER_KV.put(SNAPSHOT_KEY, JSON.stringify(incoming));
      await env.LEDGER_KV.delete(AGENT_PENDING_KEY);
      return jsonResponse(incoming);
    }

    // Standard MCP Streamable HTTP JSON-RPC 2.0 Endpoint
    if (url.pathname === "/mcp" && request.method === "POST") {
      const rpc = (await request.json()) as {
        jsonrpc?: string;
        id?: string | number | null;
        method: string;
        params?: Record<string, unknown>;
      };

      if (rpc.method === "initialize") {
        return jsonResponse({
          jsonrpc: "2.0",
          id: rpc.id ?? null,
          result: {
            protocolVersion: "2025-03-26",
            capabilities: { tools: {} },
            serverInfo: { name: "jizhang-mcp", version: "1.2.0" },
          },
        });
      }

      if (rpc.method === "notifications/initialized") {
        return new Response(null, { status: 204 });
      }

      if (rpc.method === "tools/list") {
        return jsonResponse({
          jsonrpc: "2.0",
          id: rpc.id ?? null,
          result: { tools: MCP_TOOLS },
        });
      }

      if (rpc.method === "tools/call") {
        const params = rpc.params || {};
        const toolName = String(params.name || "");
        const toolArgs = (params.arguments as Record<string, unknown>) || {};
        const text = await handleToolCall(toolName, toolArgs, env);
        return jsonResponse({
          jsonrpc: "2.0",
          id: rpc.id ?? null,
          result: { content: [{ type: "text", text }] },
        });
      }

      return jsonResponse({
        jsonrpc: "2.0",
        id: rpc.id ?? null,
        error: { code: -32601, message: `Method not found: ${rpc.method}` },
      }, 400);
    }

    return jsonResponse({ error: "Not Found" }, 404);
  },
};
