(() => {
  'use strict';

  const STORAGE_KEY = 'ahmed_alsaati_accounting_v1';
  const DEFAULT_LETTERHEAD = 'أحمد الساعاتي لتوزيع الرواتب';

  let state = {
    vault: { usd: 0, iqd: 0 },
    transactions: [], // General inside / outside movements
    salaries: [],     // Standalone salary delivery records
    settings: {
      theme: 'light',
      letterhead: DEFAULT_LETTERHEAD,
      googleClientId: '',
      pinEnabled: false,
      pinHash: '',
      lastBackupAt: null,
      lastBackupSource: '',
      dailySummaryEnabled: true,
      dailySummaryTime: '20:00',
      lastDailySummaryDate: ''
    },
    seq: 1,
    salSeq: 1
  };

  let filters = {
    search: '',
    type: 'all', // all | in | out | salary
    currency: 'all',
    from: '',
    to: ''
  };

  let salaryFilters = {
    search: '',
    status: 'all', // all | delivered | pending
    month: ''
  };

  let activeDetail = null; // { kind: 'tx' | 'salary', id }
  let formType = 'in';
  let formCurrency = 'USD';
  let salCurrency = 'USD';
  let deferredInstallPrompt = null;
  let pinBuffer = '';
  let pinMode = 'unlock';

  // ---------- Helpers ----------
  const $ = (id) => document.getElementById(id);

  function pad(n) {
    return String(n).padStart(2, '0');
  }

  function todayDateStr(date = new Date()) {
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
  }

  function currentMonthStr(date = new Date()) {
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}`;
  }

  function nowTimeStr(date = new Date()) {
    return `${pad(date.getHours())}:${pad(date.getMinutes())}`;
  }

  function generateId(prefix = 'tx') {
    return `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 7)}`;
  }

  function nextRefNumber() {
    return `AS-${new Date().getFullYear()}-${String(state.seq).padStart(4, '0')}`;
  }

  function nextSalaryRefNumber() {
    return `SAL-${new Date().getFullYear()}-${String(state.salSeq).padStart(4, '0')}`;
  }

  function formatNumber(value, currency) {
    const num = Number(value) || 0;
    if (currency === 'USD') {
      return num.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
    }
    const isWhole = Math.abs(num - Math.round(num)) < 0.001;
    return num.toLocaleString('en-US', {
      minimumFractionDigits: isWhole ? 0 : 2,
      maximumFractionDigits: isWhole ? 0 : 2
    });
  }

  function formatMoney(value, currency) {
    const formatted = formatNumber(Math.abs(value), currency);
    const sign = value < 0 ? '-' : '';
    return currency === 'USD' ? `${sign}$${formatted}` : `${sign}${formatted} د.ع`;
  }

  function formatAmountSigned(tx) {
    const sign = tx.type === 'in' ? '+' : '-';
    const val = formatNumber(tx.amount, tx.currency);
    return tx.currency === 'USD' ? `${sign}$${val}` : `${sign}${val}`;
  }

  function formatTime12(time24) {
    if (!time24 || !time24.includes(':')) return time24 || '';
    const [hStr, mStr] = time24.split(':');
    let h = parseInt(hStr, 10);
    const period = h >= 12 ? 'م' : 'ص';
    h = h % 12 || 12;
    return `${h}:${mStr} ${period}`;
  }

  function formatDisplayDateTime(item) {
    return `${item.date} • ${formatTime12(item.time)}`;
  }

  function normalizeWhatsapp(raw) {
    const digits = String(raw || '').replace(/[^\d]/g, '');
    if (!digits) return '';
    if (digits.startsWith('00')) return digits.slice(2);
    if (digits.startsWith('964')) return digits;
    if (digits.startsWith('07') && digits.length === 11) return '964' + digits.slice(1);
    if (digits.startsWith('7') && digits.length === 10) return '964' + digits;
    return digits;
  }

  function buildWhatsappUrl(item, kind = 'tx') {
    const phone = normalizeWhatsapp(item.whatsapp);
    if (!phone) return '';
    const brand = state.settings.letterhead || DEFAULT_LETTERHEAD;
    const isSalary = kind === 'salary';
    const curName = item.currency === 'USD' ? 'دولار أمريكي ($)' : 'دينار عراقي (د.ع)';
    const amtText = formatMoney(item.amount, item.currency);
    const title = isSalary ? item.employee : item.title;
    const typeLabel = isSalary
      ? (item.status === 'delivered' ? 'تسليم راتب (تم التسليم)' : 'إشعار راتب (قيد الانتظار)')
      : (item.type === 'in' ? 'سند قبض / داخل' : 'سند صرف / خارج');

    const lines = [
      `*${brand}*`,
      `━━━━━━━━━━━━━━`,
      `📌 *${typeLabel}*`,
      `🔢 رقم السند: ${item.ref || '-'}`,
      `👤 الاسم / البيان: ${title}`,
      ...(isSalary && item.salaryMonth ? [`🗓 شهر الراتب: ${item.salaryMonth}`] : []),
      `💰 المبلغ: *${amtText}*`,
      `💵 العملة: ${curName}`,
      `📅 التاريخ والوقت: ${item.date} - ${formatTime12(item.time)}`,
      ...(item.note ? [`📝 ملاحظة: ${item.note}`] : []),
      `━━━━━━━━━━━━━━`,
      `تم الإرسال من تطبيق أحمد الساعاتي`
    ];
    return `https://wa.me/${phone}?text=${encodeURIComponent(lines.join('\n'))}`;
  }

  function escapeHtml(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  async function hashPin(pin) {
    if (window.crypto?.subtle) {
      const buf = new TextEncoder().encode('saati:' + pin);
      const digest = await window.crypto.subtle.digest('SHA-256', buf);
      return Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, '0')).join('');
    }
    return btoa('saati:' + pin);
  }

  let toastTimer = null;
  function showToast(message, isError = false) {
    const el = $('toast');
    el.textContent = message;
    el.className = 'toast show' + (isError ? ' error' : '');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('show'), 3200);
  }

  // ---------- Storage & Migration ----------
  function saveState() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch (_) {
      showToast('تعذر حفظ البيانات محلياً: المساحة ممتلئة', true);
    }
  }

  function migrateLoadedState(parsed) {
    const txs = Array.isArray(parsed.transactions) ? parsed.transactions : [];
    let sals = Array.isArray(parsed.salaries) ? parsed.salaries : [];

    // Migrate v1 salary-category transactions into standalone salaries list if salaries didn't exist yet
    if (!Array.isArray(parsed.salaries) && txs.length) {
      const keptTx = [];
      for (const tx of txs) {
        if (tx.category === 'توزيع رواتب' && tx.type === 'out') {
          sals.push({
            id: tx.id,
            ref: tx.ref || `SAL-${new Date().getFullYear()}-${String(sals.length + 1).padStart(4, '0')}`,
            employee: tx.title,
            currency: tx.currency,
            amount: tx.amount,
            salaryMonth: (tx.date || todayDateStr()).slice(0, 7),
            status: 'delivered',
            whatsapp: tx.whatsapp || '',
            date: tx.date || todayDateStr(),
            time: tx.time || nowTimeStr(),
            note: tx.note || '',
            createdAt: tx.createdAt || new Date().toISOString()
          });
        } else {
          keptTx.push(tx);
        }
      }
      parsed.transactions = keptTx;
    }

    state = {
      vault: {
        usd: Number(parsed.vault?.usd) || 0,
        iqd: Number(parsed.vault?.iqd) || 0
      },
      transactions: Array.isArray(parsed.transactions) ? parsed.transactions : [],
      salaries: sals,
      settings: Object.assign(state.settings, parsed.settings || {}),
      seq: Number(parsed.seq) || (txs.length + 1),
      salSeq: Number(parsed.salSeq) || (sals.length + 1)
    };
  }

  function loadState() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && (Array.isArray(parsed.transactions) || Array.isArray(parsed.salaries))) {
          migrateLoadedState(parsed);
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  function seedSampleData(replace = false) {
    const now = new Date();
    const d0 = todayDateStr(now);
    const d1 = todayDateStr(new Date(now.getTime() - 86400000));
    const d2 = todayDateStr(new Date(now.getTime() - 2 * 86400000));
    const month = currentMonthStr(now);

    const sampleTxs = [
      {
        id: generateId('tx'),
        ref: 'AS-2026-0001',
        type: 'in',
        currency: 'USD',
        amount: 5000,
        title: 'وارد من المكتب الرئيسي',
        category: 'إيداع خزينة',
        whatsapp: '07701234567',
        date: d2,
        time: '09:15',
        note: 'دفعة تمويل إضافية',
        createdAt: new Date(now.getTime() - 2 * 86400000).toISOString()
      },
      {
        id: generateId('tx'),
        ref: 'AS-2026-0002',
        type: 'in',
        currency: 'IQD',
        amount: 8500000,
        title: 'وارد تمويل صندوق الدينار',
        category: 'إيداع خزينة',
        whatsapp: '07801234567',
        date: d1,
        time: '10:30',
        note: 'رصيد إضافي للخزنة',
        createdAt: new Date(now.getTime() - 86400000).toISOString()
      },
      {
        id: generateId('tx'),
        ref: 'AS-2026-0003',
        type: 'out',
        currency: 'IQD',
        amount: 250000,
        title: 'مصروفات نقل وضيافة',
        category: 'مصروفات تشغيلية',
        whatsapp: '',
        date: d0,
        time: nowTimeStr(now),
        note: 'مصاريف يومية',
        createdAt: now.toISOString()
      }
    ];

    const sampleSalaries = [
      {
        id: generateId('sal'),
        ref: 'SAL-2026-0001',
        currency: 'USD',
        amount: 1200,
        salaryMonth: month,
        status: 'delivered',
        date: d1,
        time: '14:20',
        note: 'تسليم راتب نقداً',
        createdAt: new Date(now.getTime() - 86400000).toISOString()
      },
      {
        id: generateId('sal'),
        ref: 'SAL-2026-0002',
        currency: 'IQD',
        amount: 1250000,
        salaryMonth: month,
        status: 'delivered',
        date: d0,
        time: nowTimeStr(now),
        note: '',
        createdAt: now.toISOString()
      },
      {
        id: generateId('sal'),
        ref: 'SAL-2026-0003',
        currency: 'IQD',
        amount: 950000,
        salaryMonth: month,
        status: 'pending',
        date: d0,
        time: nowTimeStr(now),
        note: '',
        createdAt: now.toISOString()
      }
    ];

    if (replace) {
      state.vault = { usd: 10000, iqd: 15000000 };
      state.transactions = sampleTxs;
      state.salaries = sampleSalaries;
    } else {
      state.transactions = [...sampleTxs, ...state.transactions];
      state.salaries = [...sampleSalaries, ...state.salaries];
    }
    state.seq = Math.max(state.seq, state.transactions.length + 1);
    state.salSeq = Math.max(state.salSeq, state.salaries.length + 1);
    saveState();
  }

  // ---------- Calculations ----------
  function computeVaultTotals() {
    let usdIn = 0, usdOut = 0, iqdIn = 0, iqdOut = 0;
    for (const tx of state.transactions) {
      const amt = Number(tx.amount) || 0;
      if (tx.currency === 'USD') {
        if (tx.type === 'in') usdIn += amt;
        else usdOut += amt;
      } else {
        if (tx.type === 'in') iqdIn += amt;
        else iqdOut += amt;
      }
    }

    let salUsdDelivered = 0, salIqdDelivered = 0;
    let salUsdPending = 0, salIqdPending = 0;
    for (const s of state.salaries) {
      const amt = Number(s.amount) || 0;
      if (s.status === 'delivered') {
        if (s.currency === 'USD') salUsdDelivered += amt;
        else salIqdDelivered += amt;
      } else {
        if (s.currency === 'USD') salUsdPending += amt;
        else salIqdPending += amt;
      }
    }

    const vaultBaseUsd = Number(state.vault?.usd) || 0;
    const vaultBaseIqd = Number(state.vault?.iqd) || 0;

    const totalUsdOut = usdOut + salUsdDelivered;
    const totalIqdOut = iqdOut + salIqdDelivered;

    return {
      vaultBaseUsd,
      vaultBaseIqd,
      usdIn,
      usdOut: totalUsdOut,
      usdGenOut: usdOut,
      usdVaultNet: vaultBaseUsd + usdIn - totalUsdOut,
      iqdIn,
      iqdOut: totalIqdOut,
      iqdGenOut: iqdOut,
      iqdVaultNet: vaultBaseIqd + iqdIn - totalIqdOut,
      salUsdDelivered,
      salIqdDelivered,
      salUsdPending,
      salIqdPending
    };
  }

  function sortByDateTime(list) {
    return [...list].sort((a, b) => {
      const ka = `${a.date || ''}T${a.time || '00:00'}`;
      const kb = `${b.date || ''}T${b.time || '00:00'}`;
      if (kb !== ka) return kb.localeCompare(ka);
      return (b.createdAt || '').localeCompare(a.createdAt || '');
    });
  }

  function buildCombinedLedger() {
    const gen = state.transactions.map((tx) => ({
      ...tx,
      _kind: 'tx',
      _displayTitle: tx.title,
      _isSalary: false
    }));
    const sal = state.salaries
      .filter((s) => s.status === 'delivered')
      .map((s) => ({
        ...s,
        type: 'out',
        whatsapp: '',
        category: `تسليم راتب (${s.salaryMonth || ''})`,
        _kind: 'salary',
        _displayTitle: `تسليم راتب ${s.ref || ''}`.trim(),
        _isSalary: true
      }));
    return sortByDateTime([...gen, ...sal]);
  }

  function getFilteredLedger() {
    const q = filters.search.trim().toLowerCase();
    return buildCombinedLedger().filter((item) => {
      if (filters.type === 'in' && (item._isSalary || item.type !== 'in')) return false;
      if (filters.type === 'out' && (item._isSalary || item.type !== 'out')) return false;
      if (filters.type === 'salary' && !item._isSalary) return false;
      if (filters.currency !== 'all' && item.currency !== filters.currency) return false;
      if (filters.from && item.date < filters.from) return false;
      if (filters.to && item.date > filters.to) return false;
      if (q) {
        const hay = `${item._displayTitle} ${item.category} ${item.ref} ${item.whatsapp || ''} ${item.note || ''} ${item.date}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }

  function getFilteredSalaries() {
    const q = salaryFilters.search.trim().toLowerCase();
    return sortByDateTime(state.salaries).filter((s) => {
      if (salaryFilters.status !== 'all' && s.status !== salaryFilters.status) return false;
      if (salaryFilters.month && s.salaryMonth !== salaryFilters.month) return false;
      if (q) {
        const hay = `${s.amount} ${s.ref || ''} ${s.note || ''} ${s.salaryMonth || ''} ${s.date || ''}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }

  // ---------- Rendering ----------
  function renderTxItem(item) {
    const isIn = item.type === 'in';
    const curLabel = item.currency === 'USD' ? 'دولار USD' : 'عراقي IQD';
    const kind = item._kind || 'tx';
    const title = item._displayTitle || item.title || item.employee;
    const iconSvg = isIn
      ? '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M12 19V5m-6 6 6-6 6 6"/></svg>'
      : '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M12 5v14m6-6-6 6-6-6"/></svg>';
    const waUrl = item.whatsapp ? buildWhatsappUrl(item, kind) : '';

    return `
      <div class="tx-item" data-item-kind="${kind}" data-item-id="${escapeHtml(item.id)}">
        <div class="tx-icon ${isIn ? 'in' : 'out'}">${iconSvg}</div>
        <div class="tx-body">
          <div class="tx-title">${escapeHtml(title)}</div>
          <div class="tx-meta">
            <span class="tx-cat-badge">${escapeHtml(item.category || (kind === 'salary' ? 'تسليم راتب' : 'عام'))}</span>
            <span class="tabular">${escapeHtml(formatDisplayDateTime(item))}</span>
            ${waUrl ? `<a class="wa-badge-btn" href="${waUrl}" target="_blank" rel="noopener" data-stop-prop="1">واتساب ↗</a>` : ''}
          </div>
        </div>
        <div class="tx-amount-col">
          <div class="tx-amount ${isIn ? 'in' : 'out'} tabular">${escapeHtml(formatAmountSigned({ ...item, type: isIn ? 'in' : 'out' }))}</div>
          <span class="tx-currency-tag ${item.currency === 'USD' ? 'usd' : 'iqd'}">${curLabel}</span>
        </div>
      </div>
    `;
  }

  function renderEmptyState(title = 'لا توجد حركات مالية بعد', subtitle = 'اضغط على زر (+) لإضافة أول حركة مالية.') {
    return `
      <div class="empty-state">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round">
          <rect x="3" y="4" width="18" height="16" rx="3"/>
          <path d="M3 10h18M8 15h4"/>
        </svg>
        <h4>${escapeHtml(title)}</h4>
        <p>${escapeHtml(subtitle)}</p>
      </div>
    `;
  }

  function renderDashboard() {
    const t = computeVaultTotals();

    const usdEl = $('usdBalance');
    usdEl.classList.toggle('negative', t.usdVaultNet < 0);
    usdEl.innerHTML = `<span class="tabular">${t.usdVaultNet < 0 ? '-' : ''}${formatNumber(Math.abs(t.usdVaultNet), 'USD')}</span><span class="unit">$</span>`;
    $('usdIn').textContent = formatNumber(t.usdIn, 'USD');
    $('usdOut').textContent = formatNumber(t.usdOut, 'USD');
    $('usdVaultBase').textContent = formatMoney(t.vaultBaseUsd, 'USD');

    const iqdEl = $('iqdBalance');
    iqdEl.classList.toggle('negative', t.iqdVaultNet < 0);
    iqdEl.innerHTML = `<span class="tabular">${t.iqdVaultNet < 0 ? '-' : ''}${formatNumber(Math.abs(t.iqdVaultNet), 'IQD')}</span><span class="unit">د.ع</span>`;
    $('iqdIn').textContent = formatNumber(t.iqdIn, 'IQD');
    $('iqdOut').textContent = formatNumber(t.iqdOut, 'IQD');
    $('iqdVaultBase').textContent = formatMoney(t.vaultBaseIqd, 'IQD');

    const usdSum = t.usdIn + t.usdOut;
    const usdInPct = usdSum > 0 ? Math.round((t.usdIn / usdSum) * 100) : 50;
    const usdOutPct = usdSum > 0 ? 100 - usdInPct : 50;
    $('usdBarIn').style.width = `${usdInPct}%`;
    $('usdBarOut').style.width = `${usdOutPct}%`;
    $('usdRatioText').textContent = usdSum > 0 ? `${usdInPct}% / ${usdOutPct}%` : '0% / 0%';

    const iqdSum = t.iqdIn + t.iqdOut;
    const iqdInPct = iqdSum > 0 ? Math.round((t.iqdIn / iqdSum) * 100) : 50;
    const iqdOutPct = iqdSum > 0 ? 100 - iqdInPct : 50;
    $('iqdBarIn').style.width = `${iqdInPct}%`;
    $('iqdBarOut').style.width = `${iqdOutPct}%`;
    $('iqdRatioText').textContent = iqdSum > 0 ? `${iqdInPct}% / ${iqdOutPct}%` : '0% / 0%';

    const generalRecent = sortByDateTime(state.transactions).slice(0, 6).map((tx) => ({
      ...tx,
      _kind: 'tx',
      _displayTitle: tx.title
    }));
    $('txCountBadge').textContent = `${state.transactions.length} حركة • ${state.salaries.length} راتب`;
    $('recentTxList').innerHTML = generalRecent.length
      ? generalRecent.map(renderTxItem).join('')
      : renderEmptyState();
  }

  function renderSalaries() {
    const t = computeVaultTotals();
    $('salUsdDelivered').textContent = formatMoney(t.salUsdDelivered, 'USD');
    $('salIqdDelivered').textContent = formatMoney(t.salIqdDelivered, 'IQD');
    $('salUsdPending').textContent = formatMoney(t.salUsdPending, 'USD');
    $('salIqdPending').textContent = formatMoney(t.salIqdPending, 'IQD');

    const list = getFilteredSalaries();
    if (!list.length) {
      $('salariesList').innerHTML = renderEmptyState(
        'لا توجد سجلات تسليم رواتب',
        'اضغط على "+ تسليم راتب" لإدخال مبلغ الراتب مباشرةً.'
      );
      return;
    }

    $('salariesList').innerHTML = list.map((s) => {
      const delivered = s.status === 'delivered';
      return `
        <article class="salary-item ${delivered ? 'delivered' : 'pending'}">
          <div class="salary-item-top">
            <div style="min-width:0;">
              <div style="display:flex; align-items:center; gap:6px; flex-wrap:wrap;">
                <strong style="font-size:0.96rem;">تسليم راتب <span class="tabular" style="font-size:0.84rem; color:var(--text-muted);">${escapeHtml(s.ref || '')}</span></strong>
                <span class="salary-status-pill ${delivered ? 'delivered' : 'pending'}">${delivered ? 'تم التسليم' : 'قيد الانتظار'}</span>
              </div>
              <div class="tx-meta" style="margin-top:4px;">
                <span class="tx-cat-badge">شهر ${escapeHtml(s.salaryMonth || '-')}</span>
                <span class="tabular">${escapeHtml(formatDisplayDateTime(s))}</span>
              </div>
              ${s.note ? `<div style="font-size:0.77rem; color:var(--text-muted); margin-top:2px;">${escapeHtml(s.note)}</div>` : ''}
            </div>
            <div class="tx-amount-col">
              <div class="tx-amount ${delivered ? 'out' : ''} tabular" style="${!delivered ? 'color:var(--gold);' : ''}">
                ${escapeHtml(formatMoney(s.amount, s.currency))}
              </div>
              <span class="tx-currency-tag ${s.currency === 'USD' ? 'usd' : 'iqd'}">${s.currency === 'USD' ? 'USD $' : 'IQD د.ع'}</span>
            </div>
          </div>
          <div class="salary-item-actions">
            ${!delivered ? `<button class="btn btn-primary btn-sm" data-mark-delivered="${escapeHtml(s.id)}">✓ تأكيد التسليم</button>` : ''}
            <button class="btn btn-outline btn-sm" data-edit-salary="${escapeHtml(s.id)}">تعديل</button>
            <button class="btn btn-danger btn-sm" data-delete-salary="${escapeHtml(s.id)}">حذف</button>
          </div>
        </article>
      `;
    }).join('');
  }

  function renderLedger() {
    const list = getFilteredLedger();
    let usdNet = 0, iqdNet = 0;
    for (const item of list) {
      const signed = item.type === 'in' ? Number(item.amount) : -Number(item.amount);
      if (item.currency === 'USD') usdNet += signed;
      else iqdNet += signed;
    }
    $('filteredUsdNet').textContent = formatMoney(usdNet, 'USD');
    $('filteredIqdNet').textContent = formatMoney(iqdNet, 'IQD');
    $('fullTxList').innerHTML = list.length ? list.map(renderTxItem).join('') : renderEmptyState('لا توجد نتائج مطابقة للبحث');
  }

  function renderLetterhead() {
    const title = ($('lhTitle').value || state.settings.letterhead || DEFAULT_LETTERHEAD).trim();
    const curFilter = $('lhCurrency').value;
    const typeFilter = $('lhType').value;
    const note = ($('lhRecipient').value || '').trim();

    $('sheetSubheading').textContent = title;
    const now = new Date();
    $('sheetDate').textContent = todayDateStr(now);
    $('sheetTime').textContent = formatTime12(nowTimeStr(now));

    const rows = buildCombinedLedger().filter((item) => {
      if (curFilter !== 'all' && item.currency !== curFilter) return false;
      if (typeFilter === 'in' && (item._isSalary || item.type !== 'in')) return false;
      if (typeFilter === 'out' && (item._isSalary || item.type !== 'out')) return false;
      if (typeFilter === 'salary' && !item._isSalary) return false;
      return true;
    });

    $('sheetCount').textContent = rows.length;
    const noteEl = $('sheetNoteRow');
    if (note) {
      noteEl.style.display = 'block';
      noteEl.textContent = note;
    } else {
      noteEl.style.display = 'none';
    }

    const t = computeVaultTotals();
    const summaryBoxes = [];
    if (curFilter === 'all' || curFilter === 'USD') {
      summaryBoxes.push(`
        <div class="paper-sum-box">
          <h5>ملخص الخزنة — الدولار الأمريكي ($)</h5>
          <div class="paper-sum-row"><span>رصيد الخزنة الأساسي:</span><strong class="tabular">${formatMoney(t.vaultBaseUsd, 'USD')}</strong></div>
          <div class="paper-sum-row"><span>إجمالي الداخل:</span><strong class="tabular" style="color:#059669;">${formatMoney(t.usdIn, 'USD')}</strong></div>
          <div class="paper-sum-row"><span>الخارج + الرواتب المسلّمة:</span><strong class="tabular" style="color:#dc2626;">${formatMoney(t.usdOut, 'USD')}</strong></div>
          <div class="paper-sum-row" style="border-top:1px solid #d6e0db; margin-top:4px; padding-top:4px;"><span>رصيدي الحالي بالخزنة:</span><strong class="tabular">${formatMoney(t.usdVaultNet, 'USD')}</strong></div>
        </div>
      `);
    }
    if (curFilter === 'all' || curFilter === 'IQD') {
      summaryBoxes.push(`
        <div class="paper-sum-box">
          <h5>ملخص الخزنة — الدينار العراقي (د.ع)</h5>
          <div class="paper-sum-row"><span>رصيد الخزنة الأساسي:</span><strong class="tabular">${formatMoney(t.vaultBaseIqd, 'IQD')}</strong></div>
          <div class="paper-sum-row"><span>إجمالي الداخل:</span><strong class="tabular" style="color:#059669;">${formatMoney(t.iqdIn, 'IQD')}</strong></div>
          <div class="paper-sum-row"><span>الخارج + الرواتب المسلّمة:</span><strong class="tabular" style="color:#dc2626;">${formatMoney(t.iqdOut, 'IQD')}</strong></div>
          <div class="paper-sum-row" style="border-top:1px solid #d6e0db; margin-top:4px; padding-top:4px;"><span>رصيدي الحالي بالخزنة:</span><strong class="tabular">${formatMoney(t.iqdVaultNet, 'IQD')}</strong></div>
        </div>
      `);
    }
    $('sheetSummaryGrid').innerHTML = summaryBoxes.join('');
    $('sheetSummaryGrid').style.gridTemplateColumns = summaryBoxes.length === 1 ? '1fr' : '1fr 1fr';

    if (!rows.length) {
      $('sheetTableBody').innerHTML = '<tr><td colspan="8" style="text-align:center; padding:18px; color:#526860;">لا توجد سجلات للعرض ضمن هذا الكشف</td></tr>';
      return;
    }

    $('sheetTableBody').innerHTML = rows.map((item, idx) => `
      <tr>
        <td class="tabular">${idx + 1}</td>
        <td class="tabular">${escapeHtml(item.ref || '-')}</td>
        <td style="font-weight:700; color:${item.type === 'in' ? '#059669' : '#dc2626'};">${item._isSalary ? 'تسليم راتب' : (item.type === 'in' ? 'داخل' : 'خارج')}</td>
        <td><strong>${escapeHtml(item._displayTitle)}</strong>${item.note ? `<div style="font-size:0.72rem; color:#526860;">${escapeHtml(item.note)}</div>` : ''}</td>
        <td class="tabular" style="font-size:0.72rem;">${escapeHtml(item.whatsapp || '-')}</td>
        <td class="tabular" style="font-weight:700;">${formatNumber(item.amount, item.currency)}</td>
        <td>${item.currency === 'USD' ? 'USD $' : 'د.ع'}</td>
        <td class="tabular" style="white-space:nowrap;">${escapeHtml(item.date)}<br/>${escapeHtml(formatTime12(item.time))}</td>
      </tr>
    `).join('');
  }

  function renderAll() {
    $('homeBannerTitle').textContent = state.settings.letterhead || DEFAULT_LETTERHEAD;
    document.querySelectorAll('.brand-subtitle').forEach((el) => {
      el.textContent = state.settings.letterhead || DEFAULT_LETTERHEAD;
    });
    renderDashboard();
    renderSalaries();
    renderLedger();
    renderLetterhead();
    updateDriveUI();
  }

  // ---------- Theme & Clock ----------
  function applyTheme(theme) {
    state.settings.theme = theme === 'dark' ? 'dark' : 'light';
    document.documentElement.setAttribute('data-theme', state.settings.theme);
    const isDark = state.settings.theme === 'dark';
    $('toggleDarkTheme').checked = isDark;
    $('iconMoon').style.display = isDark ? 'none' : 'block';
    $('iconSun').style.display = isDark ? 'block' : 'none';
    saveState();
  }

  function updateClock() {
    const now = new Date();
    $('liveTime').textContent = formatTime12(`${pad(now.getHours())}:${pad(now.getMinutes())}`) + ` (${pad(now.getSeconds())})`;
    $('liveDate').textContent = todayDateStr(now);
  }

  // ---------- Navigation ----------
  function switchTab(tabName) {
    document.querySelectorAll('.tab-panel').forEach((p) => p.classList.remove('active'));
    document.querySelectorAll('.nav-item').forEach((b) => b.classList.toggle('active', b.dataset.tab === tabName));
    const target = $(`tab-${tabName}`);
    if (target) target.classList.add('active');
    if (tabName === 'salaries') renderSalaries();
    if (tabName === 'letterhead') renderLetterhead();
    if (tabName === 'ledger') renderLedger();
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  // ---------- Modals ----------
  function openModal(id) { $(id).classList.add('open'); }
  function closeModal(id) { $(id).classList.remove('open'); }

  function updateVaultPreview() {
    const baseUsd = parseFloat($('vaultUsdInput').value) || 0;
    const baseIqd = parseFloat($('vaultIqdInput').value) || 0;
    const t = computeVaultTotals();
    const previewUsd = baseUsd + t.usdIn - t.usdOut;
    const previewIqd = baseIqd + t.iqdIn - t.iqdOut;
    $('vaultPreviewUsd').textContent = formatMoney(previewUsd, 'USD');
    $('vaultPreviewIqd').textContent = formatMoney(previewIqd, 'IQD');
  }

  function openVaultModal(focusCurrency = 'USD') {
    $('vaultUsdInput').value = Number(state.vault?.usd) || 0;
    $('vaultIqdInput').value = Number(state.vault?.iqd) || 0;
    updateVaultPreview();
    openModal('vaultModal');
    setTimeout(() => $(focusCurrency === 'IQD' ? 'vaultIqdInput' : 'vaultUsdInput').focus(), 120);
  }

  function renderQuickAmountChips(containerId, currency) {
    const presets = currency === 'USD'
      ? [50, 100, 250, 500, 1000, 5000]
      : [25000, 50000, 100000, 250000, 500000, 1000000];
    $(containerId).innerHTML = presets.map((amt) =>
      `<button type="button" class="quick-amt-chip tabular" data-preset="${amt}">${currency === 'USD' ? '$' + amt.toLocaleString('en-US') : amt.toLocaleString('en-US')}</button>`
    ).join('');
  }

  function setFormType(type) {
    formType = type === 'out' ? 'out' : 'in';
    $('segTypeIn').className = 'seg-btn' + (formType === 'in' ? ' active-in' : '');
    $('segTypeOut').className = 'seg-btn' + (formType === 'out' ? ' active-out' : '');
  }

  function setFormCurrency(cur) {
    formCurrency = cur === 'IQD' ? 'IQD' : 'USD';
    $('segCurUsd').className = 'seg-btn' + (formCurrency === 'USD' ? ' active-usd' : '');
    $('segCurIqd').className = 'seg-btn' + (formCurrency === 'IQD' ? ' active-iqd' : '');
    renderQuickAmountChips('quickAmountsRow', formCurrency);
  }

  function setSalCurrency(cur) {
    salCurrency = cur === 'IQD' ? 'IQD' : 'USD';
    $('segSalUsd').className = 'seg-btn' + (salCurrency === 'USD' ? ' active-usd' : '');
    $('segSalIqd').className = 'seg-btn' + (salCurrency === 'IQD' ? ' active-iqd' : '');
    renderQuickAmountChips('salQuickAmountsRow', salCurrency);
  }

  function openNewTxModal(defaultType = 'in', defaultCurrency = 'USD') {
    $('txModalTitle').textContent = 'إضافة حركة (داخل / خارج)';
    $('btnSaveTx').textContent = 'حفظ الحركة';
    $('txId').value = '';
    $('txAmount').value = '';
    $('txTitle').value = '';
    $('txWhatsapp').value = '';
    $('txCategory').value = defaultType === 'in' ? 'إيداع خزينة' : 'مصروفات تشغيلية';
    $('txRef').value = nextRefNumber();
    $('txDate').value = todayDateStr();
    $('txTime').value = nowTimeStr();
    $('txNote').value = '';
    setFormType(defaultType);
    setFormCurrency(defaultCurrency);
    openModal('txModal');
    setTimeout(() => $('txAmount').focus(), 120);
  }

  function openEditTxModal(tx) {
    $('txModalTitle').textContent = 'تعديل الحركة المالية';
    $('btnSaveTx').textContent = 'حفظ التعديلات';
    $('txId').value = tx.id;
    $('txAmount').value = tx.amount;
    $('txTitle').value = tx.title;
    $('txWhatsapp').value = tx.whatsapp || '';
    $('txCategory').value = tx.category || 'أخرى';
    $('txRef').value = tx.ref || '';
    $('txDate').value = tx.date || todayDateStr();
    $('txTime').value = tx.time || nowTimeStr();
    $('txNote').value = tx.note || '';
    setFormType(tx.type);
    setFormCurrency(tx.currency);
    openModal('txModal');
  }

  function openNewSalaryModal() {
    $('salaryModalTitle').textContent = 'تسليم راتب (مبلغ فقط)';
    $('btnSaveSalary').textContent = 'حفظ تسليم الراتب';
    $('salId').value = '';
    $('salAmount').value = '';
    $('salMonth').value = currentMonthStr();
    $('salStatus').value = 'delivered';
    $('salDate').value = todayDateStr();
    $('salTime').value = nowTimeStr();
    $('salRef').value = nextSalaryRefNumber();
    $('salNote').value = '';
    setSalCurrency('IQD');
    openModal('salaryModal');
    setTimeout(() => $('salAmount').focus(), 120);
  }

  function openEditSalaryModal(sal) {
    $('salaryModalTitle').textContent = 'تعديل سجل راتب';
    $('btnSaveSalary').textContent = 'حفظ التعديلات';
    $('salId').value = sal.id;
    $('salAmount').value = sal.amount;
    $('salMonth').value = sal.salaryMonth || currentMonthStr();
    $('salStatus').value = sal.status || 'delivered';
    $('salDate').value = sal.date || todayDateStr();
    $('salTime').value = sal.time || nowTimeStr();
    $('salRef').value = sal.ref || '';
    $('salNote').value = sal.note || '';
    setSalCurrency(sal.currency);
    openModal('salaryModal');
  }

  function openDetailModal(kind, id) {
    const item = kind === 'salary'
      ? state.salaries.find((s) => s.id === id)
      : state.transactions.find((t) => t.id === id);
    if (!item) return;

    activeDetail = { kind, id };
    const isSalary = kind === 'salary';
    const isIn = !isSalary && item.type === 'in';
    const title = isSalary ? `تسليم راتب ${item.ref || ''}`.trim() : item.title;
    const waUrl = (!isSalary && item.whatsapp) ? buildWhatsappUrl(item, kind) : '';

    $('detailContent').innerHTML = `
      <div style="text-align:center; margin-bottom:14px;">
        <div class="tx-currency-tag ${item.currency === 'USD' ? 'usd' : 'iqd'}" style="font-size:0.8rem; margin-bottom:6px;">
          ${isSalary ? 'تسليم راتب' : (isIn ? '↑ حركة داخل (إيراد)' : '↓ حركة خارج (صرف)')} • ${item.currency === 'USD' ? 'دولار أمريكي' : 'دينار عراقي'}
        </div>
        <div class="tabular" style="font-size:2rem; font-weight:800; color:${isIn ? 'var(--in-color)' : 'var(--out-color)'};">
          ${escapeHtml(isIn ? '+' : '-')}${escapeHtml(formatMoney(item.amount, item.currency))}
        </div>
      </div>
      <div class="receipt-box">
        <div class="receipt-row"><span>المناشيت</span><strong>${escapeHtml(state.settings.letterhead || DEFAULT_LETTERHEAD)}</strong></div>
        <div class="receipt-row"><span>${isSalary ? 'نوع السند' : 'البيان / المستلم'}</span><strong>${escapeHtml(title)}</strong></div>
        ${isSalary ? `<div class="receipt-row"><span>شهر الراتب</span><strong class="tabular">${escapeHtml(item.salaryMonth || '-')}</strong></div>` : ''}
        <div class="receipt-row"><span>رقم السند</span><strong class="tabular">${escapeHtml(item.ref || '-')}</strong></div>
        ${!isSalary ? `<div class="receipt-row"><span>رقم الواتساب</span><strong class="tabular">${escapeHtml(item.whatsapp || 'غير مسجل')}</strong></div>` : ''}
        <div class="receipt-row"><span>التاريخ والوقت</span><strong class="tabular">${escapeHtml(formatDisplayDateTime(item))}</strong></div>
        ${item.note ? `<div class="receipt-row"><span>ملاحظات</span><strong>${escapeHtml(item.note)}</strong></div>` : ''}
      </div>
    `;

    const waBtn = $('btnSendDetailWhatsapp');
    if (waUrl) {
      waBtn.style.display = 'inline-flex';
      waBtn.onclick = () => window.open(waUrl, '_blank', 'noopener');
    } else {
      waBtn.style.display = 'none';
      waBtn.onclick = null;
    }

    openModal('detailModal');
  }

  // ---------- Backup & Restore ----------
  function buildBackupPayload() {
    return {
      app: 'أحمد الساعاتي لتوزيع الرواتب',
      schemaVersion: 2,
      exportedAt: new Date().toISOString(),
      developer: 'جميع الحقوق محفوظة ل زيد اياد',
      vault: state.vault,
      seq: state.seq,
      salSeq: state.salSeq,
      letterhead: state.settings.letterhead,
      transactions: state.transactions,
      salaries: state.salaries
    };
  }

  function applyBackupPayload(payload) {
    if (!payload || (!Array.isArray(payload.transactions) && !Array.isArray(payload.salaries))) {
      throw new Error('ملف النسخة الاحتياطية غير صالح.');
    }
    migrateLoadedState({
      ...payload,
      settings: {
        ...state.settings,
        letterhead: payload.letterhead || state.settings.letterhead
      }
    });
    $('settingLetterhead').value = state.settings.letterhead;
    $('lhTitle').value = state.settings.letterhead;
    saveState();
    renderAll();
  }

  // ---------- CSV & JSON Export ----------
  function exportCsv() {
    const rows = buildCombinedLedger();
    if (!rows.length) {
      showToast('لا توجد بيانات للتصدير', true);
      return;
    }
    const headers = ['رقم السند', 'النوع', 'العملة', 'المبلغ', 'الاسم / البيان', 'رقم الواتساب', 'التصنيف', 'التاريخ', 'الوقت', 'ملاحظات'];
    const csvCell = (val) => `"${String(val ?? '').replace(/"/g, '""')}"`;
    const t = computeVaultTotals();
    const lines = [
      csvCell(state.settings.letterhead || DEFAULT_LETTERHEAD),
      csvCell(`رصيدي الحالي بالخزنة USD: ${formatMoney(t.usdVaultNet, 'USD')} | IQD: ${formatMoney(t.iqdVaultNet, 'IQD')}`),
      headers.map(csvCell).join(','),
      ...rows.map((item) => [
        item.ref || '',
        item._isSalary ? 'تسليم راتب' : (item.type === 'in' ? 'داخل' : 'خارج'),
        item.currency === 'USD' ? 'USD' : 'IQD',
        item.amount,
        item._displayTitle,
        item.whatsapp || '',
        item.category || '',
        item.date,
        item.time,
        item.note || ''
      ].map(csvCell).join(','))
    ];
    const blob = new Blob(['\uFEFF' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8;' });
    downloadBlob(blob, `ahmed-alsaati-statement-${todayDateStr()}.csv`);
    showToast('تم تصدير ملف Excel (CSV) بنجاح');
  }

  function exportLocalJson() {
    const blob = new Blob([JSON.stringify(buildBackupPayload(), null, 2)], { type: 'application/json;charset=utf-8;' });
    downloadBlob(blob, `ahmed-alsaati-backup-${todayDateStr()}.json`);
    state.settings.lastBackupAt = new Date().toISOString();
    state.settings.lastBackupSource = 'ملف محلي';
    saveState();
    updateDriveUI();
    showToast('تم حفظ النسخة الاحتياطية على جهازك');
  }

  function downloadBlob(blob, filename) {
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  // ---------- Google Drive UI ----------
  function updateDriveUI() {
    const connected = DriveBackupService.isConnected();
    const badge = $('driveStatusBadge');
    badge.textContent = connected ? 'متصل بكوكل درايف' : 'غير متصل';
    badge.classList.toggle('connected', connected);

    $('btnHeaderDrive').classList.toggle('synced', connected);
    $('btnDriveUpload').disabled = !connected;
    $('btnDriveList').disabled = !connected;
    $('btnDriveDisconnect').style.display = connected ? 'inline-flex' : 'none';
    $('btnDriveConnect').textContent = connected ? 'تحديث الاتصال' : 'ربط كوكل درايف';

    const profile = DriveBackupService.getUserProfile();
    const userEl = $('driveUserInfo');
    if (connected && profile?.email) {
      userEl.style.display = 'block';
      userEl.textContent = `الحساب المتصل: ${profile.email}`;
    } else {
      userEl.style.display = 'none';
    }

    const lastEl = $('driveLastBackup');
    if (state.settings.lastBackupAt) {
      const dt = new Date(state.settings.lastBackupAt);
      lastEl.textContent = `آخر نسخة احتياطية: ${todayDateStr(dt)} ${formatTime12(nowTimeStr(dt))} (${state.settings.lastBackupSource || 'حفظ'})`;
    } else {
      lastEl.textContent = 'لم يتم إنشاء نسخة احتياطية بعد.';
    }
  }

  async function refreshDriveBackups() {
    const container = $('driveBackupsContainer');
    container.innerHTML = '<div style="text-align:center; padding:12px; color:var(--text-muted); font-size:0.84rem;">جاري جلب النسخ الاحتياطية من كوكل درايف...</div>';
    try {
      const files = await DriveBackupService.listBackups();
      if (!files.length) {
        container.innerHTML = '<div style="text-align:center; padding:12px; color:var(--text-muted); font-size:0.84rem;">لا توجد نسخ محفوظة في مجلد AhmedAlSaati_Backups حتى الآن.</div>';
        return;
      }
      container.innerHTML = files.map((f) => {
        const dt = f.createdTime ? new Date(f.createdTime) : null;
        const when = dt ? `${todayDateStr(dt)} • ${formatTime12(nowTimeStr(dt))}` : '';
        const kb = f.size ? `${Math.max(1, Math.round(Number(f.size) / 1024))} KB` : '';
        return `
          <div class="backup-item">
            <div class="backup-meta" style="min-width:0;">
              <strong style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${escapeHtml(f.name)}</strong>
              <span>${escapeHtml(when)} ${kb ? '• ' + kb : ''}</span>
            </div>
            <div style="display:flex; gap:6px; flex-shrink:0;">
              <button class="btn btn-primary btn-sm" data-restore-id="${escapeHtml(f.id)}">استعادة</button>
              <button class="btn btn-danger btn-sm" data-delete-drive-id="${escapeHtml(f.id)}" title="حذف">✕</button>
            </div>
          </div>
        `;
      }).join('');
    } catch (err) {
      container.innerHTML = '';
      showToast(err.message, true);
    }
  }

  // ---------- Daily 8:00 PM Summary Notification ----------
  function computeDailySummary(dateStr = todayDateStr()) {
    let usdIn = 0, usdOut = 0, iqdIn = 0, iqdOut = 0;
    let usdSal = 0, iqdSal = 0;
    let txCount = 0, salCount = 0;

    for (const tx of state.transactions) {
      if (tx.date !== dateStr) continue;
      txCount += 1;
      const amt = Number(tx.amount) || 0;
      if (tx.currency === 'USD') {
        if (tx.type === 'in') usdIn += amt;
        else usdOut += amt;
      } else {
        if (tx.type === 'in') iqdIn += amt;
        else iqdOut += amt;
      }
    }

    for (const s of state.salaries) {
      if (s.status !== 'delivered' || s.date !== dateStr) continue;
      salCount += 1;
      const amt = Number(s.amount) || 0;
      if (s.currency === 'USD') usdSal += amt;
      else iqdSal += amt;
    }

    const vault = computeVaultTotals();
    return {
      dateStr,
      usdIn,
      usdOut: usdOut + usdSal,
      usdGenOut: usdOut,
      usdSal,
      usdNet: usdIn - (usdOut + usdSal),
      iqdIn,
      iqdOut: iqdOut + iqdSal,
      iqdGenOut: iqdOut,
      iqdSal,
      iqdNet: iqdIn - (iqdOut + iqdSal),
      txCount,
      salCount,
      vaultUsd: vault.usdVaultNet,
      vaultIqd: vault.iqdVaultNet
    };
  }

  function buildDailySummaryText(sum) {
    const brand = state.settings.letterhead || DEFAULT_LETTERHEAD;
    return [
      `*${brand}*`,
      `📊 *ملخص نهاية اليوم* (${sum.dateStr})`,
      `━━━━━━━━━━━━━━`,
      `💵 *الدولار الأمريكي ($)*`,
      `• داخل اليوم: ${formatMoney(sum.usdIn, 'USD')}`,
      `• خارج اليوم: ${formatMoney(sum.usdGenOut, 'USD')}`,
      `• رواتب مسلّمة: ${formatMoney(sum.usdSal, 'USD')}`,
      `• صافي اليوم: ${formatMoney(sum.usdNet, 'USD')}`,
      `• رصيدي الحالي بالخزنة: *${formatMoney(sum.vaultUsd, 'USD')}*`,
      `━━━━━━━━━━━━━━`,
      `🪙 *الدينار العراقي (د.ع)*`,
      `• داخل اليوم: ${formatMoney(sum.iqdIn, 'IQD')}`,
      `• خارج اليوم: ${formatMoney(sum.iqdGenOut, 'IQD')}`,
      `• رواتب مسلّمة: ${formatMoney(sum.iqdSal, 'IQD')}`,
      `• صافي اليوم: ${formatMoney(sum.iqdNet, 'IQD')}`,
      `• رصيدي الحالي بالخزنة: *${formatMoney(sum.vaultIqd, 'IQD')}*`,
      `━━━━━━━━━━━━━━`,
      `عدد الحركات: ${sum.txCount} | عدد الرواتب المسلّمة: ${sum.salCount}`
    ].join('\n');
  }

  function updateDailyNotifUI() {
    const enabled = state.settings.dailySummaryEnabled !== false;
    $('toggleDailySummary').checked = enabled;
    $('dailySummaryTime').value = state.settings.dailySummaryTime || '20:00';
    const perm = ('Notification' in window) ? Notification.permission : 'unsupported';
    const statusEl = $('dailyNotifStatusText');
    const timeLabel = formatTime12(state.settings.dailySummaryTime || '20:00');
    if (!enabled) {
      statusEl.textContent = 'متوقف مؤقتاً';
    } else if (perm === 'granted') {
      statusEl.textContent = `مفعّل يومياً الساعة ${timeLabel} (إشعارات الجهاز مسموحة)`;
    } else if (perm === 'denied') {
      statusEl.textContent = `ملخص داخل التطبيق الساعة ${timeLabel} (إشعارات المتصفح محظورة)`;
    } else if (perm === 'unsupported') {
      statusEl.textContent = `ملخص داخل التطبيق يومياً الساعة ${timeLabel}`;
    } else {
      statusEl.textContent = `يعمل يومياً الساعة ${timeLabel} — اضغط تفعيل الإشعارات`;
    }
  }

  async function fireOsNotification(sum) {
    if (!('Notification' in window) || Notification.permission !== 'granted') return;
    const title = `ملخص نهاية اليوم — ${state.settings.letterhead || DEFAULT_LETTERHEAD}`;
    const body =
      `دولار: داخل ${formatMoney(sum.usdIn, 'USD')} | خارج ${formatMoney(sum.usdOut, 'USD')}\n` +
      `عراقي: داخل ${formatMoney(sum.iqdIn, 'IQD')} | خارج ${formatMoney(sum.iqdOut, 'IQD')}`;
    const options = {
      body,
      icon: './icons/icon-192.png',
      badge: './icons/icon-192.png',
      tag: `daily-summary-${sum.dateStr}`,
      dir: 'rtl',
      lang: 'ar',
      requireInteraction: true
    };
    try {
      const reg = await navigator.serviceWorker?.getRegistration?.();
      if (reg && reg.showNotification) {
        await reg.showNotification(title, options);
        return;
      }
      const n = new Notification(title, options);
      n.onclick = () => {
        window.focus();
        openDailySummaryModal(sum.dateStr, false);
      };
    } catch (_) {}
  }

  function openDailySummaryModal(dateStr = todayDateStr(), triggerNotif = false) {
    const sum = computeDailySummary(dateStr);
    const timeLabel = formatTime12(state.settings.dailySummaryTime || '20:00');
    $('dailySummaryTitle').textContent = `ملخص نهاية اليوم (${sum.dateStr})`;
    $('dailySummarySubtitle').textContent = `${state.settings.letterhead || DEFAULT_LETTERHEAD} • الموعد اليومي ${timeLabel}`;
    $('dailySummaryBody').innerHTML = `
      <div class="summary-strip" style="margin-bottom:10px;">
        <div class="mini-summary" style="border-color:rgba(16,185,129,0.35);">
          <span>الدولار اليوم ($)</span>
          <div style="font-size:0.78rem; margin-top:4px; color:var(--in-color); font-weight:700;">داخل: <span class="tabular">${formatMoney(sum.usdIn, 'USD')}</span></div>
          <div style="font-size:0.78rem; color:var(--out-color); font-weight:700;">خارج + رواتب: <span class="tabular">${formatMoney(sum.usdOut, 'USD')}</span></div>
          <div style="font-size:0.78rem; margin-top:4px; border-top:1px dashed var(--border); padding-top:4px;">الصافي اليوم: <strong class="tabular" style="display:inline;">${formatMoney(sum.usdNet, 'USD')}</strong></div>
        </div>
        <div class="mini-summary" style="border-color:rgba(201,150,46,0.4);">
          <span>العراقي اليوم (د.ع)</span>
          <div style="font-size:0.78rem; margin-top:4px; color:var(--in-color); font-weight:700;">داخل: <span class="tabular">${formatMoney(sum.iqdIn, 'IQD')}</span></div>
          <div style="font-size:0.78rem; color:var(--out-color); font-weight:700;">خارج + رواتب: <span class="tabular">${formatMoney(sum.iqdOut, 'IQD')}</span></div>
          <div style="font-size:0.78rem; margin-top:4px; border-top:1px dashed var(--border); padding-top:4px;">الصافي اليوم: <strong class="tabular" style="display:inline;">${formatMoney(sum.iqdNet, 'IQD')}</strong></div>
        </div>
      </div>
      <div class="receipt-box" style="margin-bottom:0;">
        <div class="receipt-row"><span>عدد حركات اليوم (داخل/خارج)</span><strong class="tabular">${sum.txCount} حركة</strong></div>
        <div class="receipt-row"><span>الرواتب المسلّمة اليوم</span><strong class="tabular">${sum.salCount} راتب</strong></div>
        <div class="receipt-row"><span>رصيدي الحالي بالخزنة ($)</span><strong class="tabular" style="color:var(--in-color);">${formatMoney(sum.vaultUsd, 'USD')}</strong></div>
        <div class="receipt-row"><span>رصيدي الحالي بالخزنة (د.ع)</span><strong class="tabular" style="color:var(--gold);">${formatMoney(sum.vaultIqd, 'IQD')}</strong></div>
      </div>
    `;
    $('btnShareDailyWhatsapp').onclick = () => {
      const text = encodeURIComponent(buildDailySummaryText(sum));
      window.open(`https://wa.me/?text=${text}`, '_blank', 'noopener');
    };
    openModal('dailySummaryModal');
    if (triggerNotif) {
      fireOsNotification(sum);
    }
  }

  function checkDailySummarySchedule() {
    if (state.settings.dailySummaryEnabled === false) return;
    const now = new Date();
    const today = todayDateStr(now);
    if (state.settings.lastDailySummaryDate === today) return;

    const targetTime = state.settings.dailySummaryTime || '20:00';
    const [th, tm] = targetTime.split(':').map((n) => parseInt(n, 10));
    const currentMinutes = now.getHours() * 60 + now.getMinutes();
    const targetMinutes = (Number.isFinite(th) ? th : 20) * 60 + (Number.isFinite(tm) ? tm : 0);

    if (currentMinutes >= targetMinutes) {
      state.settings.lastDailySummaryDate = today;
      saveState();
      openDailySummaryModal(today, true);
      showToast(`وصل ملخص نهاية اليوم الساعة ${formatTime12(targetTime)}`);
    }
  }

  // ---------- PIN Lock ----------
  function updatePinDots() {
    document.querySelectorAll('#pinDots .pin-dot').forEach((dot, idx) => {
      dot.classList.toggle('filled', idx < pinBuffer.length);
    });
  }

  function showPinScreen(mode, message) {
    pinMode = mode;
    pinBuffer = '';
    $('pinMessage').textContent = message;
    updatePinDots();
    $('pinOverlay').classList.add('open');
  }

  function hidePinScreen() {
    pinBuffer = '';
    updatePinDots();
    $('pinOverlay').classList.remove('open');
  }

  async function handlePinDigit(val) {
    if (val === 'clear') { pinBuffer = ''; updatePinDots(); return; }
    if (val === 'back') { pinBuffer = pinBuffer.slice(0, -1); updatePinDots(); return; }
    if (pinBuffer.length >= 4) return;
    pinBuffer += val;
    updatePinDots();
    if (pinBuffer.length === 4) {
      const hashed = await hashPin(pinBuffer);
      if (pinMode === 'setup') {
        state.settings.pinEnabled = true;
        state.settings.pinHash = hashed;
        saveState();
        $('togglePinLock').checked = true;
        hidePinScreen();
        showToast('تم تفعيل رمز القفل بنجاح');
      } else if (hashed === state.settings.pinHash) {
        hidePinScreen();
      } else {
        pinBuffer = '';
        updatePinDots();
        $('pinMessage').textContent = 'الرمز غير صحيح، حاول مرة أخرى';
        setTimeout(() => {
          if ($('pinOverlay').classList.contains('open')) {
            $('pinMessage').textContent = 'أدخل رمز الدخول المكوّن من 4 أرقام';
          }
        }, 1500);
      }
    }
  }

  // ---------- Events ----------
  function bindEvents() {
    document.querySelectorAll('.nav-item').forEach((btn) => {
      btn.addEventListener('click', () => switchTab(btn.dataset.tab));
    });

    $('btnViewAllLedger').addEventListener('click', () => switchTab('ledger'));
    $('btnHeaderDrive').addEventListener('click', () => switchTab('settings'));
    $('btnThemeToggle').addEventListener('click', () => applyTheme(state.settings.theme === 'dark' ? 'light' : 'dark'));
    $('toggleDarkTheme').addEventListener('change', (e) => applyTheme(e.target.checked ? 'dark' : 'light'));

    // Vault modal
    $('btnOpenVaultModal').addEventListener('click', () => openVaultModal('USD'));
    document.querySelectorAll('[data-open-vault]').forEach((btn) => {
      btn.addEventListener('click', () => openVaultModal(btn.dataset.openVault));
    });
    $('vaultUsdInput').addEventListener('input', updateVaultPreview);
    $('vaultIqdInput').addEventListener('input', updateVaultPreview);
    $('vaultForm').addEventListener('submit', (e) => {
      e.preventDefault();
      state.vault.usd = Math.max(0, parseFloat($('vaultUsdInput').value) || 0);
      state.vault.iqd = Math.max(0, parseFloat($('vaultIqdInput').value) || 0);
      saveState();
      renderAll();
      closeModal('vaultModal');
      showToast('تم تحديث رصيدك الموجود بالخزنة بنجاح');
    });

    // Quick buttons
    $('btnFabAdd').addEventListener('click', () => openNewTxModal('in', 'USD'));
    $('btnQuickSalary').addEventListener('click', () => {
      switchTab('salaries');
      openNewSalaryModal();
    });
    $('btnAddSalary').addEventListener('click', openNewSalaryModal);

    document.querySelectorAll('[data-open-tx]').forEach((btn) => {
      btn.addEventListener('click', () => openNewTxModal(btn.dataset.openTx, btn.dataset.currency));
    });

    // Close modals
    document.querySelectorAll('[data-close-modal]').forEach((btn) => {
      btn.addEventListener('click', () => closeModal(btn.dataset.closeModal));
    });
    document.querySelectorAll('.modal-overlay').forEach((overlay) => {
      overlay.addEventListener('click', (e) => {
        if (e.target === overlay) overlay.classList.remove('open');
      });
    });

    // General Tx Form controls
    $('segTypeIn').addEventListener('click', () => setFormType('in'));
    $('segTypeOut').addEventListener('click', () => setFormType('out'));
    $('segCurUsd').addEventListener('click', () => setFormCurrency('USD'));
    $('segCurIqd').addEventListener('click', () => setFormCurrency('IQD'));
    $('quickAmountsRow').addEventListener('click', (e) => {
      const chip = e.target.closest('[data-preset]');
      if (chip) $('txAmount').value = chip.dataset.preset;
    });

    $('txForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const amount = parseFloat($('txAmount').value);
      const title = $('txTitle').value.trim();
      if (!amount || amount <= 0) return showToast('يرجى إدخال مبلغ صحيح أكبر من صفر', true);
      if (!title) return showToast('يرجى إدخال البيان أو الاسم', true);

      const payload = {
        type: formType,
        currency: formCurrency,
        amount,
        title,
        whatsapp: $('txWhatsapp').value.trim(),
        category: $('txCategory').value,
        ref: $('txRef').value.trim() || nextRefNumber(),
        date: $('txDate').value,
        time: $('txTime').value,
        note: $('txNote').value.trim()
      };

      const existingId = $('txId').value;
      if (existingId) {
        const idx = state.transactions.findIndex((t) => t.id === existingId);
        if (idx !== -1) {
          state.transactions[idx] = { ...state.transactions[idx], ...payload, updatedAt: new Date().toISOString() };
          showToast('تم تعديل الحركة بنجاح');
        }
      } else {
        state.transactions.push({ id: generateId('tx'), ...payload, createdAt: new Date().toISOString() });
        state.seq += 1;
        showToast(formType === 'in' ? 'تم تسجيل حركة الداخل وإضافتها للخزنة' : 'تم تسجيل حركة الخارج وخصمها من الخزنة');
      }

      saveState();
      renderAll();
      closeModal('txModal');
    });

    // Salary Form controls
    $('segSalUsd').addEventListener('click', () => setSalCurrency('USD'));
    $('segSalIqd').addEventListener('click', () => setSalCurrency('IQD'));
    $('salQuickAmountsRow').addEventListener('click', (e) => {
      const chip = e.target.closest('[data-preset]');
      if (chip) $('salAmount').value = chip.dataset.preset;
    });

    $('salaryForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const amount = parseFloat($('salAmount').value);
      if (!amount || amount <= 0) return showToast('يرجى إدخال مبلغ الراتب', true);

      const payload = {
        currency: salCurrency,
        amount,
        salaryMonth: $('salMonth').value || currentMonthStr(),
        status: $('salStatus').value,
        date: $('salDate').value,
        time: $('salTime').value,
        ref: $('salRef').value.trim() || nextSalaryRefNumber(),
        note: $('salNote').value.trim()
      };

      const existingId = $('salId').value;
      if (existingId) {
        const idx = state.salaries.findIndex((s) => s.id === existingId);
        if (idx !== -1) {
          state.salaries[idx] = { ...state.salaries[idx], ...payload, updatedAt: new Date().toISOString() };
          showToast('تم تعديل سجل الراتب');
        }
      } else {
        state.salaries.push({ id: generateId('sal'), ...payload, createdAt: new Date().toISOString() });
        state.salSeq += 1;
        showToast(payload.status === 'delivered' ? 'تم تسليم الراتب وخصمه من الخزنة' : 'تم حفظ الراتب في قائمة الانتظار');
      }

      saveState();
      renderAll();
      closeModal('salaryModal');
    });

    // Click delegation on tx lists
    [$('recentTxList'), $('fullTxList')].forEach((container) => {
      container.addEventListener('click', (e) => {
        if (e.target.closest('[data-stop-prop]')) return;
        const item = e.target.closest('[data-item-id]');
        if (item) openDetailModal(item.dataset.itemKind, item.dataset.itemId);
      });
    });

    // Click delegation on salaries list
    $('salariesList').addEventListener('click', (e) => {
      const markBtn = e.target.closest('[data-mark-delivered]');
      if (markBtn) {
        const sal = state.salaries.find((s) => s.id === markBtn.dataset.markDelivered);
        if (!sal) return;
        sal.status = 'delivered';
        sal.date = todayDateStr();
        sal.time = nowTimeStr();
        saveState();
        renderAll();
        showToast(`تم تأكيد تسليم راتب ${sal.ref || ''} وخصمه من الخزنة`);
        return;
      }
      const editBtn = e.target.closest('[data-edit-salary]');
      if (editBtn) {
        const sal = state.salaries.find((s) => s.id === editBtn.dataset.editSalary);
        if (sal) openEditSalaryModal(sal);
        return;
      }
      const delBtn = e.target.closest('[data-delete-salary]');
      if (delBtn) {
        if (!confirm('هل أنت متأكد من حذف سجل الراتب؟')) return;
        state.salaries = state.salaries.filter((s) => s.id !== delBtn.dataset.deleteSalary);
        saveState();
        renderAll();
        showToast('تم حذف سجل الراتب');
      }
    });

    // Detail modal actions
    $('btnEditDetail').addEventListener('click', () => {
      if (!activeDetail) return;
      const { kind, id } = activeDetail;
      closeModal('detailModal');
      if (kind === 'salary') {
        const s = state.salaries.find((x) => x.id === id);
        if (s) openEditSalaryModal(s);
      } else {
        const tx = state.transactions.find((x) => x.id === id);
        if (tx) openEditTxModal(tx);
      }
    });

    $('btnDeleteDetail').addEventListener('click', () => {
      if (!activeDetail) return;
      if (!confirm('هل أنت متأكد من حذف هذا السجل؟')) return;
      if (activeDetail.kind === 'salary') {
        state.salaries = state.salaries.filter((x) => x.id !== activeDetail.id);
      } else {
        state.transactions = state.transactions.filter((x) => x.id !== activeDetail.id);
      }
      saveState();
      renderAll();
      closeModal('detailModal');
      showToast('تم الحذف بنجاح');
    });

    // Salary filters
    $('salarySearchInput').addEventListener('input', (e) => {
      salaryFilters.search = e.target.value;
      renderSalaries();
    });
    $('salaryStatusFilterRow').addEventListener('click', (e) => {
      const btn = e.target.closest('[data-sal-status]');
      if (!btn) return;
      salaryFilters.status = btn.dataset.salStatus;
      document.querySelectorAll('#salaryStatusFilterRow .chip').forEach((c) => c.classList.toggle('active', c === btn));
      renderSalaries();
    });
    $('salaryMonthFilter').addEventListener('change', (e) => {
      salaryFilters.month = e.target.value;
      renderSalaries();
    });

    // Ledger filters
    $('searchInput').addEventListener('input', (e) => { filters.search = e.target.value; renderLedger(); });
    $('typeFilterRow').addEventListener('click', (e) => {
      const btn = e.target.closest('[data-filter-type]');
      if (!btn) return;
      filters.type = btn.dataset.filterType;
      document.querySelectorAll('#typeFilterRow .chip').forEach((c) => c.classList.toggle('active', c === btn));
      renderLedger();
    });
    $('currencyFilterRow').addEventListener('click', (e) => {
      const btn = e.target.closest('[data-filter-currency]');
      if (!btn) return;
      filters.currency = btn.dataset.filterCurrency;
      document.querySelectorAll('#currencyFilterRow .chip').forEach((c) => c.classList.toggle('active', c === btn));
      renderLedger();
    });
    $('filterFrom').addEventListener('change', (e) => { filters.from = e.target.value; renderLedger(); });
    $('filterTo').addEventListener('change', (e) => { filters.to = e.target.value; renderLedger(); });
    $('btnResetFilters').addEventListener('click', () => {
      filters = { search: '', type: 'all', currency: 'all', from: '', to: '' };
      $('searchInput').value = '';
      $('filterFrom').value = '';
      $('filterTo').value = '';
      document.querySelectorAll('#typeFilterRow .chip').forEach((c, i) => c.classList.toggle('active', i === 0));
      document.querySelectorAll('#currencyFilterRow .chip').forEach((c, i) => c.classList.toggle('active', i === 0));
      renderLedger();
    });

    // Letterhead controls
    ['lhTitle', 'lhCurrency', 'lhRecipient', 'lhType'].forEach((id) => {
      $(id).addEventListener('input', renderLetterhead);
      $(id).addEventListener('change', renderLetterhead);
    });
    $('btnPrintLetterhead').addEventListener('click', () => { renderLetterhead(); window.print(); });
    $('btnExportCsv').addEventListener('click', exportCsv);

    // Settings
    $('googleClientId').addEventListener('input', (e) => {
      state.settings.googleClientId = e.target.value.trim();
      saveState();
    });
    $('settingLetterhead').addEventListener('input', (e) => {
      state.settings.letterhead = e.target.value || DEFAULT_LETTERHEAD;
      $('lhTitle').value = state.settings.letterhead;
      saveState();
      renderAll();
    });

    // Drive
    $('btnDriveConnect').addEventListener('click', async () => {
      try {
        $('btnDriveConnect').disabled = true;
        await DriveBackupService.requestToken(state.settings.googleClientId);
        updateDriveUI();
        showToast('تم الاتصال بحساب Google Drive بنجاح');
        refreshDriveBackups();
      } catch (err) {
        showToast(err.message, true);
      } finally {
        $('btnDriveConnect').disabled = false;
      }
    });
    $('btnDriveDisconnect').addEventListener('click', () => {
      DriveBackupService.signOut();
      $('driveBackupsContainer').innerHTML = '';
      updateDriveUI();
      showToast('تم فصل حساب Google Drive');
    });
    $('btnDriveUpload').addEventListener('click', async () => {
      try {
        $('btnDriveUpload').disabled = true;
        $('btnDriveUpload').textContent = 'جاري الرفع...';
        const uploaded = await DriveBackupService.uploadBackup(buildBackupPayload());
        state.settings.lastBackupAt = new Date().toISOString();
        state.settings.lastBackupSource = 'Google Drive';
        saveState();
        updateDriveUI();
        showToast(`تم رفع النسخة إلى كوكل درايف: ${uploaded.name}`);
        refreshDriveBackups();
      } catch (err) {
        showToast(err.message, true);
      } finally {
        $('btnDriveUpload').textContent = 'رفع نسخة الآن';
        $('btnDriveUpload').disabled = !DriveBackupService.isConnected();
      }
    });
    $('btnDriveList').addEventListener('click', refreshDriveBackups);
    $('driveBackupsContainer').addEventListener('click', async (e) => {
      const restoreBtn = e.target.closest('[data-restore-id]');
      if (restoreBtn) {
        if (!confirm('هل تريد استعادة هذه النسخة؟ سيتم استبدال البيانات الحالية.')) return;
        try {
          restoreBtn.disabled = true;
          restoreBtn.textContent = '...';
          const payload = await DriveBackupService.downloadBackup(restoreBtn.dataset.restoreId);
          applyBackupPayload(payload);
          showToast('تمت استعادة النسخة من كوكل درايف بنجاح');
        } catch (err) {
          showToast(err.message, true);
        } finally {
          restoreBtn.disabled = false;
          restoreBtn.textContent = 'استعادة';
        }
        return;
      }
      const delBtn = e.target.closest('[data-delete-drive-id]');
      if (delBtn) {
        if (!confirm('حذف هذه النسخة الاحتياطية من كوكل درايف؟')) return;
        try {
          await DriveBackupService.deleteBackup(delBtn.dataset.deleteDriveId);
          showToast('تم حذف النسخة من كوكل درايف');
          refreshDriveBackups();
        } catch (err) {
          showToast(err.message, true);
        }
      }
    });

    // Local JSON
    $('btnExportJson').addEventListener('click', exportLocalJson);
    $('importJsonInput').addEventListener('change', (e) => {
      const file = e.target.files?.[0];
      if (!file) return;
      const reader = new FileReader();
      reader.onload = () => {
        try {
          const payload = JSON.parse(String(reader.result));
          const count = (payload.transactions?.length || 0) + (payload.salaries?.length || 0);
          if (!confirm(`تم العثور على ${count} سجل. هل تريد استعادة هذه النسخة؟`)) return;
          applyBackupPayload(payload);
          showToast('تمت استعادة النسخة المحلية بنجاح');
        } catch (err) {
          showToast('تعذر قراءة الملف: ' + err.message, true);
        }
      };
      reader.readAsText(file, 'utf-8');
      e.target.value = '';
    });

    // PIN
    $('togglePinLock').addEventListener('change', (e) => {
      if (e.target.checked) {
        e.target.checked = false;
        showPinScreen('setup', 'اختر رمز دخول جديد مكوّن من 4 أرقام');
      } else {
        state.settings.pinEnabled = false;
        state.settings.pinHash = '';
        saveState();
        showToast('تم إيقاف رمز القفل');
      }
    });
    $('pinPad').addEventListener('click', (e) => {
      const key = e.target.closest('[data-pin]');
      if (key) handlePinDigit(key.dataset.pin);
    });

    // Daily 8:00 PM Summary controls
    $('toggleDailySummary').addEventListener('change', (e) => {
      state.settings.dailySummaryEnabled = e.target.checked;
      saveState();
      updateDailyNotifUI();
      showToast(e.target.checked ? 'تم تفعيل إشعار الملخص اليومي' : 'تم إيقاف إشعار الملخص اليومي');
    });
    $('dailySummaryTime').addEventListener('change', (e) => {
      state.settings.dailySummaryTime = e.target.value || '20:00';
      state.settings.lastDailySummaryDate = '';
      saveState();
      updateDailyNotifUI();
      showToast(`تم ضبط موعد الملخص اليومي الساعة ${formatTime12(state.settings.dailySummaryTime)}`);
    });
    $('btnEnableNotif').addEventListener('click', async () => {
      if (!('Notification' in window)) {
        showToast('المتصفح الحالي لا يدعم إشعارات النظام', true);
        return;
      }
      const res = await Notification.requestPermission();
      updateDailyNotifUI();
      if (res === 'granted') {
        showToast('تم تفعيل إشعارات الجهاز بنجاح');
      } else {
        showToast('لم يتم السماح بالإشعارات — سيظهر الملخص داخل التطبيق', true);
      }
    });
    $('btnPreviewDailySummary').addEventListener('click', () => {
      openDailySummaryModal(todayDateStr(), true);
    });

    // Demo & Reset
    $('btnSeedDemo').addEventListener('click', () => {
      seedSampleData(false);
      renderAll();
      showToast('تمت إضافة بيانات تجريبية');
    });
    $('btnClearAllData').addEventListener('click', () => {
      if (!confirm('تحذير: سيتم مسح الخزنة وجميع الحركات والرواتب. هل أنت متأكد؟')) return;
      state.vault = { usd: 0, iqd: 0 };
      state.transactions = [];
      state.salaries = [];
      state.seq = 1;
      state.salSeq = 1;
      saveState();
      renderAll();
      showToast('تم مسح جميع البيانات');
    });

    // PWA Install
    window.addEventListener('beforeinstallprompt', (e) => {
      e.preventDefault();
      deferredInstallPrompt = e;
      $('installBanner').classList.add('show');
    });
    $('btnInstallApp').addEventListener('click', async () => {
      if (!deferredInstallPrompt) return;
      deferredInstallPrompt.prompt();
      await deferredInstallPrompt.userChoice;
      deferredInstallPrompt = null;
      $('installBanner').classList.remove('show');
    });
    $('btnDismissInstall').addEventListener('click', () => {
      $('installBanner').classList.remove('show');
    });
  }

  // ---------- Init ----------
  function init() {
    const hadData = loadState();
    if (!hadData) {
      seedSampleData(true);
    }

    $('googleClientId').value = state.settings.googleClientId || '';
    $('settingLetterhead').value = state.settings.letterhead || DEFAULT_LETTERHEAD;
    $('lhTitle').value = state.settings.letterhead || DEFAULT_LETTERHEAD;
    $('togglePinLock').checked = Boolean(state.settings.pinEnabled && state.settings.pinHash);

    applyTheme(state.settings.theme);
    bindEvents();
    renderAll();
    updateDailyNotifUI();
    updateClock();
    setInterval(updateClock, 1000);
    setInterval(checkDailySummarySchedule, 15000);

    if (state.settings.pinEnabled && state.settings.pinHash) {
      showPinScreen('unlock', 'أدخل رمز الدخول المكوّن من 4 أرقام');
    } else {
      setTimeout(() => {
        if (window.location.hash === '#daily-summary') {
          openDailySummaryModal(todayDateStr(), false);
        } else {
          checkDailySummarySchedule();
        }
      }, 600);
    }

    if ('serviceWorker' in navigator) {
      navigator.serviceWorker.register('./sw.js').catch(() => {});
      navigator.serviceWorker.addEventListener('message', (event) => {
        if (event.data?.type === 'OPEN_DAILY_SUMMARY') {
          openDailySummaryModal(todayDateStr(), false);
        }
      });
    }
  }

  document.addEventListener('DOMContentLoaded', init);
})();
