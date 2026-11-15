/* 统一功能图标：24px 网格，1.8 描边，圆角端点。
   所有实例必须带 .od-icon 并由 --od-icon-size 决定尺寸。 */
(function () {
  var SYMBOLS = [
    ['check', '<polyline points="20 6 9 17 4 12"/>'],
    ['x', '<path d="M6 6l12 12M18 6L6 18"/>'],
    ['clock', '<circle cx="12" cy="12" r="8"/><path d="M12 7.5v5l3.2 2"/>'],
    ['alert', '<path d="M12 3.6 21 19.2H3L12 3.6Z"/><path d="M12 9.2v4.4"/><circle cx="12" cy="16.6" r=".9" fill="currentColor" stroke="none"/>'],
    ['arrow-right', '<path d="M4.5 12h15"/><path d="m13.5 6 6 6-6 6"/>'],
    ['arrow-left', '<path d="M19.5 12h-15"/><path d="m10.5 18-6-6 6-6"/>'],
    ['arrow-up-right', '<path d="M7 17 17 7"/><path d="M9 7h8v8"/>'],
    ['chevron-right', '<path d="m9 5 7 7-7 7"/>'],
    ['chevron-left', '<path d="m15 5-7 7 7 7"/>'],
    ['chevron-down', '<path d="m5 9 7 7 7-7"/>'],
    ['play', '<path d="M8.5 5.8v12.4L19 12 8.5 5.8Z"/>'],
    ['stop', '<rect x="7" y="7" width="10" height="10" rx="1.6"/>'],
    ['pause', '<path d="M9 5.5v13M15 5.5v13"/>'],
    ['mic', '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0"/><path d="M12 17.5V21"/><path d="M8.5 21h7"/>'],
    ['camera', '<path d="M4 8.5h3l1.6-2h6.8L17 8.5h3v9.5H4z"/><circle cx="12" cy="13" r="3.4"/>'],
    ['refresh', '<path d="M19.5 12a7.5 7.5 0 1 1-2.4-5.5"/><path d="M19.8 4.5v5h-5"/>'],
    ['spark', '<path d="M12 3.5 13.9 9l5.6 2-5.6 2L12 18.5 10.1 13 4.5 11l5.6-2L12 3.5Z"/>'],
    ['shield', '<path d="M12 3.5 19 6v6.2c0 4.4-3 7.2-7 8.8-4-1.6-7-4.4-7-8.8V6l7-2.5Z"/>'],
    ['book', '<path d="M4 5.5h5.2A3.8 3.8 0 0 1 13 9.3V20a3 3 0 0 0-3-3H4z"/><path d="M20 5.5h-3.2A3.8 3.8 0 0 0 13 9.3V20a3 3 0 0 1 3-3h4z"/>'],
    ['calc', '<rect x="5" y="3.5" width="14" height="17" rx="2"/><path d="M8 7.5h8"/><path d="M8 11.5h.01M12 11.5h.01M16 11.5h.01M8 15.2h.01M12 15.2h.01M16 15.2h.01M8 18.5h.01M12 18.5h.01M16 18.5h.01"/>'],
    ['globe', '<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17"/><path d="M12 3.5c2.4 2.3 3.6 5.2 3.6 8.5S14.4 18.2 12 20.5C9.6 18.2 8.4 15.3 8.4 12S9.6 5.8 12 3.5Z"/>'],
    ['flask', '<path d="M9.5 3.5h5"/><path d="M10.5 3.5v5.2L5.4 18a2 2 0 0 0 1.7 3h9.8a2 2 0 0 0 1.7-3l-5.1-9.3V3.5"/><path d="M7.6 15h8.8"/>'],
    ['chart', '<path d="M4 20V4"/><path d="M4 20h16"/><path d="M8 16v-4M12 16V8M16 16v-6"/>'],
    ['user', '<circle cx="12" cy="8" r="3.5"/><path d="M5 20c.8-3.4 3.4-5.2 7-5.2s6.2 1.8 7 5.2"/>'],
    ['info', '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5.2"/><circle cx="12" cy="7.9" r=".95" fill="currentColor" stroke="none"/>'],
    ['upload', '<path d="M12 16V4.5"/><path d="m7.5 9 4.5-4.5L16.5 9"/><path d="M5 15.5v3.8h14v-3.8"/>'],
    ['cloud-off', '<path d="M6.4 7.2A5 5 0 0 0 7 17h8.2"/><path d="M9.4 5.4A5 5 0 0 1 19 9.2 3.6 3.6 0 0 1 20.5 16"/><path d="M4 4l16 16"/>'],
    ['home', '<path d="m4 10.5 8-6.5 8 6.5"/><path d="M6 9.5V20h12V9.5"/><path d="M10 20v-5h4v5"/>'],
    ['clipboard', '<path d="M8.5 5.5H6.8A1.8 1.8 0 0 0 5 7.3v11.9A1.8 1.8 0 0 0 6.8 21h10.4a1.8 1.8 0 0 0 1.8-1.8V7.3a1.8 1.8 0 0 0-1.8-1.8h-1.7"/><rect x="8.5" y="3.5" width="7" height="4" rx="1.2"/><path d="M8.5 11.5h7M8.5 15h7M8.5 18h4"/>'],
    ['lock', '<rect x="5" y="10" width="14" height="10" rx="2"/><path d="M8.5 10V7.5a3.5 3.5 0 0 1 7 0V10"/>'],
    ['volume', '<path d="M4 9.5h3.2L12 5.2v13.6L7.2 14.5H4z"/><path d="M15.5 9.2a4 4 0 0 1 0 5.6"/><path d="M18 6.8a7.4 7.4 0 0 1 0 10.4"/>'],
    ['lifebuoy', '<circle cx="12" cy="12" r="8.5"/><circle cx="12" cy="12" r="3.4"/><path d="m6 6 3.5 3.5M18 6l-3.5 3.5M6 18l3.5-3.5M18 18l-3.5-3.5"/>'],
    ['rotate', '<path d="M4.5 9.5A8 8 0 0 1 20 12"/><path d="M4.5 4.5v5h5"/><path d="M19.5 14.5A8 8 0 0 1 4 12"/><path d="M19.5 19.5v-5h-5"/>'],
    ['check-circle', '<circle cx="12" cy="12" r="8.5"/><path d="m8 12.2 2.6 2.6L16.2 9"/>'],
    ['x-circle', '<circle cx="12" cy="12" r="8.5"/><path d="m9 9 6 6M15 9l-6 6"/>'],
    ['settings', '<circle cx="12" cy="12" r="3"/><path d="M12 3.5v2.2M12 18.3v2.2M20.5 12h-2.2M5.7 12H3.5M18 6l-1.6 1.6M7.6 16.4 6 18M18 18l-1.6-1.6M7.6 7.6 6 6"/>'],
    ['minus', '<path d="M5 12h14"/>']
  ];

  function sprite() {
    var body = SYMBOLS.map(function (pair) {
      return '<symbol id="i-' + pair[0] + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">' + pair[1] + '</symbol>';
    }).join('');
    return '<svg class="od-sprite" aria-hidden="true" focusable="false" style="position:absolute;width:0;height:0;overflow:hidden">' + body + '</svg>';
  }

  function mount() {
    if (document.getElementById('od-icon-sprite')) return;
    var holder = document.createElement('div');
    holder.id = 'od-icon-sprite';
    holder.setAttribute('aria-hidden', 'true');
    holder.innerHTML = sprite();
    document.body.insertBefore(holder, document.body.firstChild);
  }

  function icon(name, size, extraClass) {
    var s = size || 20;
    return '<svg class="od-icon' + (extraClass ? ' ' + extraClass : '') + '" style="--od-icon-size:' + s + 'px" aria-hidden="true" focusable="false"><use href="#i-' + name + '"></use></svg>';
  }

  window.ODIcons = { mount: mount, icon: icon };
})();
