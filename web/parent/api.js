// 家长端数据源：直接读后端，形状与原型 DemoStore 保持一致，parent.js 不用改判断逻辑。
// shortcut: 地址写死同源 8000 端口；部署到 ultraman.fdeline.com 时改成同域反代路径。
const API_BASE = location.hostname === 'localhost' || location.hostname === '127.0.0.1'
  ? 'http://127.0.0.1:8000'
  : '/api';

const SUBJECT_KEYS = ['math', 'chinese', 'english', 'science'];

// 2026 秋季首批内容：只开放第一单元
const UNIT_LABELS = {
  p3: {
    chinese: '第一单元 · 第 1–3 课',
    math: '第一单元 · 观察物体',
    english: '第一单元 · Making friends',
    science: '第一单元 · 有趣的磁铁',
  },
  p4: {
    chinese: '第一单元 · 第 1–3 课',
    math: '第一单元 · 万以上数的认识',
    english: '第一单元 · Helping at home',
    science: '第一单元 · 动植物的繁殖',
  },
};

const SUBJECT_NAMES = { math: '数学', chinese: '语文', english: '英语', science: '科学' };

async function api(path, options) {
  const resp = await fetch(API_BASE + path, {
    headers: { 'Content-Type': 'application/json' },
    ...options,
  });
  if (!resp.ok) {
    const detail = await resp.text().catch(() => '');
    throw new Error(`${resp.status} ${detail.slice(0, 120)}`);
  }
  return resp.json();
}

function setConnected(ok, hint) {
  const badge = document.getElementById('conn-badge');
  if (!badge) return;
  badge.textContent = ok ? '已连接' : '连不上后端';
  badge.style.color = ok ? '' : 'var(--p-danger, #c63748)';
  badge.title = hint || '';
}

// 与原型 UNITS[childId][subject] 同形：{ unit, note }
function unitLabel(childId) {
  const map = UNIT_LABELS[childId] || {};
  const out = {};
  for (const key of SUBJECT_KEYS) {
    const label = map[key] || '第一单元';
    out[key] = { unit: label, note: label.split(' · ').pop() };
  }
  return out;
}

// parent.js 期望的 record 形状，字段名照拷原型
function toRecord(childId, item, index) {
  const mode = item.outcome === 'wrong' ? 'wrong' : item.outcome;
  return {
    id: `${childId}-${item.question_id}`,
    childId,
    subjectKey: item.subject,
    time: '',
    sort: 1000 - index,
    title: item.review_point || item.title,
    question: item.title,
    unit: item.unit,
    mode,
    result: item.outcome === 'wrong' ? 'wrong' : 'correct',
    exp: 0,
    answer: '',
    // 正确答案不下发，家长端只显示题干和媒体
    standard: '',
    help: item.help_used ? '使用过提示' : '本题未使用提示',
    review: item.outcome !== 'independent',
    ai: item.outcome === 'wrong'
      ? '答错，不扣经验，已加入复习。'
      : item.outcome === 'helped'
        ? '帮助后答对，保留“需要复习”标记。'
        : '独立完成，回答正确。经验只记录训练进度，不代表掌握程度。',
  };
}

const MEDIA_LABELS = { audio: '英语 · 录音', photo: '科学 · 照片' };

function isToday(d) {
  const now = new Date();
  return d.toDateString() === now.toDateString();
}

// 复核时间可能不是当天，所以不能一律写「今天」
function fmtTime(iso) {
  if (!iso) return '';
  const d = new Date(iso);
  if (isNaN(d)) return '';
  const hh = String(d.getHours()).padStart(2, '0');
  const mm = String(d.getMinutes()).padStart(2, '0');
  if (isToday(d)) return `今天 ${hh}:${mm}`;
  return `${d.getMonth() + 1}月${d.getDate()}日 ${hh}:${mm}`;
}

// 后端 media_attempts → parent.js 的 pendingItem 形状
function toPendingItem(childId, item) {
  return {
    id: `${childId}-${item.question_id}`,
    kind: item.media_kind,
    status: item.status === 'pending' ? 'pending' : item.status === 'confirmed_correct' ? 'confirmed' : 'rejected',
    attemptId: item.id,
    decision: item.status === 'confirmed_correct' ? 'correct' : item.status === 'confirmed_wrong' ? 'wrong' : null,
    subject: SUBJECT_NAMES[item.subject] || item.subject,
    subjectKey: item.subject,
    question: item.stem || '',
    unit: item.unit || '',
    helpUsed: !!item.help_used,
    aiReason: '初评不确定，需要家长听录音或看照片后确认。',
    createdAt: fmtTime(item.created_at),
    reviewedAt: fmtTime(item.reviewed_at),
    reward: item.reward || 0,
    awardedExp: item.reward || 0,
    mediaRef: item.media_ref,
  };
}

const ApiStore = {
  cache: { profiles: [], overview: {}, records: {}, pending: {}, processed: {} },

  async loadAll() {
    const profiles = await api('/profiles');
    this.cache.profiles = profiles;
    for (const p of profiles) {
      const overview = await api(`/profiles/${p.id}/overview`);
      this.cache.overview[p.id] = overview;
      this.cache.records[p.id] = overview.records.map((item, i) => toRecord(p.id, item, i));
      const [pending, processed] = await Promise.all([
        api(`/profiles/${p.id}/media/pending`),
        api(`/profiles/${p.id}/media/processed`),
      ]);
      this.cache.pending[p.id] = pending.map((item) => toPendingItem(p.id, item));
      this.cache.processed[p.id] = processed.map((item) => toPendingItem(p.id, item));
      this.attachPending(p.id);
    }
    setConnected(true);
    return profiles;
  },

  // 待确认项挂到同 id 的 record 上，detail 页才能按 id 打开并渲染媒体
  attachPending(childId) {
    const records = this.cache.records[childId] || [];
    const byId = {};
    for (const item of [...(this.cache.pending[childId] || []), ...(this.cache.processed[childId] || [])]) {
      byId[item.id] = item;
    }
    for (const r of records) {
      const item = byId[r.id];
      if (!item) continue;
      r.pendingItem = item;
      // 待确认不是答错：徽标和概况都按 pending 显示
      if (item.status === 'pending') {
        r.mode = 'pending';
        r.result = 'pending';
      }
    }
  },

  fallback() {
    // 后端连不上时退回原型里的演示档案，至少能看界面
    this.cache.profiles = [
      { id: 'p3', name: '小星', grade: '三年级', level: 6, exp: 486, expMax: 500, monsterHp: 100,
        units: { math: true, chinese: true, english: true, science: true } },
      { id: 'p4', name: '小舟', grade: '四年级', level: 1, exp: 0, expMax: 300, monsterHp: 100,
        units: { math: true, chinese: true, english: true, science: false } },
    ];
    this.cache.overview = {};
    this.cache.records = { p3: [], p4: [] };
    this.cache.pending = { p3: [], p4: [] };
    this.cache.processed = { p3: [], p4: [] };
    setConnected(false, '后端未启动，显示空档案');
    return this.cache.profiles;
  },

  getProfile(childId) {
    const p = this.cache.profiles.find((x) => x.id === childId);
    if (!p) return { id: childId, name: '', grade: '', units: {}, level: 1, exp: 0, expMax: 300, monsterHp: 100 };
    return {
      ...p,
      expMax: p.exp_max ?? p.expMax,
      monsterHp: p.monster_hp ?? p.monsterHp,
    };
  },

  recordsFor(childId) {
    return this.cache.records[childId] || [];
  },

  overviewFor(childId) {
    return this.cache.overview[childId] || null;
  },

  unitLabel,

  async setUnits(childId, units) {
    const body = { units };
    const p = await api(`/profiles/${childId}/units`, { method: 'PUT', body: JSON.stringify(body) });
    const idx = this.cache.profiles.findIndex((x) => x.id === childId);
    if (idx >= 0) this.cache.profiles[idx] = p;
    setConnected(true);
    return p;
  },

  async review(childId, attemptId, decision) {
    const item = await api(`/profiles/${childId}/media/${attemptId}/review`, {
      method: 'POST',
      body: JSON.stringify({ decision }),
    });
    // 复核会改经验、概况计数与待确认列表，四处缓存统一重取一次
    const [overview, pending, processed] = await Promise.all([
      api(`/profiles/${childId}/overview`),
      api(`/profiles/${childId}/media/pending`),
      api(`/profiles/${childId}/media/processed`),
    ]);
    this.cache.overview[childId] = overview;
    this.cache.records[childId] = overview.records.map((x, i) => toRecord(childId, x, i));
    this.cache.pending[childId] = pending.map((x) => toPendingItem(childId, x));
    this.cache.processed[childId] = processed.map((x) => toPendingItem(childId, x));
    this.attachPending(childId);
    const idx = this.cache.profiles.findIndex((x) => x.id === childId);
    if (idx >= 0) this.cache.profiles[idx] = await api(`/profiles/${childId}`);
    setConnected(true);
    return item;
  },

  pendingFor(childId) { return this.cache.pending[childId] || []; },
  processedFor(childId) { return this.cache.processed[childId] || []; },
};

window.ApiStore = ApiStore;
