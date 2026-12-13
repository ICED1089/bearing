const api = globalThis.browser ?? chrome
const fmt = s => s >= 3600 ? `${Math.floor(s / 3600)}h ${Math.round(s / 60) % 60}m` : `${Math.round(s / 60)}m`
const clock = t => new Date(t).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' })
async function show(s) {
  const { time = {}, alwaysShorts } = await api.storage.local.get(['time', 'alwaysShorts'])
  document.getElementById('status').textContent = s.active ? `Focusing${s.until ? ' until ' + clock(s.until) : ''}. Distractions are blocked.` : 'Not focusing. Start a session here or in Bearing.'
  const a = document.getElementById('actions'); a.innerHTML = ''
  const btn = (t, m, cls) => { const b = document.createElement('button'); b.textContent = t; if (cls) b.className = cls; b.onclick = () => api.runtime.sendMessage(m).then(show); a.append(b) }
  if (s.active && s.from === 'timer') btn('Stop', { stop: 1 }, 'ghost')
  else if (!s.active) { btn('Focus 25 min', { start: 25 }); btn('50 min', { start: 50 }, 'ghost') }
  document.getElementById('shorts').checked = !!alwaysShorts
  const today = time[new Date().toLocaleDateString('sv')] || {}, rows = Object.entries(today).sort((x, y) => y[1] - x[1]).slice(0, 6)
  document.getElementById('today').innerHTML = rows.length ? rows.map(([d, v]) => `<div class="row"><span>${d}</span><span class="mute">${fmt(v)}</span></div>`).join('') : '<div class="mute">None yet. Nice.</div>'
  const week = Object.entries(time).filter(([k]) => Date.now() - new Date(k) < 7 * 864e5).reduce((n, [, o]) => n + Object.values(o).reduce((a, b) => a + b, 0), 0)
  document.getElementById('week').textContent = `${fmt(week)} in the last 7 days`
}
document.getElementById('shorts').onchange = e => api.runtime.sendMessage({ alwaysShorts: e.target.checked }).then(show)
api.runtime.sendMessage({}).then(show)
