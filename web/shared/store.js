/* 双端共用演示数据。只写入浏览器本地，不接任何后台。
   待确认、家长复核、补发经验与课堂勾选通过这里联动。 */
(function () {
  var KEY = 'od-ultra-demo-20261107';
  var VERSION = 1;
  var memory = null;

  function seed() {
    return {
      v: VERSION,
      profiles: {
        p3: {
          id: 'p3', name: '小星', grade: '三年级',
          heroId: 'zero', level: 6, exp: 486, expMax: 500,
          units: { chinese: true, math: true, english: true, science: true }
        },
        p4: {
          id: 'p4', name: '小舟', grade: '四年级',
          heroId: null, level: 1, exp: 0, expMax: 300,
          units: { chinese: true, math: true, english: true, science: false }
        }
      },
      pending: [
        {
          id: 'en-1', childId: 'p3', subject: '英语', unit: '第一单元 · Making friends',
          kind: 'audio', question: '朗读：Hello! My name is Xiaoxing. Nice to meet you.',
          standard: '参考文本：Hello! My name is Xiaoxing. Nice to meet you.',
          aiLabel: '初评不确定',
          aiReason: '“meet”的尾音 /t/ 未检出，整句置信度 61%。建议家长听一遍再确认。',
          helpNote: '本题未使用提示', reward: 15, status: 'pending',
          createdAt: '今天 16:42', sort: 2
        },
        {
          id: 'sc-1', childId: 'p3', subject: '科学', unit: '第一单元 · 有趣的磁铁',
          kind: 'photo', question: '把能被磁铁吸引的物体圈出来，拍照上传。',
          standard: '铁钉、回形针（能被磁铁吸引）',
          aiLabel: '初评不确定',
          aiReason: '“铜钥匙”被圈入，边线压到旁边的回形针，无法确认是否误圈。',
          helpNote: '使用提示 1 次', reward: 15, status: 'pending',
          createdAt: '今天 16:38', sort: 1
        }
      ],
      reviews: [],
      seen: { p3: true, p4: true }
    };
  }

  function normalize(state) {
    if (!state || state.v !== VERSION) return null;
    if (!state.profiles || !state.pending || !state.reviews || !state.seen) return null;
    return state;
  }

  function readStored() {
    try {
      var raw = window.localStorage.getItem(KEY);
      if (!raw) return null;
      return normalize(JSON.parse(raw));
    } catch (err) {
      return null;
    }
  }

  function load() {
    var stored = readStored();
    if (stored) {
      memory = stored;
      return stored;
    }
    if (memory) return memory;
    var fresh = seed();
    save(fresh);
    return fresh;
  }

  function save(state) {
    memory = state;
    try {
      window.localStorage.setItem(KEY, JSON.stringify(state));
    } catch (err) {
      /* 预览环境可能禁用存储：本次页面内继续使用内存副本。 */
    }
  }

  function reset() {
    memory = seed();
    try {
      window.localStorage.removeItem(KEY);
      window.localStorage.setItem(KEY, JSON.stringify(memory));
    } catch (err) {}
    return memory;
  }

  function getProfile(childId) {
    var s = load();
    return s.profiles[childId] || s.profiles.p3;
  }

  function setHero(childId, heroId) {
    var s = load();
    if (!s.profiles[childId]) return null;
    s.profiles[childId].heroId = heroId;
    save(s);
    return s.profiles[childId];
  }

  function setProgress(childId, patch) {
    var s = load();
    var p = s.profiles[childId];
    if (!p) return null;
    if (typeof patch.level === 'number') p.level = patch.level;
    if (typeof patch.exp === 'number') p.exp = patch.exp;
    if (typeof patch.expMax === 'number') p.expMax = patch.expMax;
    save(s);
    return p;
  }

  function setUnits(childId, units) {
    var s = load();
    if (!s.profiles[childId]) return null;
    s.profiles[childId].units = Object.assign({}, units);
    save(s);
    return s.profiles[childId];
  }

  function pendingFor(childId) {
    return load().pending
      .filter(function (item) { return item.childId === childId && item.status === 'pending'; })
      .sort(function (a, b) { return b.sort - a.sort; });
  }

  function processedFor(childId) {
    return load().pending
      .filter(function (item) { return item.childId === childId && item.status !== 'pending'; })
      .sort(function (a, b) { return b.sort - a.sort; });
  }

  function getPending(itemId) {
    var list = load().pending;
    for (var i = 0; i < list.length; i += 1) {
      if (list[i].id === itemId) return list[i];
    }
    return null;
  }

  function addPending(item) {
    var s = load();
    var existing = null;
    for (var i = 0; i < s.pending.length; i += 1) {
      if (s.pending[i].id === item.id) existing = s.pending[i];
    }
    if (existing) {
      if (existing.status === 'pending') {
        existing.helpNote = item.helpNote || existing.helpNote;
      }
      save(s);
      return existing;
    }
    s.pending.push(item);
    save(s);
    return item;
  }

  function decide(itemId, decision) {
    var s = load();
    var item = null;
    for (var i = 0; i < s.pending.length; i += 1) {
      if (s.pending[i].id === itemId) item = s.pending[i];
    }
    if (!item) return { ok: false, reason: 'missing' };
    if (item.status !== 'pending') return { ok: false, reason: 'processed', item: item };

    item.status = decision === 'correct' ? 'confirmed' : 'rejected';
    item.decision = decision;
    item.decidedAt = '刚刚';

    var gained = 0;
    var leveled = false;
    if (decision === 'correct') {
      gained = item.reward || 15;
      var profile = s.profiles[item.childId];
      if (profile) {
        profile.exp += gained;
        while (profile.exp >= profile.expMax) {
          profile.exp -= profile.expMax;
          profile.level += 1;
          profile.expMax += 60;
          leveled = true;
        }
      }
      item.awarded = true;
      item.awardedExp = gained;
    }

    s.reviews.push({
      id: item.id,
      childId: item.childId,
      decision: decision,
      exp: gained,
      at: Date.now()
    });
    s.seen[item.childId] = false;
    save(s);
    return { ok: true, item: item, exp: gained, leveled: leveled };
  }

  function getReview(childId) {
    var s = load();
    var list = s.reviews.filter(function (r) { return r.childId === childId; });
    var correct = 0;
    var wrong = 0;
    var exp = 0;
    list.forEach(function (r) {
      if (r.decision === 'correct') { correct += 1; exp += r.exp; }
      else { wrong += 1; }
    });
    return { total: list.length, correct: correct, wrong: wrong, exp: exp, unseen: !s.seen[childId] };
  }

  function markReviewSeen(childId) {
    var s = load();
    s.seen[childId] = true;
    save(s);
  }

  window.DemoStore = {
    KEY: KEY,
    load: load,
    save: save,
    reset: reset,
    getProfile: getProfile,
    setHero: setHero,
    setProgress: setProgress,
    setUnits: setUnits,
    pendingFor: pendingFor,
    processedFor: processedFor,
    getPending: getPending,
    addPending: addPending,
    decide: decide,
    getReview: getReview,
    markReviewSeen: markReviewSeen
  };
})();
