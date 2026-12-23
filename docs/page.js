const form = document.querySelector('.try')
const task = document.querySelector('[data-task]')
const full = document.querySelector('[data-full]')
const short = document.querySelector('[data-short]')
const threeDays = 72 * 3600

const join = parts => parts.filter(([value], index) => value || !index).map(([value, unit]) => value + unit).join(' ')

function longText(total) {
  const [hours, minutes, seconds] = [Math.floor(total / 3600), Math.floor(total / 60) % 60, total % 60]
  if (total >= threeDays) return `${Math.floor(hours / 24)}d ${hours % 24}h ${minutes}m`
  if (hours) return `${hours}h ${minutes}m ${seconds}s`
  return minutes ? `${minutes}m ${seconds}s` : `${seconds}s`
}

function shortText(total) {
  if (total < 60) return `${total}s`
  const minutes = Math.ceil(total / 60)
  if (minutes * 60 >= threeDays) return join([[Math.floor(minutes / 1440), 'd'], [Math.floor(minutes / 60) % 24, 'h']])
  return minutes < 60 ? `${minutes}m` : join([[Math.floor(minutes / 60), 'h'], [minutes % 60, 'm']])
}

function localValue(date) {
  return new Date(date - date.getTimezoneOffset() * 60000).toISOString().slice(0, 16)
}

function show() {
  const due = new Date(form.due.value)
  const left = Math.ceil((due - Date.now()) / 1000)
  task.textContent = form.task.value.trim() || 'Your task'
  document.body.dataset.color = form.color.value
  if (Number.isNaN(left)) {
    full.textContent = 'Pick a time'
    short.textContent = 'Deadline'
  } else {
    full.textContent = left > 0 ? longText(left) : 'Time is up'
    short.textContent = left > 0 ? shortText(left) : 'Done'
  }
}

const tomorrow = new Date()
tomorrow.setDate(tomorrow.getDate() + 1)
tomorrow.setHours(18, 0, 0, 0)
form.due.value = localValue(tomorrow)
form.due.min = localValue(new Date())
form.due.max = '9999-12-31T23:59'
form.addEventListener('input', show)
form.addEventListener('submit', event => event.preventDefault())
show()
setInterval(show, 1000)

const copy = document.querySelector('.copy')
copy.addEventListener('click', async () => {
  try {
    await navigator.clipboard.writeText(document.querySelector('.code code').textContent)
    copy.textContent = 'Copied'
  } catch {
    getSelection().selectAllChildren(document.querySelector('.code code'))
    copy.textContent = 'Press Cmd C'
  }
  setTimeout(() => { copy.textContent = 'Copy' }, 2000)
})
