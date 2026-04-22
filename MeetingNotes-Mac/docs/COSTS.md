# 💰 Chi phí triển khai MeetingNotes

Phân tích chi phí theo **3 quy mô**: Dev/Test → Beta (100 users) → Production (1000+ users).
Số liệu tính đến Q2/2026, tỷ giá tham chiếu 1 USD ≈ 25,000 VND.

---

## Mục lục

1. [App Distribution (fixed)](#1--app-distribution-fixed)
2. [Claude API (variable — chi phí chính!)](#2--claude-api-variable--chi-phí-chính)
3. [Transcription](#3--transcription)
4. [Backend / Storage](#4--backend--storage)
5. [Miscellaneous](#5--miscellaneous)
6. [Tổng hợp theo kịch bản thực tế](#-tổng-hợp-theo-kịch-bản-thực-tế)
7. [Đề xuất tối ưu chi phí](#-đề-xuất-tối-ưu-chi-phí)
8. [Hidden costs cần nhớ](#️-hidden-costs-cần-nhớ)

---

## 1. 📱 App Distribution (fixed)

| Mục | Chi phí | Bắt buộc? |
|---|---|---|
| **Apple Developer Program** | $99/năm (~2.4M VND) | ✅ bắt buộc nếu publish App Store |
| **Code signing cert** | Free (có trong Apple Dev) | — |
| **Test trên device riêng** | Free (signing với free tier) | Alternative |

> **Ghi chú:** Mac app có thể distribute qua **Notarization (free)** không cần App Store, chỉ cần Developer account.

---

## 2. 🤖 Claude API (variable — chi phí chính!)

### Pricing Claude Sonnet 4.5 (tính đến 2026)
- **Input:** $3 / 1M tokens
- **Output:** $15 / 1M tokens

### Tính 1 meeting trung bình (30 phút họp)

| Bước | Tokens | Chi phí |
|---|---|---|
| Transcript input | ~5,000 tokens | $0.015 |
| Output summary | ~500 tokens | $0.0075 |
| **Total 1 meeting** | | **~$0.02 (~500 VND)** |

### Theo quy mô:

| Quy mô | Meetings/tháng | Chi phí Claude/tháng |
|---|---|---|
| Solo developer test | 20 | ~$0.4 (~10k VND) |
| Beta 100 users × 10 meetings | 1,000 | ~$20 (~500k VND) |
| Production 1,000 users × 10 | 10,000 | ~$200 (~5M VND) |
| Enterprise 10,000 users | 100,000 | ~$2,000 (~50M VND) |

### 💡 Tiết kiệm Claude costs:

- **Prompt caching** (90% off input): $0.30/1M cached → giảm ~70% cost
- Dùng **Haiku 4.5** thay Sonnet: rẻ hơn **6–10 lần** cho task summarize đơn giản
- **Batch API** (async, 24h): giảm 50%
- **User tự bring API key (BYOK)**: chuyển chi phí cho user

---

## 3. 🎤 Transcription

### Option A: Apple Speech Framework
- **Chi phí: $0** (on-device, không gọi server)
- ✅ Recommend cho cost-effective MVP

### Option B: VibeVoice-ASR self-hosted GPU

**Mua server (rent 24/7):**

| Provider | GPU | Giá/giờ | Giá/tháng (24/7) |
|---|---|---|---|
| AWS `g4dn.xlarge` | T4 16GB | $0.526 | ~$380 (~9.5M VND) |
| AWS `g5.xlarge` | A10G 24GB | $1.006 | ~$730 |
| GCP `n1 + T4` | T4 16GB | ~$0.35 | ~$250 |
| RunPod | RTX 4090 | $0.44 | ~$320 |
| Vast.ai (cheap) | RTX 3090 | $0.20–0.30 | ~$150–220 |
| Lambda Labs | H100 | $2.49 | ~$1,800 |

**Serverless (trả theo request):**

| Provider | Model | Giá/phút audio |
|---|---|---|
| Replicate | WhisperX | ~$0.006/min |
| Modal.com | Custom (VibeVoice) | ~$0.01/min |
| HuggingFace Inference | OpenAI Whisper | ~$0.004/min |
| OpenAI Whisper API | whisper-1 | $0.006/min |

### Option C: Cloud ASR APIs (dễ nhất, không cần host)

| Provider | Price |
|---|---|
| **OpenAI Whisper API** | $0.006/phút → 30 phút = $0.18 (~4.5k VND) |
| **AssemblyAI** | $0.37/giờ → 30 phút = $0.19 |
| **Deepgram Nova-2** | $0.0043/phút (rẻ nhất) → 30 phút = $0.13 |
| **Google Cloud STT** | $0.024/phút → 30 phút = $0.72 |

---

## 4. ☁️ Backend / Storage

App hiện tại là **local-only** → chi phí **$0**. Nếu muốn sync đa device:

| Service | Free tier | Paid |
|---|---|---|
| **iCloud Drive** (CloudKit) | 5 GB free | $0.99/tháng 50GB |
| **Supabase** | 500MB DB + 1GB storage | $25/tháng Pro |
| **Firebase** | 1GB storage + 50k reads/day | Pay as go |
| **Cloudflare R2** | 10GB free | $0.015/GB |

### Dung lượng 1 meeting 30 phút
- Audio WAV 16kHz mono: ~60MB (không nén) / ~5MB MP3
- Transcript + summary: <10KB
- → 1 user × 10 meetings/tháng ≈ 50–600MB

---

## 5. 🌐 Miscellaneous

| Mục | Chi phí/năm |
|---|---|
| Domain (.com) | ~$12 |
| Landing page (Vercel/Netlify) | Free tier đủ dùng |
| Support email (Google Workspace) | $72 |
| Analytics (PostHog free) | Free tier |
| Crash reporting (Sentry free) | Free tier 5k events |

---

## 📊 Tổng hợp theo kịch bản thực tế

### Kịch bản 1: Personal / Dev test

```
Apple Dev:             $99/năm
Claude API (test):     ~$5/tháng   (tự test 50–100 meetings)
ASR:                   $0 (Apple Speech)
Server:                $0 (local Mac)
Storage:               $0 (local)
─────────────────────────────────
Total:                 ~$108/năm (~2.7M VND)
```

### Kịch bản 2: Beta 100 users (free app)

```
Apple Dev:             $99/năm
Claude Haiku (cached): ~$10/tháng  → $120/năm
ASR:                   $0 (Apple Speech)
Analytics:             $0
Landing page:          $0
Domain:                $12/năm
─────────────────────────────────
Total:                 ~$230/năm (~5.7M VND)
```

### Kịch bản 3: Production 1,000 paid users ($5/tháng)

```
Revenue:               $5,000/tháng  (assume 1000 paying)
─────────────────────────────────
Apple (30% fee):       -$1,500/tháng (hoặc Stripe 3% = $150)
Claude Sonnet+cache:   -$60/tháng
VibeVoice GPU (opt):   -$220/tháng (RTX 3090 Vast.ai)
Supabase Pro:          -$25/tháng
Cloudflare R2:         -$10/tháng
Domain + email:        -$7/tháng
Sentry Pro:            -$26/tháng
─────────────────────────────────
Costs:                 ~$350–1,850/tháng
Net profit:            ~$3,150–4,650/tháng
```

### Kịch bản 4: Enterprise scale 10,000 users

```
Claude API:            ~$2,000/tháng (nếu không cache)
                       ~$600/tháng  (với prompt caching + Haiku cho simple notes)
GPU cluster (3×A100):  ~$6,000/tháng
Backend infra:         ~$500/tháng
─────────────────────────────────
Total:                 ~$7,000–9,000/tháng
```

---

## 🎯 Đề xuất tối ưu chi phí

### MVP stage (0-1k users)

1. ✅ **Apple Speech only** — không dùng VibeVoice-ASR
2. ✅ **Claude Haiku 4.5** cho summarize (rẻ hơn 7x Sonnet)
3. ✅ **Prompt caching** system prompt → giảm 70% input cost
4. ✅ **BYOK (Bring Your Own Key)** — user tự paste Anthropic key → bạn chỉ tốn Apple Dev $99
5. ✅ Local storage only, không backend

→ **Break-even chỉ với ~20 paying users** ($5/tháng × 20 = $100)

### Scale stage (1k–10k users)

- Chuyển sang **Anthropic Batch API** (50% off)
- Self-host VibeVoice-ASR chỉ cho **Pro tier** users (upsell)
- Cache **common summaries patterns** để giảm API calls

### Enterprise

- Deal trực tiếp với Anthropic → volume discount
- Multi-region GPU (chỉ dùng off-peak)
- On-prem deployment cho customers lớn

---

## ⚠️ Hidden costs cần nhớ

1. **Apple 30% fee** nếu subscribe qua In-App Purchase
2. **VAT** 10% ở VN khi bán app
3. **Network egress** — AWS tính $0.09/GB outgoing
4. **Free tier abuse** — whale users 1000 meetings/tháng → 1 người tốn $20 Claude
5. **Customer support** — 1 người = ~1 giờ/tuần/100 users
6. **Rate limits Anthropic** — tier càng cao càng đắt để unlock

> **Recommendation:** Start với **BYOK model** cho giai đoạn đầu → zero variable cost, scale tự nhiên khi có revenue.

---

## 📈 Pricing strategy gợi ý

| Tier | Giá | Bao gồm |
|---|---|---|
| **Free** | $0 | Apple Speech + Claude Haiku, 5 meetings/tháng |
| **Pro** | $5.99/tháng | Unlimited meetings, Claude Sonnet, iCloud sync |
| **Team** | $15/user/tháng | VibeVoice-ASR (speaker diarization), shared workspace |
| **Enterprise** | Contact sales | On-prem, SSO, custom retention |

### Break-even analysis

```
Fixed costs/tháng:  ~$50 ($99 Apple/12 + domain + tools)
Variable/user:      ~$0.30 (Claude Haiku + infra)

Free tier:     Cost ~$0.30/user → subsidize bằng Pro users
Pro $5.99:     Margin ~$5.50/user sau Apple/Stripe fee
Team $15:      Margin ~$13/user

→ Cần 10 Pro users hoặc 4 Team users để cover fixed costs
```

---

## 🔗 Tài liệu liên quan

- [README.md](../README.md) — Cài đặt và chạy app
- [PLAN.md](../../MeetingNotes-iOS/PLAN.md) — Architecture & roadmap
- [Anthropic Pricing](https://www.anthropic.com/pricing) — Giá Claude API cập nhật
- [Apple Developer Program](https://developer.apple.com/programs/) — Đăng ký Apple Dev

---

*Last updated: 2026-04 | Prices and tiers may change — verify with providers before budgeting.*
