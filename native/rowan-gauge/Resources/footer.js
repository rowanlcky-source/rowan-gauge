(css => {
  if (window.__emeraldUsage) return window.__emeraldUsage.inspect();
  const bar = document.createElement('div');
  bar.setAttribute('data-emerald-usage', '');
  const shadow = bar.attachShadow({mode: 'open'});
  const style = document.createElement('style');
  style.textContent = css;
  shadow.append(style);
  const details = document.createElement('details');
  const labels = {
    summary: ["展开或收起会话用量", "Show or hide session usage"],
    usage: ["会话用量", "Usage"],
    input: ["输入", "Input"],
    output: ["输出", "Output"],
    cache: ["缓存读取", "Cache read"],
    room: ["上下文余量", "Context left"],
    hit: ["命中率", "Hit rate"],
    total: ["累计", "Total"],
    inputTip: ["会话累计输入总量，包含缓存读取", "Total input for this chat, including cache reads"],
    outputTip: ["会话累计输出", "Total output for this chat"],
    cacheTip: ["输入总量中，从缓存读取的部分", "Input tokens read from cache"],
    roomTip: ["根据最近一次总 token 用量和该次窗口容量计算", "Based on the last request and its context window"],
    overview: ["会话用量概览", "Session usage overview"],
    empty: ["等待本次对话的用量记录", "Waiting for usage data for this chat"],
    history: ["最近输入", "Recent input"],
    trend: ["输入趋势", "Input trend"],
    activity: ["对话活动", "Chat activity"],
    ledger: ["Token 明细", "Token breakdown"],
    unit: ["单位为 token", "Values in tokens"],
    metric: ["项目", "Metric"],
    last: ["最近请求", "Last request"],
    session: ["会话累计", "Session total"],
    cost: ["费用未提供", "Cost unavailable"],
    sum: ["合计", "Total"],
    allInput: ["输入总量", "Total input"],
    uncached: ["未命中输入", "Uncached input"],
    write: ["缓存写入", "Cache writes"],
    cacheHit: ["缓存命中率", "Cache hit rate"],
    reasoning: ["其中推理", "Reasoning tokens"],
    messages: ["用户消息", "user messages"],
    commands: ["命令", "commands"],
    searches: ["搜索", "searches"],
    tools: ["MCP 调用", "MCP calls"],
    compactions: ["上下文压缩", "compactions"],
    language: ["语言", "Language"],
    auto: ["自动", "Auto"],
  };
  const preferenceKey = 'emerald-usage.language';
  let choice = 'auto';
  try { choice = localStorage.getItem(preferenceKey) || 'auto'; } catch {}
  if (!['auto','en','zh'].includes(choice)) choice = 'auto';
  function preferredLanguage() {
    const tag = choice === 'auto' ? document.documentElement.lang || navigator.language : choice;
    return /^zh(?:[-_]|$)/i.test(tag) ? 'zh' : 'en';
  }
  let language, count, lastSample;
  const t = key => labels[key][language === 'zh' ? 0 : 1];
  const short = new Intl.NumberFormat('en-US', {notation:'compact', maximumFractionDigits:1});
  // All markup here is static. Measurements are assigned via textContent.
  details.innerHTML = `<summary data-tip="summary">
    <span class="emblem" aria-hidden="true"><i></i><i></i><i></i></span><strong><span data-word="usage"></span></strong>
    <span class="traffic input" data-tip="inputTip"><span data-word="input"></span> <b>—</b></span>
    <span class="traffic output" data-tip="outputTip"><span data-word="output"></span> <b>—</b></span>
    <span class="traffic cache" data-tip="cacheTip"><span data-word="cache"></span> <b>—</b></span>
    <span class="room" data-tip="roomTip"><span data-word="room"></span> <b class="remaining">—</b></span>
    <span class="memory"><span data-word="hit"></span> <b class="hit">—</b></span><span class="total"><span data-word="total"></span> <b class="count">—</b></span>
    <i class="chevron" aria-hidden="true"></i></summary>
    <section data-aria="overview">
      <p class="empty"><span data-word="empty"></span></p>
      <div class="overview" hidden>
        <div class="columns">
          <div class="capacity"><h3><span data-word="room"></span></h3><strong class="available">—</strong><span class="unit"> tokens</span>
            <div class="ruler" aria-hidden="true"><i></i></div><p class="scale"></p>
          </div>
          <div class="history"><h3><span data-word="history"></span> <small class="observed"></small></h3>
            <div class="bars" role="img" data-aria="trend"></div><p class="change"></p>
          </div>
        </div>
        <div class="activity"><h3><span data-word="activity"></span></h3><div class="activity-list"></div></div>
        <div class="ledger"><h3><span data-word="ledger"></span></h3><table><caption><span data-word="unit"></span></caption><thead><tr><th scope="col"><span data-word="metric"></span></th><th scope="col"><span data-word="last"></span></th><th scope="col"><span data-word="session"></span></th></tr></thead><tbody></tbody></table></div>
        <footer><span class="identity"></span><span class="updates"></span><time></time><span><span data-word="cost"></span></span></footer>
      </div>
      <label class="locale"><span data-word="language"></span> <select><option value="auto" data-word="auto"></option><option value="en" lang="en">English</option><option value="zh" lang="zh-Hans">中文</option></select></label></section>`;
  shadow.append(details);
  const get = s => shadow.querySelector(s);
  const metrics = [['sum','total'], ['allInput','input'], ['uncached','uncached'], ['cache','cache'], ['write','write'], ['cacheHit','hit'], ['output','output'], ['reasoning','reasoning']];
  const cells = new Map();
  for (const [label,key] of metrics) {
    const row = get('tbody').insertRow();
    const name = document.createElement('th');
    name.scope = 'row'; name.dataset.word = label; row.append(name);
    if (key === 'cache' || key === 'reasoning') row.className = 'subset';
    cells.set(key, [row.insertCell(),row.insertCell()]);
  }
  function format(value, formatter = count) { return Number.isFinite(value) ? formatter.format(value) : '—'; }
  function split(t) {
    const known = Number.isFinite(t?.input) && Number.isFinite(t?.cache) && t.cache >= 0 && t.cache <= t.input;
    return {...t, uncached: known ? t.input - t.cache : null, hit: known && t.input > 0 ? 100 * t.cache / t.input : null};
  }
  function percent(n) { return Number.isFinite(n) ? `${Number(n.toFixed(1))}%` : '—'; }
  const activityCells = ['messages','commands','searches','tools','compactions'].map(key => {
    const item = document.createElement('span');
    const value = document.createElement('b');
    const label = document.createElement('span'); label.dataset.word = key;
    item.append(value,' ',label); get('.activity-list').append(item);
    return [key,value];
  });
  function localize() {
    const next = preferredLanguage();
    if (next === language) return;
    language = next; bar.lang = next === 'zh' ? 'zh-Hans' : 'en';
    count = new Intl.NumberFormat(bar.lang);
    for (const el of shadow.querySelectorAll('[data-word]')) el.textContent = t(el.dataset.word);
    for (const el of shadow.querySelectorAll('[data-tip]')) el.title = t(el.dataset.tip);
    for (const el of shadow.querySelectorAll('[data-aria]')) el.setAttribute('aria-label',t(el.dataset.aria));
    get('select').value = choice;
    render(lastSample);
  }
  get('select').addEventListener('change', event => {
    choice = event.target.value;
    try { localStorage.setItem(preferenceKey, choice); } catch {}
    localize();
  });
  function drawTrend(samples) {
    const values = Array.isArray(samples) ? samples.filter(v => Number.isFinite(v) && v >= 0).slice(-12) : [];
    const bars = get('.bars');
    const peak = Math.max(0,...values);
    bars.replaceChildren(...values.map((v,index) => {
      const bar = document.createElement('i');
      bar.style.height = `${peak ? 100 * v / peak : 0}%`;
      bar.title = language === 'en' ? `Sample ${index+1} · ${format(v)} input tokens` : `第 ${index+1} 次记录 · 输入 ${format(v)} tokens`;
      return bar;
    }));
    const en = language === 'en';
    const list = values.map(v=>format(v)).join(en ? ', ' : '、');
    bars.setAttribute('aria-label', values.length ? (en ? `Input tokens, oldest first: ${list}` : `最近 ${values.length} 次输入，按时间顺序：${list} tokens`) : (en ? 'No trend data yet' : '尚无趋势记录'));
    get('.observed').textContent = values.length ? (en ? `${values.length} ${values.length === 1 ? 'sample' : 'samples'}` : `${values.length} 次记录`) : '';
    const delta = values.length > 1 ? values.at(-1) - values.at(-2) : null;
    if (en) {
      const change = delta === null ? 'Waiting for next sample' : delta === 0 ? 'No change' : `${delta > 0 ? 'Up' : 'Down'} ${format(Math.abs(delta),short)}`;
      get('.change').textContent = values.length ? `${change} · Peak ${format(peak,short)}` : 'Waiting for usage data';
    } else {
      const change = delta === null ? '等待下一条记录' : delta === 0 ? '与上次持平' : `较上次${delta > 0 ? '增加' : '减少'} ${format(Math.abs(delta),short)}`;
      get('.change').textContent = values.length ? `${change} · 峰值 ${format(peak,short)}` : '等待用量记录';
    }
  }
  function render(sample) {
    lastSample = sample;
    const en = language === 'en';
    const latest = split(sample?.turn), session = split(sample?.session);
    const cap = sample?.capacity;
    const known = Number.isFinite(cap) && cap > 0 && Number.isFinite(latest.total) && latest.total >= 0;
    const occupied = known ? Math.min(latest.total, cap) : null;
    const left = known ? cap - occupied : null;
    const used = known ? occupied / cap * 100 : null;
    // Codex Desktop rounds percent used before taking the complement.
    get('.remaining').textContent = known ? `${100 - Math.round(used)}%` : '—';
    for (const key of ['input', 'output', 'cache']) {
      get(`.traffic.${key} b`).textContent = format(session[key], short);
    }
    get('.hit').textContent = percent(session.hit);
    get('.count').textContent = format(session.total,short);
    get('.available').textContent = format(left);
    get('.ruler i').style.width = `${known ? Math.min(100,used) : 0}%`;
    get('.scale').textContent = known ? `${en ? 'Used' : '已用'} ${format(occupied)} / ${format(cap)} · ${Math.round(used)}%` : (en ? 'Waiting for window size and usage' : '等待窗口容量与最近用量');
    drawTrend(sample?.recentInputs);
    for (const [key,node] of activityCells) {
      const value = sample?.activity?.[key];
      node.textContent = format(value);
      const singular = { messages:'user message', commands:'command', searches:'search', tools:'MCP call', compactions:'compaction' };
      node.nextElementSibling.textContent = en && value === 1 ? singular[key] : t(key);
    }
    get('.identity').textContent = [sample?.model,sample?.provider].filter(Boolean).join(' · ');
    get('.updates').textContent = en ? `${format(sample?.usageUpdates)} usage ${sample?.usageUpdates === 1 ? 'update' : 'updates'}` : `${format(sample?.usageUpdates)} 次用量更新`;
    get('.overview').hidden = !sample; get('.empty').hidden = !!sample;
    const date = sample && new Date(sample.time);
    get('time').textContent = date && Number.isFinite(+date) ? (en ? 'Updated ' : '更新于 ') + date.toLocaleTimeString(bar.lang) : '';
    for (const [key,[turn,total]] of cells) {
      const fmt = key === 'hit' ? percent : format;
      turn.textContent = fmt(latest[key]); total.textContent = fmt(session[key]);
    }
  }
  const concealed = '[hidden],[inert],[aria-hidden="true"]';
  const visible = el => !el.closest(concealed) && el.getBoundingClientRect().width > 0 && el.getBoundingClientRect().height > 0;
  const uuid = /^(?:local:)?([\da-f]{8}-(?:[\da-f]{4}-){3}[\da-f]{12})$/i;
  function locate() {
    const composers = [...document.querySelectorAll('[data-app-shell-main-surface] [data-codex-composer]')].filter(visible);
    // A single bar must never guess which of two visible editors owns the data.
    if (composers.length !== 1) return {};
    const composer = composers[0];
    const footerSelector = '[data-thread-composer-backdrop],[data-pip-obstacle="thread-footer"],[data-thread-scroll-footer],[data-pip-obstacle="thread-footer-leading"]';
    const footer = composer.closest(footerSelector);
    if (!footer) return {};
    const ids = new Set();
    function add(raw) { ids.add(uuid.exec(raw || '')?.[1]?.toLowerCase() || ''); }
    if (composer.hasAttribute('data-conversation-id')) add(composer.dataset.conversationId);
    for (const node of composer.querySelectorAll('[data-conversation-id]')) {
      if (visible(node)) add(node.dataset.conversationId);
    }
    // Portals in a shared focus area may still belong to a different chat.
    // Empty portal anchors need not have a box, but hidden DOM branches do not own the editor.
    for (const marker of footer.querySelectorAll('[data-above-composer-conversation-id]')) {
      if (marker.closest(footerSelector) !== footer || marker.closest(concealed)) continue;
      let shown = true;
      for (let el = marker; el && el !== footer; el = el.parentElement) {
        const style = getComputedStyle(el);
        if (style.display === 'none' || style.visibility === 'hidden') { shown = false; break; }
      }
      if (shown) add(marker.dataset.aboveComposerConversationId);
    }
    const thread = ids.size === 1 ? [...ids][0] : '';
    return thread ? {composer,footer,thread} : {};
  }
  let thread = '', signature, frame = 0;
  function sync() {
    localize();
    const next = locate();
    if (thread !== (next.thread || '')) {
      thread = next.thread || ''; signature = undefined; details.open = false; render(null);
    }
    if (!next.footer) { bar.remove(); return; }
    // Bind beside the existing composer, never inside its editor or button row.
    const surface = next.composer.closest('[data-codex-composer-root]');
    const anchor = surface && surface !== next.footer && next.footer.contains(surface) ? surface : null;
    if (anchor) {
      if (anchor.nextElementSibling !== bar) anchor.after(bar);
    } else if (bar.parentElement !== next.footer) {
      next.footer.append(bar);
    }
  }
  function schedule() { if (!frame) frame = requestAnimationFrame(() => {frame=0;sync();}); }
  const observer = new MutationObserver(schedule);
  observer.observe(document.body,{subtree:true,childList:true,attributes:true,attributeFilter:['data-above-composer-conversation-id','data-conversation-id','hidden','aria-hidden','inert']});
  window.addEventListener('resize',schedule);
  details.addEventListener('keydown', event=>{ if(event.key==='Escape' && details.open){event.stopPropagation();details.open=false;get('summary').focus();} });
  function inspect(){sync(); return {mounted:bar.isConnected,thread};}
  window.__emeraldUsage = {inspect, update(id,sample){sync();if(!thread || thread!==id)return false;const stamp=JSON.stringify(sample);if(stamp!==signature){signature=stamp;render(sample);}return true;},remove(){observer.disconnect();cancelAnimationFrame(frame);window.removeEventListener('resize',schedule);bar.remove();delete window.__emeraldUsage;}};
  return inspect();
})
