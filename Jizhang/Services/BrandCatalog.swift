import Foundation
import SwiftUI

struct BrandPlanPreset: Identifiable, Hashable {
    let id: String
    let label: String
    let amount: Double
    let currency: CurrencyCode
    let cycle: BillingCycle

    var displayPill: String {
        let cycleSuffix = cycle == .yearly ? "/年" : (cycle == .quarterly ? "/季" : "")
        let formatted = String(format: "%.2f", amount)
        return "\(label) · \(currency.symbol)\(formatted)\(cycleSuffix)"
    }
}

enum BrandSection: String, CaseIterable, Identifiable {
    case ai = "AI 工具"
    case dev = "开发"
    case video = "视频"
    case music = "音乐"
    case cloud = "云与存储"
    case telecom = "通讯"
    case social = "社交"
    case productivity = "效率"
    case learning = "学习"

    var id: String { rawValue }
}

struct BrandCatalogItem: Identifiable, Hashable {
    let id: String
    let name: String
    let section: BrandSection
    let accentHex: String
    let defaultCategoryID: String
    let plans: [BrandPlanPreset]

    var assetName: String { "brand_\(id)" }
}

enum BrandCatalog {
    static let allSubscriptionBrands: [BrandCatalogItem] = [
        // MARK: AI 工具
        BrandCatalogItem(
            id: "claude", name: "Claude", section: .ai, accentHex: "#C76342", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "claude_pro", label: "Claude Pro", amount: 20.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "claude_max5", label: "Claude Max 5x", amount: 100.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "claude_max20", label: "Claude Max 20x", amount: 200.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "claude_pro_yr", label: "Claude Pro 年付", amount: 200.0, currency: .usd, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "chatgpt", name: "ChatGPT", section: .ai, accentHex: "#1F7A63", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "gpt_plus", label: "ChatGPT Plus", amount: 20.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "gpt_pro", label: "ChatGPT Pro", amount: 200.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "gpt_team", label: "ChatGPT Team", amount: 25.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "gemini", name: "Gemini", section: .ai, accentHex: "#5B6CE1", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "gem_pro", label: "Google AI Pro", amount: 19.99, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "gem_ultra", label: "Google AI Ultra", amount: 249.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "perplexity", name: "Perplexity", section: .ai, accentHex: "#20808D", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "pplx_pro", label: "Perplexity Pro", amount: 20.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "pplx_yr", label: "Perplexity 年付", amount: 200.0, currency: .usd, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "grok", name: "Grok", section: .ai, accentHex: "#2D3138", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "grok_super", label: "SuperGrok", amount: 30.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "deepseek", name: "DeepSeek", section: .ai, accentHex: "#4D6BFE", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "ds_api", label: "DeepSeek API 充值", amount: 50.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "kimi", name: "Kimi", section: .ai, accentHex: "#1E2028", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "kimi_plus", label: "Kimi 会员", amount: 49.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "doubao", name: "豆包", section: .ai, accentHex: "#4668F0", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "doubao_vip", label: "豆包会员", amount: 28.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "minimax", name: "MiniMax", section: .ai, accentHex: "#E03A64", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "mm_pro", label: "MiniMax Pro", amount: 68.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "qwen", name: "千问", section: .ai, accentHex: "#2F54EB", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "qwen_pro", label: "通义千问会员", amount: 39.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "zhipu", name: "智谱清言", section: .ai, accentHex: "#2B5CE6", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "zhipu_pro", label: "智谱清言 Pro", amount: 49.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "yuanbao", name: "腾讯元宝", section: .ai, accentHex: "#0BC160", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "yb_vip", label: "腾讯元宝会员", amount: 28.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "wenxin", name: "文心", section: .ai, accentHex: "#2932E1", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "wx_pro", label: "文心一言会员", amount: 49.9, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "poe", name: "Poe", section: .ai, accentHex: "#5D45DB", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "poe_std", label: "Poe 订阅", amount: 19.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "mistral", name: "Mistral", section: .ai, accentHex: "#F05626", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "mis_pro", label: "Le Chat Pro", amount: 14.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "manus", name: "Manus", section: .ai, accentHex: "#2B2D33", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "manus_starter", label: "Manus Starter", amount: 39.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "manus_pro", label: "Manus Pro", amount: 199.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "midjourney", name: "Midjourney", section: .ai, accentHex: "#36405A", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "mj_basic", label: "Basic Plan", amount: 10.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "mj_std", label: "Standard Plan", amount: 30.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "suno", name: "Suno", section: .ai, accentHex: "#E8562A", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "suno_pro", label: "Suno Pro", amount: 10.0, currency: .usd, cycle: .monthly),
            ]
        ),

        // MARK: 开发
        BrandCatalogItem(
            id: "cursor", name: "Cursor", section: .dev, accentHex: "#2B2E36", defaultCategoryID: "ai",
            plans: [
                BrandPlanPreset(id: "cur_pro", label: "Cursor Pro", amount: 20.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "cur_ultra", label: "Cursor Ultra", amount: 200.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "github", name: "GitHub", section: .dev, accentHex: "#24292F", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "gh_copilot", label: "GitHub Copilot Pro", amount: 10.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "gh_pro", label: "GitHub Pro", amount: 4.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "cloudflare", name: "Cloudflare", section: .dev, accentHex: "#E87121", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "cf_workers", label: "Workers Paid", amount: 5.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "cf_pro", label: "Cloudflare Pro", amount: 20.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "vercel", name: "Vercel", section: .dev, accentHex: "#1E1F24", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "ver_pro", label: "Vercel Pro", amount: 20.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "firecrawl", name: "Firecrawl", section: .dev, accentHex: "#E6521F", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "fc_hobby", label: "Firecrawl Hobby", amount: 16.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "fc_std", label: "Firecrawl Standard", amount: 83.0, currency: .usd, cycle: .monthly),
            ]
        ),

        // MARK: 视频
        BrandCatalogItem(
            id: "youtube", name: "YouTube", section: .video, accentHex: "#C93535", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "yt_ind", label: "YouTube Premium", amount: 13.99, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "yt_fam", label: "YouTube 家庭版", amount: 22.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "netflix", name: "Netflix", section: .video, accentHex: "#B81D24", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "nf_std", label: "Netflix 标准版", amount: 15.49, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "nf_4k", label: "Netflix 高级 4K", amount: 22.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "disney", name: "Disney+", section: .video, accentHex: "#1B5E85", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "dis_pre", label: "Disney+ Premium", amount: 13.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "primevideo", name: "Prime Video", section: .video, accentHex: "#1A73D9", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "pv_std", label: "Prime Video", amount: 8.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "appletv", name: "Apple TV+", section: .video, accentHex: "#2C2C30", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "atv_std", label: "Apple TV+", amount: 9.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "bilibili", name: "哔哩哔哩", section: .video, accentHex: "#E86A8E", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "bili_m", label: "大会员连续包月", amount: 15.0, currency: .cny, cycle: .monthly),
                BrandPlanPreset(id: "bili_y", label: "大会员年卡", amount: 148.0, currency: .cny, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "tencentvideo", name: "腾讯视频", section: .video, accentHex: "#2781D9", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "txv_m", label: "腾讯视频 VIP", amount: 25.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "iqiyi", name: "爱奇艺", section: .video, accentHex: "#18B45B", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "iqy_m", label: "黄金 VIP", amount: 25.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "youku", name: "优酷", section: .video, accentHex: "#1A8AF5", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "yk_m", label: "优酷 VIP", amount: 25.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "mangotv", name: "芒果TV", section: .video, accentHex: "#EB6A1A", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "mg_m", label: "芒果TV会员", amount: 22.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "hbomax", name: "HBO Max", section: .video, accentHex: "#2B2D42", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "hbo_m", label: "Max 无广告", amount: 16.99, currency: .usd, cycle: .monthly),
            ]
        ),

        // MARK: 音乐
        BrandCatalogItem(
            id: "applemusic", name: "Apple Music", section: .music, accentHex: "#DC3B51", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "am_cn", label: "Apple Music 个人", amount: 11.0, currency: .cny, cycle: .monthly),
                BrandPlanPreset(id: "am_fam", label: "Apple Music 家庭", amount: 17.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "spotify", name: "Spotify", section: .music, accentHex: "#1BA14B", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "sp_ind", label: "Spotify Premium", amount: 11.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "qqmusic", name: "QQ音乐", section: .music, accentHex: "#22A96B", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "qqm_vip", label: "豪华绿钻", amount: 15.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "neteasemusic", name: "网易云音乐", section: .music, accentHex: "#D43C33", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "ncm_vip", label: "黑胶 VIP", amount: 15.0, currency: .cny, cycle: .monthly),
            ]
        ),

        // MARK: 云与存储
        BrandCatalogItem(
            id: "icloud", name: "iCloud+", section: .cloud, accentHex: "#3182CE", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "ic_50", label: "iCloud+ 50GB", amount: 6.0, currency: .cny, cycle: .monthly),
                BrandPlanPreset(id: "ic_200", label: "iCloud+ 200GB", amount: 21.0, currency: .cny, cycle: .monthly),
                BrandPlanPreset(id: "ic_2t", label: "iCloud+ 2TB", amount: 68.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "aliyun", name: "阿里云", section: .cloud, accentHex: "#E86C17", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "ali_ecs", label: "轻量应用服务器", amount: 38.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "tencentcloud", name: "腾讯云", section: .cloud, accentHex: "#1E80E5", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "tc_lh", label: "轻量服务器", amount: 35.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "vultr", name: "Vultr", section: .cloud, accentHex: "#1976D2", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "vu_vps", label: "Cloud Compute", amount: 6.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "baiduwangpan", name: "百度网盘", section: .cloud, accentHex: "#2F7CF6", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "bd_svip", label: "超级会员 SVIP", amount: 25.0, currency: .cny, cycle: .monthly),
            ]
        ),

        // MARK: 通讯
        BrandCatalogItem(
            id: "chinamobile", name: "中国移动", section: .telecom, accentHex: "#1B85D6", defaultCategoryID: "comm",
            plans: [
                BrandPlanPreset(id: "cm_58", label: "移动话费套餐", amount: 58.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "chinatelecom", name: "中国电信", section: .telecom, accentHex: "#1D68C4", defaultCategoryID: "comm",
            plans: [
                BrandPlanPreset(id: "ct_102", label: "中国电信宽带", amount: 102.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "chinaunicom", name: "中国联通", section: .telecom, accentHex: "#D32F2F", defaultCategoryID: "comm",
            plans: [
                BrandPlanPreset(id: "cu_39", label: "联通流量卡", amount: 39.0, currency: .cny, cycle: .monthly),
            ]
        ),

        // MARK: 社交
        BrandCatalogItem(
            id: "telegram", name: "Telegram", section: .social, accentHex: "#2799D6", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "tg_pre", label: "Telegram Premium", amount: 4.99, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "tg_yr", label: "Telegram 年付", amount: 35.99, currency: .usd, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "discord", name: "Discord", section: .social, accentHex: "#5865F2", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "dc_nitro", label: "Discord Nitro", amount: 9.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "x", name: "X", section: .social, accentHex: "#393D45", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "x_pre", label: "X Premium", amount: 8.0, currency: .usd, cycle: .monthly),
                BrandPlanPreset(id: "x_try", label: "X 订阅 (土区)", amount: 19.40, currency: .tryLira, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "qq", name: "QQ", section: .social, accentHex: "#2486E8", defaultCategoryID: "ent",
            plans: [
                BrandPlanPreset(id: "qq_svip", label: "QQ 超级会员", amount: 20.0, currency: .cny, cycle: .monthly),
            ]
        ),

        // MARK: 效率
        BrandCatalogItem(
            id: "linear", name: "Linear", section: .productivity, accentHex: "#4E56A6", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "lin_std", label: "Linear Basic", amount: 8.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "raycast", name: "Raycast", section: .productivity, accentHex: "#E04A4A", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "rc_pro", label: "Raycast Pro", amount: 8.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "notion", name: "Notion", section: .productivity, accentHex: "#36383E", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "not_plus", label: "Notion Plus", amount: 10.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "figma", name: "Figma", section: .productivity, accentHex: "#8C54E8", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "fig_pro", label: "Figma Professional", amount: 15.0, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "microsoft365", name: "Microsoft 365", section: .productivity, accentHex: "#3868D6", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "m365_ind", label: "个人版", amount: 398.0, currency: .cny, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "adobe", name: "Adobe", section: .productivity, accentHex: "#D62828", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "ado_cc", label: "Creative Cloud", amount: 54.99, currency: .usd, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "1password", name: "1Password", section: .productivity, accentHex: "#246BCE", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "1p_ind", label: "1Password 个人", amount: 35.88, currency: .usd, cycle: .yearly),
                BrandPlanPreset(id: "1p_fam", label: "1Password 家庭", amount: 59.88, currency: .usd, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "wps", name: "WPS", section: .productivity, accentHex: "#DF3B2F", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "wps_svip", label: "WPS 超级会员", amount: 148.0, currency: .cny, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "canva", name: "Canva", section: .productivity, accentHex: "#5B5CE6", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "can_pro", label: "Canva Pro", amount: 12.99, currency: .usd, cycle: .monthly),
            ]
        ),

        // MARK: 学习
        BrandCatalogItem(
            id: "duolingo", name: "Duolingo", section: .learning, accentHex: "#58A700", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "duo_sup", label: "Super Duolingo", amount: 398.0, currency: .cny, cycle: .yearly),
            ]
        ),
        BrandCatalogItem(
            id: "weread", name: "微信读书", section: .learning, accentHex: "#2C8CE6", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "wr_m", label: "付费会员", amount: 19.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "keep", name: "Keep", section: .learning, accentHex: "#5B4A73", defaultCategoryID: "sport",
            plans: [
                BrandPlanPreset(id: "kp_m", label: "Keep 会员", amount: 19.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "zhihu", name: "知乎", section: .learning, accentHex: "#0F6BE0", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "zh_yan", label: "盐选会员", amount: 19.0, currency: .cny, cycle: .monthly),
            ]
        ),
        BrandCatalogItem(
            id: "dedao", name: "得到", section: .learning, accentHex: "#E86C17", defaultCategoryID: "sub",
            plans: [
                BrandPlanPreset(id: "dd_vip", label: "得到电子书会员", amount: 148.0, currency: .cny, cycle: .yearly),
            ]
        ),
    ]

    static let commonMerchants: [(name: String, brandID: String, categoryID: String, accentHex: String)] = [
        ("瑞幸咖啡", "luckin", "coffee", "#1D3B94"),
        ("星巴克", "starbucks", "coffee", "#00704A"),
        ("山姆会员商店", "sams", "daily", "#0C4E8C"),
        ("海底捞", "haidilao", "food", "#D92626"),
        ("盒马", "hema", "daily", "#0B8CE8"),
        ("美团", "meituan", "food", "#E0A800"),
        ("淘宝", "taobao", "shop", "#F05A1A"),
    ]

    static func item(for brandID: String?) -> BrandCatalogItem? {
        guard let brandID else { return nil }
        return allSubscriptionBrands.first { $0.id == brandID }
    }

    static func accentHex(for brandID: String?) -> String {
        if let item = item(for: brandID) {
            return item.accentHex
        }
        switch brandID {
        case "luckin": return "#1D3B94"
        case "starbucks": return "#00704A"
        case "sams": return "#0C4E8C"
        case "haidilao": return "#D92626"
        case "hema": return "#0B8CE8"
        case "meituan": return "#D69E00"
        case "taobao": return "#EE5718"
        case "cmb": return "#C73A4A"
        case "icbc": return "#52555E"
        case "alipay": return "#2B7BF0"
        case "wechat": return "#36B86C"
        case "plasma": return "#5B60C7"
        case "appstore": return "#3A8CE8"
        default: return "#B86E4B"
        }
    }
}
