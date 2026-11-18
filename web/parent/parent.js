(function () {
  'use strict';

  var qs = function (sel, root) { return (root || document).querySelector(sel); };
  var qsa = function (sel, root) { return Array.prototype.slice.call((root || document).querySelectorAll(sel)); };
  var icon = function (name, size) { return window.ODIcons.icon(name, size || 16); };
  var store = window.ApiStore;

  var SUBJECTS = {
    math: { name: '数学', icon: 'calc' },
    chinese: { name: '语文', icon: 'book' },
    english: { name: '英语', icon: 'globe' },
    science: { name: '科学', icon: 'flask' }
  };

  var UNITS = {
    p3: {
      chinese: { unit: '第一单元 · 第 1–3 课', note: '第 1–3 课及配套栏目' },
      math: { unit: '第一单元 · 观察物体', note: '观察物体' },
      english: { unit: '第一单元 · Making friends', note: 'Making friends' },
      science: { unit: '第一单元 · 有趣的磁铁', note: '有趣的磁铁' }
    },
    p4: {
      chinese: { unit: '第一单元 · 第 1–3 课', note: '第 1–3 课及配套栏目' },
      math: { unit: '第一单元 · 万以上数的认识', note: '万以上数的认识' },
      english: { unit: '第一单元 · Helping at home', note: 'Helping at home' },
      science: { unit: '第一单元 · 动植物的繁殖', note: '动植物的繁殖' }
    }
  };

  var S = {
    activeChild: 'p3',
    activeTab: 'overview',
    detailId: null,
    previousTab: 'overview',
    previousScroll: 0,
    submitState: 'idle',
    submitDecision: null,
    submitAttemptId: null,
    confirmFailures: 0,
    draftUnits: null,
    originalUnits: null,
    progressDirty: false,
    progressSaved: false,
    saveResult: null,
    saving: false,
    focusDecision: false,
    toastTimer: null,
    loaded: false
  };

  function profile() { return store.getProfile(S.activeChild); }
  function fmtChild() { var p = profile(); return p.name + ' · ' + p.grade; }
  function childName() { return profile().name; }
  function escapeHtml(value) {
    return String(value == null ? '' : value)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }
  function toast(message) {
    var el = qs('#p-toast');
    if (!el) return;
    el.textContent = message;
    el.hidden = false;
    clearTimeout(S.toastTimer);
    S.toastTimer = setTimeout(function () { el.hidden = true; }, 2800);
  }

  /* ---------- records ---------- */
  function allRecords(childId) {
    return store.recordsFor(childId);
  }

  function recordById(id) {
    var list = allRecords(S.activeChild);
    for (var i = 0; i < list.length; i += 1) if (list[i].id === id) return list[i];
    return null;
  }

  function statusChip(record) {
    if (record.mode === 'pending') return '<span class="p-chip p-chip--pending">' + icon('clock', 12) + '待确认</span>';
    if (record.pendingItem && record.pendingItem.status === 'confirmed') return '<span class="p-chip p-chip--confirmed">' + icon('check', 12) + '已确认答对</span>';
    if (record.pendingItem && record.pendingItem.status === 'rejected') return '<span class="p-chip p-chip--wrong">' + icon('x', 12) + '已确认答错</span>';
    if (record.mode === 'helped') return '<span class="p-chip p-chip--helped">' + icon('lifebuoy', 12) + '帮助后完成</span>';
    if (record.result === 'wrong') return '<span class="p-chip p-chip--wrong">' + icon('x', 12) + '答错</span>';
    return '<span class="p-chip p-chip--independent">' + icon('check', 12) + '独立完成</span>';
  }

  function reviewItems(records) {
    var list = [];
    records.forEach(function (r) {
      if (r.review) list.push({
        recordId: r.id, icon: r.mode === 'helped' ? 'lifebuoy' : 'rotate',
        title: SUBJECTS[r.subjectKey].name + ' · ' + (r.reviewNote || r.title),
        sub: r.mode === 'helped' ? '帮助后答对，保留复习标记' : '答错，已加入复习'
      });
    });
    return list;
  }

  /* ---------- overview ---------- */
  function renderOverview() {
    var p = profile();
    var records = allRecords(S.activeChild);
    var pendingItems = store.pendingFor(S.activeChild);
    var sub = qs('#overview-sub');
    if (sub) sub.textContent = p.name + ' · ' + p.grade + ' · 今天';
    var body = qs('#overview-body');
    if (!body) return;
    // 只有媒体作答（还没进 records 的待确认）也要显示概况，不能退化成空状态
    if (!records.length && !pendingItems.length) {
      body.innerHTML = '<div class="p-empty">' + icon('chart', 26) +
        '<h2>今天还没有练习记录</h2>' +
        '<p>孩子完成一轮训练后，这里会出现学习时间、四科进度和需要复习的题。</p>' +
        '<button class="p-btn p-btn--secondary" type="button" data-act="go-progress">查看课堂进度</button></div>';
      return;
    }
    // 以后端待确认列表为准，避免与 records 去重口径不一致导致数字对不上
    var pendingCount = pendingItems.length;
    var independent = records.filter(function (r) { return r.mode === 'independent' && r.result === 'correct'; }).length;
    var helped = records.filter(function (r) { return r.mode === 'helped' && r.result === 'correct'; }).length;
    var wrong = records.filter(function (r) { return r.result === 'wrong'; }).length;
    var overview = store.overviewFor(S.activeChild);
    var minutes = overview && typeof overview.study_minutes === 'number' ? overview.study_minutes : null;
    var reviews = reviewItems(records);

    var bySubject = {};
    ['math', 'chinese', 'english', 'science'].forEach(function (key) {
      bySubject[key] = records.filter(function (r) { return r.subjectKey === key; });
    });

    var subjectCards = ['math', 'chinese', 'english', 'science'].map(function (key) {
      var items = bySubject[key];
      var pend = items.filter(function (r) { return r.mode === 'pending'; }).length;
      var pendFromList = pendingItems.filter(function (i) { return i.subjectKey === key || SUBJECTS[key].name === i.subject; }).length;
      if (pendFromList > pend) pend = pendFromList;
      var bad = items.filter(function (r) { return r.result === 'wrong'; }).length;
      var ok = items.filter(function (r) { return r.result === 'correct'; }).length;
      var statusClass = pend ? 'pending' : (bad ? 'wrong' : (items.some(function (r) { return r.mode === 'helped'; }) ? 'helped' : (ok ? 'ok' : 'muted')));
      var statusText = !items.length ? '暂无记录' : (pend ? '待确认 ' + pend : (bad ? '答错 ' + bad : (ok ? ok + ' 答对' : '已练习')));
      var unit = store.unitLabel(S.activeChild)[key];
      return '<div class="p-subject-card">' +
        '<span class="sc-head"><span class="sc-icon">' + icon(SUBJECTS[key].icon, 16) + '</span><span class="sc-name">' + SUBJECTS[key].name + '</span></span>' +
        '<span class="sc-unit">' + escapeHtml(unit.unit) + '</span>' +
        '<span class="sc-foot"><span class="sc-count"><strong>' + items.length + '</strong> 题</span>' +
        '<span class="p-mini-status p-mini-status--' + statusClass + '"><span class="status-dot"></span>' + statusText + '</span></span>' +
        '</div>';
    }).join('');

    var reviewRows = reviews.map(function (r) {
      return '<button class="p-review-item" type="button" data-record="' + r.recordId + '">' +
        icon(r.icon, 16) +
        '<span class="ri-text"><strong>' + escapeHtml(r.title) + '</strong><span>' + escapeHtml(r.sub) + '</span></span>' +
        icon('chevron-right', 15) +
        '</button>';
    }).join('');

    var recentRows = records.map(function (r) {
      return '<button class="p-row" type="button" data-record="' + r.id + '">' +
        '<span class="row-icon">' + icon(SUBJECTS[r.subjectKey].icon, 18) + '</span>' +
        '<span class="row-text"><span class="row-title">' + escapeHtml(SUBJECTS[r.subjectKey].name + ' · ' + r.title) + '</span>' +
        '<span class="row-sub">' + escapeHtml(r.unit || store.unitLabel(S.activeChild)[r.subjectKey].unit) + '</span></span>' +
        '<span class="row-right">' + statusChip(r) + '<span class="row-time">' + escapeHtml(r.time) + '</span></span>' +
        '</button>';
    }).join('');

    var pendingCallout = pendingCount ? '<div class="p-pending-callout">' + icon('clock', 18) +
      '<span class="pc-text"><strong>' + pendingCount + ' 条答案需要你看一眼</strong><span>初评不确定，暂不计错或判定掌握</span></span>' +
      '<button type="button" data-act="go-pending">去确认</button></div>' : '';

    body.innerHTML =
      '<div class="p-stat-strip">' +
        '<div class="p-stat"><span class="num">' + (minutes == null ? '—' : minutes) + '<span class="unit">分钟</span></span><span class="label">今日学习</span></div>' +
        '<div class="p-stat"><span class="num">' + records.length + '<span class="unit">题</span></span><span class="label">今日作答</span></div>' +
        '<div class="p-stat"><span class="num">' + pendingCount + '<span class="unit">条</span></span><span class="label">待确认</span></div>' +
      '</div>' +
      pendingCallout +
      '<section class="p-section"><div class="p-section-head"><h2>完成方式</h2><span class="meta">来自本机后端</span></div>' +
        '<div class="p-mode-row">' +
          '<div class="p-mode p-mode--independent"><span class="top">' + icon('check-circle', 14) + '独立完成</span><span class="num">' + independent + '</span><span class="sub">独立答对</span></div>' +
          '<div class="p-mode p-mode--helped"><span class="top">' + icon('lifebuoy', 14) + '帮助后完成</span><span class="num">' + helped + '</span><span class="sub">保留复习标记</span></div>' +
          '<div class="p-mode p-mode--pending"><span class="top">' + icon('clock', 14) + '待确认</span><span class="num">' + pendingCount + '</span><span class="sub">尚未判定</span></div>' +
        '</div>' +
        (wrong ? '<p class="p-wrong-note">' + icon('rotate', 14) + '另有 ' + wrong + ' 题答错，不扣经验，已加入复习。</p>' : '') +
      '</section>' +
      '<section class="p-section"><div class="p-section-head"><h2>四科今日完成</h2><span class="meta">按题目统计</span></div><div class="p-subject-grid">' + subjectCards + '</div></section>' +
      '<section class="p-section"><div class="p-section-head"><h2>需要复习</h2><span class="meta">其中答错 ' + wrong + ' 题</span></div>' +
        (reviewRows ? '<div class="p-review-list">' + reviewRows + '</div>' : '<div class="p-empty"><p>今天没有需要复习的知识点。</p></div>') +
      '</section>' +
      '<section class="p-section"><div class="p-section-head"><h2>最近练习</h2><span class="meta">共 ' + records.length + ' 条</span></div><div class="p-list">' + recentRows + '</div></section>';
  }

  /* ---------- progress ---------- */
  function ensureDraft() {
    if (!S.draftUnits) {
      S.draftUnits = Object.assign({}, profile().units);
      S.originalUnits = Object.assign({}, profile().units);
    }
  }
  function resetDraft() {
    S.draftUnits = Object.assign({}, profile().units);
    S.originalUnits = Object.assign({}, profile().units);
    S.progressDirty = false;
    S.progressSaved = false;
    S.saving = false;
    S.saveResult = null;
  }

  function renderProgress() {
    ensureDraft();
    var body = qs('#progress-body');
    if (!body) return;
    var checked = ['chinese', 'math', 'english', 'science'].filter(function (k) { return S.draftUnits[k]; });
    var units = store.unitLabel(S.activeChild);
    var emptyAll = checked.length === 0;
    var cards = ['math', 'chinese', 'english', 'science'].map(function (key) {
      var on = !!S.draftUnits[key];
      var u = units[key];
      return '<label class="p-unit-card' + (on ? '' : ' is-off') + '" data-unit-card="' + key + '">' +
        '<input type="checkbox" data-subject="' + key + '"' + (on ? ' checked' : '') + '>' +
        '<span class="p-unit-head">' +
          '<span class="row-icon">' + icon(SUBJECTS[key].icon, 18) + '</span>' +
          '<span class="ut-text"><strong>' + SUBJECTS[key].name + '</strong><span>第一单元</span></span>' +
          '<span class="p-check" aria-hidden="true">' + icon('check', 16) + '</span>' +
        '</span>' +
        '<span class="unit-line">' + u.note + '</span>' +
        '<span class="unit-state' + (on ? '' : ' unit-state--off') + '">' + (on ? '已勾选 · 会进入之后训练的出题范围' : '未勾选 · 本次训练不出题') + '</span>' +
        '<span class="unit-locked">' + icon('lock', 12) + '第二单元 · 首批内容未开放</span>' +
      '</label>';
    }).join('');

    var emptyBlock = emptyAll ? '<div class="p-empty-units">' +
      '<span class="eu-head">' + icon('alert', 15) + '还没有勾选任何单元</span>' +
      '<p>孩子进入训练时会看到“请家长设置已学单元”的提示。零选择是否允许保存仍需产品确认；本原型暂不允许保存。</p>' +
      '</div>' : '';

    var result = '';
    if (S.saveResult) {
      result = '<div class="p-save-result">' + icon('check-circle', 18) +
        '<span class="sr-text"><strong>已保存</strong><span>之后的训练只会从已勾选单元出题。</span></span></div>' +
        '<div class="p-impact"><strong>本轮变更：</strong>' + S.saveResult + '<br>未勾选的科目，孩子端会显示“家长尚未勾选 · 本次不出题”。</div>';
    }

    body.innerHTML = result + emptyBlock + '<div class="p-unit-list">' + cards + '</div>';
    renderSavebar(checked.length);
    var state = qs('#save-state');
    if (state) state.innerHTML = '<p class="p-footnote">保存后，下一轮训练的题目范围会按新的勾选更新。语文、数学、英语、科学分别保存。</p>';
  }

  function renderSavebar(checkedCount) {
    var bar = qs('#savebar');
    var app = qs('#p-app');
    var btn = qs('#save-progress');
    var count = qs('#savebar-count');
    if (!bar || !btn || !count) return;
    var visible = S.activeTab === 'progress';
    bar.hidden = !visible;
    app.classList.toggle('has-savebar', visible);
    if (!visible) return;
    count.textContent = '已勾选 ' + checkedCount + ' 个单元';
    btn.disabled = S.saving || checkedCount === 0 || (S.progressSaved && !S.progressDirty);
    if (S.saving) btn.textContent = '保存中…';
    else if (S.progressSaved && !S.progressDirty) btn.textContent = '已保存';
    else btn.textContent = '保存课堂进度';
  }

  function toggleUnit(key, on, focusKey) {
    ensureDraft();
    S.draftUnits[key] = on;
    S.progressDirty = true;
    S.progressSaved = false;
    S.saveResult = null;
    renderProgress();
    var input = qs('input[data-subject="' + (focusKey || key) + '"]');
    if (input) input.focus({ preventScroll: true });
  }

  function saveProgress() {
    ensureDraft();
    var checked = ['chinese', 'math', 'english', 'science'].filter(function (k) { return S.draftUnits[k]; });
    if (!checked.length || S.saving) return;
    S.saving = true;
    renderSavebar(checked.length);
    var changes = [];
    ['chinese', 'math', 'english', 'science'].forEach(function (key) {
      if (!!S.originalUnits[key] !== !!S.draftUnits[key]) {
        changes.push(SUBJECTS[key].name + (S.draftUnits[key] ? ' 已勾选' : ' 已取消勾选'));
      }
    });
    var payload = {};
    ['chinese', 'math', 'english', 'science'].forEach(function (key) {
      payload[key] = !!S.draftUnits[key];
    });
    store.setUnits(S.activeChild, payload).then(function () {
      S.originalUnits = Object.assign({}, S.draftUnits);
      S.progressDirty = false;
      S.progressSaved = true;
      S.saving = false;
      S.saveResult = changes.length ? changes.join('；') : '勾选没有变化';
      renderProgress();
      toast('课堂进度已保存。');
    }).catch(function (err) {
      S.saving = false;
      S.progressDirty = true;
      S.progressSaved = false;
      renderSavebar(checked.length);
      toast('保存失败：' + err.message);
    });
  }

  /* ---------- pending ---------- */
  function renderPending() {
    var host = qs('#pending-body');
    if (!host) return;
    var pending = store.pendingFor(S.activeChild);
    var processed = store.processedFor(S.activeChild);
    var sub = qs('#pending-sub');
    if (sub) sub.textContent = childName() + '的答案 · 初评不确定时，需要家长看一眼。';

    var list = pending.map(function (item) {
      return '<button class="p-pending-card" type="button" data-pending="' + item.id + '">' +
        '<span class="pc-top"><span class="pc-subject">' + escapeHtml(item.subject) + ' · ' + (item.kind === 'record' ? '录音' : '照片') + '</span>' +
        '<span class="pc-kind">' + icon(item.kind === 'record' ? 'mic' : 'camera', 13) + '初评不确定</span>' +
        '<span class="pc-time">' + escapeHtml(item.createdAt) + '</span></span>' +
        '<span class="pc-question">' + escapeHtml(item.question) + '</span>' +
        '<span class="pc-reason">' + escapeHtml(item.aiReason) + '</span>' +
        '<span class="pc-foot"><span class="pc-cta">' + '去确认' + icon('chevron-right', 14) + '</span>' +
        '<span class="p-chip p-chip--pending">' + icon('clock', 12) + '待确认</span></span>' +
        '</button>';
    }).join('');

    var processedHtml = processed.length ? '<h2 class="p-processed-title">已处理</h2><div class="p-list">' +
      processed.map(function (item) {
        var label = item.decision === 'correct' ? '已确认答对' : '已确认答错';
        var cls = item.decision === 'correct' ? 'p-chip--confirmed' : 'p-chip--wrong';
        var ic = item.decision === 'correct' ? 'check' : 'x';
        return '<button class="p-processed-row" type="button" data-pending="' + item.id + '">' +
          '<span class="row-text"><span class="row-title">' + escapeHtml(item.subject + ' · ' + item.question.slice(0, 18)) + '</span>' +
          '<span class="row-sub">' + (item.decision === 'correct' ? (item.awardedExp || 15) + ' 经验已补发 · 不会重复发放' : '不补发经验 · 补学安排待定') + '</span></span>' +
          '<span class="p-chip ' + cls + '">' + icon(ic, 12) + label + '</span></button>';
      }).join('') + '</div>' : '';

    if (!pending.length) {
      host.innerHTML = '<div class="p-empty">' + icon('check-circle', 26) +
        '<h2>没有待确认的答案</h2>' +
        '<p>初评不确定的录音或照片会出现在这里。已处理的记录保留在下方，避免重复补发。</p></div>' + processedHtml;
      return;
    }
    host.innerHTML = '<div class="p-pending-list">' + list + '</div>' + processedHtml;
  }

  /* ---------- detail ---------- */
  function openRecord(id) {
    var record = recordById(id);
    if (!record) return;
    S.previousTab = S.activeTab;
    S.previousScroll = window.scrollY;
    S.detailId = id;
    S.submitState = 'idle';
    S.submitDecision = null;
    S.focusDecision = false;
    renderDetail();
    qsa('.p-view').forEach(function (view) { view.hidden = view.dataset.view !== 'detail'; });
    showDetailShell(true);
    window.scrollTo(0, 0);
    requestAnimationFrame(function () {
      var h = qs('#detail-body-title');
      if (h) h.focus({ preventScroll: true });
    });
  }

  function showDetailShell(on) {
    var app = qs('#p-app');
    var brand = qs('#brand-row');
    var sw = qs('#child-switch');
    var detailbar = qs('#detailbar');
    var tabbar = qs('#tabbar');
    var savebar = qs('#savebar');
    var action = qs('#detail-actions');
    app.classList.toggle('is-detail', on);
    app.classList.remove('has-savebar');
    brand.hidden = on;
    sw.hidden = on;
    detailbar.hidden = !on;
    tabbar.hidden = on;
    savebar.hidden = true;
    if (!on) action.hidden = true;
    if (!on) app.classList.toggle('has-savebar', S.activeTab === 'progress');
  }

  function closeDetail() {
    showDetailShell(false);
    showTab(S.previousTab, { restoreScroll: S.previousScroll });
  }

  function mediaHtml(record) {
    if (!record.pendingItem) {
      return '<div class="p-card"><div class="p-card-label">' + icon('clipboard', 14) + '孩子的作答</div>' +
        '<p class="p-standard">' + escapeHtml(record.answer) + '</p></div>';
    }
    if (record.pendingItem.kind === 'record') {
      return '<div class="p-card"><div class="p-card-label">' + icon('mic', 14) + '孩子的录音</div>' +
        '<div class="p-media-audio">' +
        '<button class="play" type="button" data-act="play-audio" aria-label="播放示例录音">' + icon('play', 18) + '</button>' +
        '<span class="p-wave" aria-hidden="true">' + waveBars() + '</span>' +
        '<span class="p-media-meta"><strong>录音作答</strong><span>00:06</span></span>' +
        '</div>' +
        '<p class="p-media-caption">示例录音 · 未上传真实文件，不调用麦克风。</p></div>';
    }
    return '<div class="p-card"><div class="p-card-label">' + icon('camera', 14) + '孩子的照片</div>' +
      '<div class="p-photo-frame">' + window.ODArt.worksheet() + '</div>' +
      '<p class="p-media-caption">示例作答照片 · 演示合成，未上传真实文件。</p></div>';
  }

  function waveBars() {
    var out = '';
    for (var i = 0; i < 34; i += 1) out += '<span></span>';
    return out;
  }

  function detailDecision(record) {
    var item = record.pendingItem;
    if (!item) return '';
    if (item.status === 'confirmed') {
      return '<div class="p-decision" tabindex="-1" id="decision-block">' + icon('check-circle', 18) +
        '<span class="d-text"><strong>已确认答对</strong><span>' + (item.awardedExp || 15) + ' 经验已补发，不会重复发放。孩子下次进入训练会看到补发提示。</span>' +
        (item.reviewedAt ? '<span class="d-time">复核时间：' + escapeHtml(item.reviewedAt) + '</span>' : '') + '</span></div>';
    }
    if (item.status === 'rejected') {
      return '<div class="p-decision p-decision--wrong" tabindex="-1" id="decision-block">' + icon('x-circle', 18) +
        '<span class="d-text"><strong>已确认答错</strong><span>不补发经验。补学安排：处理规则待定；本原型不会重新打怪或扣回经验。</span>' +
        (item.reviewedAt ? '<span class="d-time">复核时间：' + escapeHtml(item.reviewedAt) + '</span>' : '') + '</span></div>';
    }
    return '';
  }

  function renderDetailActions(record) {
    var host = qs('#detail-actions');
    if (!host) return;
    var item = record.pendingItem;
    if (!item) {
      host.hidden = true;
      host.innerHTML = '';
      return;
    }
    host.hidden = false;
    if (S.submitState === 'submitting') {
      host.innerHTML = '<div class="p-actionbar-inner"><button class="p-btn p-btn--primary" type="button" disabled><span class="p-spinner" aria-hidden="true"></span>提交中…</button></div>';
      return;
    }
    if (S.submitState === 'fail') {
      host.innerHTML = '<div class="p-actionbar-inner"><button class="p-btn p-btn--primary" type="button" data-act="retry-submit">重试提交</button>' +
        '<button class="p-btn p-btn--secondary" type="button" data-act="cancel-submit">稍后再看</button></div>';
      return;
    }
    if (item.status === 'pending') {
      host.innerHTML = '<p class="p-actionbar-note">确认答对将补发 ' + (item.reward || 15) + ' 经验（演示值），只发一次。</p>' +
        '<div class="p-actionbar-inner">' +
        '<button class="p-btn p-btn--primary" type="button" data-act="decide-correct">确认答对</button>' +
        '<button class="p-btn p-btn--danger-quiet" type="button" data-act="decide-wrong">确认答错</button>' +
        '</div>';
      return;
    }
    host.innerHTML = '<div class="p-actionbar-inner">' +
      '<button class="p-btn" type="button" disabled>已处理</button>' +
      '<button class="p-btn p-btn--secondary" type="button" data-act="correct-result">纠正已有结果</button>' +
      '</div>';
  }

  function renderDetail() {
    var record = recordById(S.detailId);
    var body = qs('#detail-body');
    if (!record || !body) {
      closeDetail();
      return;
    }
    var item = record.pendingItem;
    var title = item ? (item.status === 'pending' ? '待确认答案' : '练习记录') : '练习记录';
    var kicker = item ? (item.status === 'pending' ? 'REVIEW / PENDING' : 'REVIEW / PROCESSED') : 'RECORD / COMPLETED';
    qs('#detail-title').textContent = title;
    qs('#detail-kicker').textContent = kicker;
    qs('#detail-child').textContent = childName();

    var meta = statusChip(record) +
      '<span class="p-chip p-chip--processed">' + escapeHtml(SUBJECTS[record.subjectKey].name) + '</span>' +
      '<span class="time">' + escapeHtml(record.time.indexOf('今天') === 0 || record.time === '刚刚' ? record.time : '今天 ' + record.time) + '</span>';

    var errorHtml = S.submitState === 'fail' ? '<div class="p-error">' + icon('alert', 18) +
      '<span class="e-text"><strong>提交失败</strong><span>网络没有响应，答案还在。可以重试，重试不会重复发放经验。</span></span></div>' : '';

    var bodyHtml = '<div class="p-detail">' +
      '<div class="p-detail-head"><div class="p-detail-meta">' + meta + '</div>' +
      '<h1 id="detail-body-title" tabindex="-1">' + escapeHtml(record.question) + '</h1>' +
      '<span class="p-detail-childline">' + escapeHtml(childName() + ' · ' + profile().grade + ' · ' + (store.unitLabel(S.activeChild)[record.subjectKey] ? store.unitLabel(S.activeChild)[record.subjectKey].unit : '')) + '</span></div>' +
      errorHtml +
      mediaHtml(record) +
      (item ? '' : '<div class="p-card p-card--soft"><div class="p-card-label">' + icon('check-circle', 14) + '标准答案</div><p class="p-standard">' + escapeHtml(record.standard) + '</p></div>') +
      '<div class="p-ai-note"><span class="ai-head">' + icon(item && item.status === 'pending' ? 'info' : 'spark', 14) + (item && item.status === 'pending' ? '初评理由 · 不确定' : (item ? '初评理由 · 已复核' : '评估')) + '</span>' +
      '<p>' + escapeHtml((item ? item.aiReason : '') || record.ai) + '</p></div>' +
      '<div class="p-help-row">' + icon('lifebuoy', 14) + escapeHtml(item && item.helpUsed ? '本题使用过提示' : (record.help || '本题未使用提示')) + '</div>' +
      detailDecision(record) +
      '</div>';

    body.innerHTML = bodyHtml;
    renderDetailActions(record);
    if (S.focusDecision) {
      S.focusDecision = false;
      requestAnimationFrame(function () {
        var d = qs('#decision-block');
        if (d) d.focus({ preventScroll: true });
      });
    }
  }

  /* ---------- actions ---------- */
  function updateShell() {
    var app = qs('#p-app');
    var pending = store.pendingFor(S.activeChild).length;
    var badge = qs('#pending-badge');
    if (badge) {
      badge.textContent = String(pending);
      badge.hidden = pending === 0;
    }
    qsa('.p-child-switch button').forEach(function (btn) {
      btn.setAttribute('aria-pressed', btn.dataset.child === S.activeChild ? 'true' : 'false');
    });
    qsa('#tabbar button').forEach(function (btn) {
      if (btn.dataset.tab === S.activeTab) btn.setAttribute('aria-current', 'page');
      else btn.removeAttribute('aria-current');
    });
    app.classList.toggle('is-detail', !!S.detailId);
  }

  function showTab(tab, opts) {
    opts = opts || {};
    if (tab === 'progress' && S.activeTab !== 'progress') {
      /* 进入课堂进度时，从当前档案重新取勾选，避免沿用另一个孩子的草稿。 */
      if (opts.resetDraft) resetDraft();
      else if (!S.draftUnits) ensureDraft();
    }
    S.activeTab = tab;
    S.detailId = null;
    S.submitState = 'idle';
    qsa('.p-view').forEach(function (view) { view.hidden = view.dataset.view !== tab; });
    showDetailShell(false);
    updateShell();
    if (tab === 'overview') renderOverview();
    if (tab === 'progress') { ensureDraft(); renderProgress(); }
    if (tab === 'pending') renderPending();
    if (opts.restoreScroll != null) {
      requestAnimationFrame(function () { window.scrollTo(0, opts.restoreScroll); });
    } else {
      window.scrollTo(0, 0);
    }
  }

  function switchChild(id) {
    if (id === S.activeChild) return;
    S.activeChild = id;
    S.detailId = null;
    resetDraft();
    renderOverview();
    renderPending();
    updateShell();
    if (S.activeTab === 'progress') renderProgress();
    if (S.activeTab === 'overview') renderOverview();
    window.scrollTo(0, 0);
  }

  function openConfirm(decision) {
    var record = recordById(S.detailId);
    if (!record || !record.pendingItem) return;
    S.submitDecision = decision;
    S.submitAttemptId = record.pendingItem.attemptId;
    var dlg = qs('#confirm-dialog');
    var title = qs('#confirm-title');
    var body = qs('#confirm-body');
    var note = qs('#confirm-note');
    var btn = qs('#confirm-submit');
    if (decision === 'correct') {
      title.textContent = '确认答对？';
      body.textContent = '将补发 ' + (record.pendingItem.reward || 15) + ' 经验，只发放一次。';
      note.textContent = '确认后，孩子下次进入训练会看到补发提示。已处理的记录不会重复补发。';
      btn.textContent = '确认答对';
    } else {
      title.textContent = '确认答错？';
      body.textContent = '将记录为答错，不补发经验。';
      note.textContent = '不扣经验；补学如何安排尚未确定，原型只标注“处理规则待定”。';
      btn.textContent = '确认答错';
    }
    if (typeof dlg.showModal === 'function') dlg.showModal();
    else dlg.setAttribute('open', '');
    requestAnimationFrame(function () {
      var t = qs('#confirm-title');
      if (t) { t.setAttribute('tabindex', '-1'); t.focus({ preventScroll: true }); }
    });
  }

  function submitDecision(decision) {
    var record = recordById(S.detailId);
    if (!record || !record.pendingItem) return;
    var dlg = qs('#confirm-dialog');
    if (dlg && dlg.open) dlg.close();
    S.submitDecision = decision;
    S.submitAttemptId = record.pendingItem.attemptId;
    S.submitState = 'submitting';
    renderDetailActions(record);
    store.review(S.activeChild, S.submitAttemptId, decision).then(function () {
      S.submitState = 'idle';
      toast(decision === 'correct' ? '已确认答对，经验已补发。' : '已确认答错，未补发经验。');
      // 回到待确认列表：同步徽标计数与已处理区块
      showTab('pending');
    }).catch(function () {
      // 后端幂等：重试不会重复发奖
      S.submitState = 'fail';
      var cur = recordById(S.detailId);
      if (cur) renderDetailActions(cur);
    });
  }

  /* ---------- events ---------- */
  function fillIcons() {
    qsa('[data-icon]').forEach(function (el) {
      var size = Number(el.dataset.iconSize || 20);
      el.innerHTML = icon(el.dataset.icon, size);
    });
  }

  function bind() {
    document.addEventListener('click', function (e) {
      var childBtn = e.target.closest('[data-child]');
      if (childBtn && !qs('#child-switch').hidden) {
        switchChild(childBtn.dataset.child);
        return;
      }
      var tabBtn = e.target.closest('[data-tab]');
      if (tabBtn) {
        var targetTab = tabBtn.dataset.tab;
        if (targetTab === 'progress' && S.activeTab !== 'progress') {
          S.draftUnits = null;
          resetDraft();
        }
        showTab(targetTab);
        return;
      }
      var pendingBtn = e.target.closest('[data-pending]');
      if (pendingBtn) {
        openRecord(pendingBtn.dataset.pending);
        return;
      }
      var recordBtn = e.target.closest('[data-record]');
      if (recordBtn) {
        openRecord(recordBtn.dataset.record);
        return;
      }
      var actEl = e.target.closest('[data-act]');
      if (!actEl) return;
      var act = actEl.dataset.act;
      if (act === 'go-pending') {
        showTab('pending');
      } else if (act === 'go-progress') {
        resetDraft();
        S.draftUnits = null;
        showTab('progress');
      } else if (act === 'back') {
        closeDetail();
      } else if (act === 'save-progress') {
        saveProgress();
      } else if (act === 'decide-correct') {
        openConfirm('correct');
      } else if (act === 'decide-wrong') {
        openConfirm('wrong');
      } else if (act === 'confirm-submit') {
        submitDecision(S.submitDecision || 'correct');
      } else if (act === 'close-confirm') {
        var c = qs('#confirm-dialog');
        if (c && c.open) c.close();
      } else if (act === 'retry-submit') {
        submitDecision(S.submitDecision || 'correct');
      } else if (act === 'cancel-submit') {
        S.submitState = 'idle';
        renderDetail();
      } else if (act === 'correct-result') {
        var r = qs('#rule-dialog');
        if (r) {
          if (typeof r.showModal === 'function') r.showModal();
          else r.setAttribute('open', '');
          requestAnimationFrame(function () {
            var t = qs('#rule-title');
            if (t) { t.setAttribute('tabindex', '-1'); t.focus({ preventScroll: true }); }
          });
        }
      } else if (act === 'close-rule') {
        var rule = qs('#rule-dialog');
        if (rule && rule.open) rule.close();
      } else if (act === 'play-audio') {
        toast('正在播放示例录音（演示），不会播放真实音频。');
      }
    });

    document.addEventListener('change', function (e) {
      if (e.target && e.target.matches('input[data-subject]')) {
        var key = e.target.dataset.subject;
        toggleUnit(key, e.target.checked, key);
      }
    });

    qsa('dialog').forEach(function (dlg) {
      dlg.addEventListener('click', function (e) {
        if (e.target === dlg) dlg.close();
      });
    });

  }

  function renderAll() {
    resetDraft();
    S.draftUnits = null;
    renderOverview();
    renderPending();
    renderProgress();
    updateShell();
    if (S.activeTab === 'overview') renderOverview();
  }

  function boot() {
    window.ODIcons.mount();
    fillIcons();
    bind();
    var params = new URLSearchParams(window.location.search);
    var child = params.get('child');
    if (child === 'p4' || child === 'p3') S.activeChild = child;
    var host = qs('#overview-body');
    if (host) host.innerHTML = '<div class="p-empty"><p>正在读取学习记录…</p></div>';
    ApiStore.loadAll()
      .then(renderAll)
      .catch(function (err) {
        ApiStore.fallback();
        renderAll();
        toast('连不上后端：' + err.message);
      });
    var state = params.get('state') || 'overview';
    if (state === 'progress' || state === 'pending' || state === 'overview') {
      resetDraft();
      showTab(state);
    } else if (state === 'detail') {
      showTab('pending');
      var item = params.get('item');
      if (item) openRecord(item);
    } else {
      showTab('overview');
    }
    updateShell();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
