const money = value => new Intl.NumberFormat('en-IN', { style: 'currency', currency: 'INR' }).format(value);
const dialog = document.getElementById('transfer-dialog');
const notice = document.getElementById('notice');
let csrf;
let activities = [];
let page = 0;
let requestKey;
let lastPayload;

async function api(url, options = {}) {
    const response = await fetch(url, options);
    if (response.status === 401) { location.href = '/login.html'; throw new Error('Please sign in again.'); }
    if (!response.ok) {
        const detail = await response.json().catch(() => ({}));
        throw new Error(detail.message || detail.detail || 'The request failed. Please try again.');
    }
    return response.json();
}

function renderActivity() {
    const filter = document.getElementById('account-filter').value;
    const items = activities.filter(item => filter === 'all' || item.account === filter);
    const rows = items.slice(page * 6, page * 6 + 6);
    const body = document.getElementById('transactions');
    body.replaceChildren();
    for (const item of rows) {
        const row = document.createElement('tr');
        const values = [item.description, item.account === 'everyday' ? 'Everyday' : 'Savings',
            new Date(item.date).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' }),
            (item.amount > 0 ? '+' : '') + money(item.amount)];
        values.forEach((value, index) => {
            const cell = document.createElement('td');
            cell.textContent = value;
            if (index === 0) cell.className = 'description';
            if (index === 3) cell.className = item.amount > 0 ? 'right credit' : 'right';
            row.append(cell);
        });
        body.append(row);
    }
    document.getElementById('result-count').textContent = items.length ? `${page * 6 + 1}–${page * 6 + rows.length} of ${items.length} entries` : 'No transactions yet';
    document.getElementById('previous').disabled = page === 0;
    document.getElementById('next').disabled = (page + 1) * 6 >= items.length;
}

async function refresh() {
    const data = await api('/api/dashboard');
    let total = 0;
    for (const account of data.accounts) {
        document.getElementById(account.id).textContent = money(account.balance);
        total += Number(account.balance);
    }
    document.getElementById('total').textContent = money(total);
    activities = data.activity;
    renderActivity();
}

document.querySelectorAll('[data-open-transfer]').forEach(button => button.addEventListener('click', () => {
    document.getElementById('transfer-message').textContent = '';
    dialog.showModal();
}));
document.getElementById('close-dialog').addEventListener('click', () => dialog.close());
document.getElementById('account-filter').addEventListener('change', () => { page = 0; renderActivity(); });
document.getElementById('previous').addEventListener('click', () => { page--; renderActivity(); });
document.getElementById('next').addEventListener('click', () => { page++; renderActivity(); });
document.getElementById('source').addEventListener('change', event => {
    document.getElementById('destination').value = event.target.value === 'everyday' ? 'savings' : 'everyday';
});

document.getElementById('transfer-form').addEventListener('submit', async event => {
    event.preventDefault();
    const button = document.getElementById('send-transfer');
    const message = document.getElementById('transfer-message');
    const payload = JSON.stringify({ source: document.getElementById('source').value,
        destination: document.getElementById('destination').value, amount: document.getElementById('amount').value });
    if (payload !== lastPayload) {
        const bytes = crypto.getRandomValues(new Uint8Array(16));
        requestKey = Array.from(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
        lastPayload = payload;
    }
    button.disabled = true;
    message.textContent = 'Processing transfer…';
    try {
        csrf = await api('/csrf');
        await api('/api/transfers', { method: 'POST', headers: { 'Content-Type': 'application/json',
            [csrf.headerName]: csrf.token, 'Idempotency-Key': requestKey }, body: payload });
        dialog.close();
        event.target.reset();
        lastPayload = null;
        notice.textContent = 'Transfer complete. Your demo balances have been updated.';
        page = 0;
        await refresh();
    } catch (error) {
        message.textContent = error.message;
        if (!dialog.open) notice.textContent = 'Transfer completed. Refresh the page to load the latest balances.';
    } finally {
        button.disabled = false;
    }
});

async function initialize() {
    try {
        csrf = await api('/csrf');
        const logout = document.getElementById('logout-csrf');
        logout.name = csrf.parameterName;
        logout.value = csrf.token;
        await refresh();
    } catch (error) { notice.textContent = error.message; }
}
initialize();
