/* 角色形象来自圆谷官方赛罗、梦比优斯、赛文与怪兽图鉴，仅用于原型评审。 */
(function () {
  var HEROES = {
    zero: {
      name: '赛罗',
      trait: '光之继承 · 爆发',
      img: '../assets/chars/zero-side.png',
      bust: '../assets/chars/zero-bust.png',
      move: '赛罗集束射线',
      moveEn: 'WIDE ZERO SHOT',
      light: '120, 200, 255',
      beam: 0.72,
      scale: 0.86,
      flip: false,
      forms: [
        { minLevel: 1 },
        {
          minLevel: 7, formName: '无限', formFull: '无限形态',
          img: '../assets/chars/zero-beyond.png', bust: '../assets/chars/zero-beyond-bust.png',
          light: '168, 128, 255', scale: 1
        },
        {
          minLevel: 9, formName: '闪耀', formFull: '闪耀形态',
          img: '../assets/chars/zero-shining.png', bust: '../assets/chars/zero-shining-bust.png',
          light: '255, 210, 110', scale: 0.92,
          move: '闪耀赛罗集束射线', moveEn: 'SHINING WIDE ZERO'
        }
      ]
    },
    mebius: {
      name: '梦比优斯',
      trait: '勇者 · 火焰',
      img: '../assets/chars/mebius-side.png',
      bust: '../assets/chars/mebius-bust.png',
      move: '梦比姆射线',
      moveEn: 'MEBIUM BEAM',
      light: '255, 172, 96',
      beam: 0.64,
      flip: true,
      forms: [
        { minLevel: 1 },
        {
          minLevel: 7, formName: '燃烧', formFull: '燃烧勇者',
          img: '../assets/chars/mebius-burning.png', bust: '../assets/chars/mebius-burning-bust.png',
          light: '255, 128, 74', scale: 0.96,
          move: '燃烧梦比姆射线', moveEn: 'BURNING MEBIUM'
        },
        {
          minLevel: 9, formName: '凤凰', formFull: '凤凰勇者',
          img: '../assets/chars/mebius-phoenix.png', bust: '../assets/chars/mebius-phoenix-bust.png',
          light: '255, 206, 120', scale: 0.94,
          move: '凤凰梦比姆射线', moveEn: 'PHOENIX MEBIUM'
        }
      ]
    },
    seven: {
      name: '赛文',
      trait: '刃战 · 精准',
      img: '../assets/chars/seven-side.png',
      bust: '../assets/chars/seven-bust.png',
      move: '集束射线',
      moveEn: 'EMERIUM BEAM',
      light: '242, 193, 78',
      beam: 0.84,
      scale: 0.84,
      flip: false
    }
  };

  /* 兼容旧演示数据：旧键 tiga 保留为赛文，zeta 回落到赛罗。 */
  HEROES.tiga = HEROES.seven;
  HEROES.zeta = HEROES.zero;

  var MONSTERS = {
    redking: {
      name: '雷德王',
      title: '骷髅怪兽',
      img: '../assets/chars/redking-classic.png',
      scale: 1
    },
    bemstar: {
      name: '贝蒙斯坦',
      title: '宇宙大怪兽',
      img: '../assets/chars/bemstar-classic.png',
      scale: 0.9
    },
    antlar: {
      name: '安东拉',
      title: '磁力怪兽',
      img: '../assets/chars/antlar-classic.png',
      scale: 1
    },
    zetton: {
      name: '杰顿',
      title: '宇宙恐龙',
      img: '../assets/chars/zetton-classic.png',
      scale: 0.96
    },
    belial: {
      name: '贝利亚',
      title: '邪恶奥特曼',
      img: '../assets/chars/belial-classic.png',
      scale: 1
    }
  };

  function formForLevel(id, level) {
    var h = HEROES[id] || HEROES.zero;
    var forms = h.forms || [];
    var chosen = {};
    var lv = Number(level) || 1;
    for (var i = 0; i < forms.length; i += 1) {
      if (lv >= forms[i].minLevel) chosen = forms[i];
    }
    var out = Object.assign({}, h, chosen);
    out.heroName = h.name;
    out.displayName = h.name + (chosen.formName ? '·' + chosen.formName : '');
    return out;
  }

  function heroMeta(id, level) { return formForLevel(id, level); }

  function hero(id, level) {
    var h = formForLevel(id, level);
    return '<img class="hero-img" src="' + h.img + '" alt="" decoding="async">';
  }

  function bust(id, level) {
    var h = formForLevel(id, level);
    return '<img class="hero-bust" src="' + h.bust + '" alt="" decoding="async">';
  }

  function monster(id) {
    var m = MONSTERS[id] || MONSTERS.antlar;
    return '<img class="monster-img" src="' + m.img + '" alt="" decoding="async">';
  }

  function isoObject() {
    return '<svg class="q-art-svg" viewBox="0 0 360 240" aria-hidden="true" focusable="false">' +
      '<ellipse cx="194" cy="214" rx="104" ry="12" fill="#17324d" opacity=".08"/>' +
      '<g stroke="#17324d" stroke-width="1.6" stroke-linejoin="round">' +
      '<path d="M108 132 134 114 198 114 172 132Z" fill="#c8d5e0"/>' +
      '<path d="M172 132 198 114 198 176 172 194Z" fill="#a6b8c6"/>' +
      '<path d="M108 132 172 132 172 196 108 196Z" fill="#dde5ed"/>' +
      '<path d="M108 60 134 42 198 42 172 60Z" fill="#c8d5e0"/>' +
      '<path d="M172 60 198 42 198 104 172 122Z" fill="#a6b8c6"/>' +
      '<path d="M108 60 172 60 172 124 108 124Z" fill="#e8eff5"/>' +
      '<path d="M172 132 198 114 198 176 172 194Z" fill="#9fb2c2"/>' +
      '<path d="M172 60 198 42 198 104 172 122Z" fill="#9fb2c2"/>' +
      '<path d="M198 114 224 96 224 158 198 176Z" fill="#8ba0b1"/>' +
      '<path d="M198 42 224 24 224 86 198 104Z" fill="#8ba0b1"/>' +
      '<path d="M108 132 172 132M108 60 172 60M172 60 172 132M108 60 108 132" stroke="#6f8799" opacity=".45"/>' +
      '</g>' +
      '<g font-family="PingFang SC, sans-serif" font-size="17" font-weight="700" fill="#c63748">' +
      '<path d="M92 206 114 206" stroke="#c63748" stroke-width="2.4" stroke-linecap="round"/>' +
      '<path d="M108 200 116 206 108 212" fill="none" stroke="#c63748" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>' +
      '<text x="46" y="212">正面</text>' +
      '</g>' +
      '</svg>';
  }

  function isoOption(shape) {
    var rects = {
      row: [[34, 30], [84, 30], [134, 30]],
      l: [[34, 30], [34, 80], [84, 80]],
      t: [[84, 30], [34, 80], [84, 80], [134, 80]],
      square: [[34, 30], [84, 30], [34, 80], [84, 80]]
    };
    var cells = rects[shape] || rects.l;
    return '<svg class="opt-svg" viewBox="0 0 200 130" aria-hidden="true" focusable="false">' +
      cells.map(function (p) {
        return '<rect x="' + p[0] + '" y="' + p[1] + '" width="46" height="46" rx="2" fill="#17324d"/>';
      }).join('') +
      '</svg>';
  }

  function worksheet() {
    function label(x, y, text) {
      return '<text x="' + x + '" y="' + y + '" text-anchor="middle" font-family="PingFang SC, sans-serif" font-size="19" font-weight="600" fill="#17324d">' + text + '</text>';
    }
    return '<svg class="paper-svg" viewBox="0 0 600 420" aria-hidden="true" focusable="false">' +
      '<rect x="8" y="8" width="584" height="404" rx="6" fill="#fff" stroke="#d8e2eb"/>' +
      '<text x="28" y="44" font-family="PingFang SC, sans-serif" font-size="21" font-weight="800" fill="#17324d">科学 · 有趣的磁铁</text>' +
      '<text x="28" y="70" font-family="PingFang SC, sans-serif" font-size="16" fill="#527086">圈出能被磁铁吸引的物体。</text>' +
      '<text x="572" y="44" text-anchor="end" font-family="PingFang SC, sans-serif" font-size="14" fill="#7b93a5">小星 · 演示作答</text>' +
      '<path d="M28 84H572" stroke="#dde5ed"/>' +
      /* 铁钉 */
      '<g transform="translate(180,172)">' +
      '<rect x="-5" y="-34" width="10" height="72" rx="3" fill="#9fb2c2"/>' +
      '<path d="M-18 -34H18L10 -44H-10Z" fill="#c8d5e0"/>' +
      '<path d="M-5 38 0 52 5 38Z" fill="#7b93a5"/>' +
      '</g>' + label(180, 238, '铁钉') +
      /* 回形针 */
      '<g transform="translate(420,172)" fill="none" stroke="#9fb2c2" stroke-width="6" stroke-linecap="round">' +
      '<path d="M-18 30V-22a12 12 0 0 1 24 0V28a16 16 0 0 1-32 0V-14"/>' +
      '<path d="M-2 24V-16a6 6 0 0 1 12 0V20"/>' +
      '</g>' + label(420, 238, '回形针') +
      /* 铜钥匙 */
      '<g transform="translate(180,318)">' +
      '<circle cx="-18" cy="-8" r="22" fill="none" stroke="#b87333" stroke-width="9"/>' +
      '<path d="M0 -8H44M30 -8V8M40 -8V4" stroke="#b87333" stroke-width="9" stroke-linecap="round" fill="none"/>' +
      '</g>' + label(180, 386, '铜钥匙') +
      /* 塑料尺 */
      '<g transform="translate(420,318)">' +
      '<rect x="-74" y="-24" width="148" height="48" rx="6" fill="#bfe0ea" opacity=".8" stroke="#7fb6c7"/>' +
      '<path d="M-58 -24V-12M-42 -24V-16M-26 -24V-12M-10 -24V-16M6 -24V-12M22 -24V-16M38 -24V-12M54 -24V-16" stroke="#4d8497" stroke-width="2"/>' +
      '</g>' + label(420, 386, '塑料尺') +
      /* 孩子的圈选：铁钉与铜钥匙 */
      '<g fill="none" stroke="#c63748" stroke-width="4" stroke-linecap="round" opacity=".92">' +
      '<ellipse cx="180" cy="174" rx="54" ry="56" transform="rotate(-5 180 174)"/>' +
      '<ellipse cx="183" cy="176" rx="50" ry="53" transform="rotate(4 183 176)" opacity=".55"/>' +
      '<ellipse cx="180" cy="320" rx="62" ry="52" transform="rotate(-7 180 320)"/>' +
      '<ellipse cx="183" cy="322" rx="57" ry="49" transform="rotate(3 183 322)" opacity=".55"/>' +
      '</g>' +
      '<text x="572" y="408" text-anchor="end" font-family="PingFang SC, sans-serif" font-size="11" fill="#a6b8c6">演示作答 · 非真实照片</text>' +
      '</svg>';
  }

  window.ODArt = { hero: hero, bust: bust, monster: monster, isoObject: isoObject, isoOption: isoOption, worksheet: worksheet, heroes: HEROES, monsters: MONSTERS, heroMeta: heroMeta, formForLevel: formForLevel };
})();
