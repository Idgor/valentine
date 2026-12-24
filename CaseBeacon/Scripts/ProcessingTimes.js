const main = document.querySelector('main, [role="main"], #main') || document.body
const read = node => (node?.innerText || '').trim()
const controls = Array.from(main.querySelectorAll('select'))
const find = pattern => controls.find(node => {
    const label = Array.from(node.labels || []).map(read).join(' ')
    return pattern.test([node.id, node.name, node.getAttribute('aria-label'), label].join(' '))
})
const fields = [find(/form(?!.*(?:categor|type|office))/i), find(/categor|subtype|form[-_ ]?type/i), find(/office|center|centre/i)]
const rows = []
for (const [index, field] of fields.entries()) {
    if (!field || field.disabled) return {state: 'loading'}
    const options = Array.from(field.options).filter(option => !option.disabled && option.value && !/^(select|choose|please select|--)/i.test(option.text.trim()))
    if (!options.length) return {state: 'loading'}
    rows.push(options.map(option => ({key: option.value, title: option.text.trim()})))
    if (!selection[index]) return {state: 'pick', rows}
    if (!options.some(option => option.value === selection[index])) return {state: 'missing'}
    if (field.value !== selection[index]) {
        if (requested) return {state: 'unavailable'}
        field.value = selection[index]
        field.dispatchEvent(new Event('input', {bubbles: true}))
        field.dispatchEvent(new Event('change', {bubbles: true}))
        return {state: 'loading'}
    }
}

const panels = () => Array.from(main.querySelectorAll('[id*="result" i], [class*="result" i], [data-testid*="result" i], [role="status"], [role="alert"], [aria-live]'))
    .filter(node => node.getClientRects().length && node.getAttribute('aria-busy') !== 'true')
    .map(read).filter(Boolean)
const ticket = Symbol.for('casebeacon.processing')
const key = JSON.stringify(selection)
if (!requested) {
    const button = Array.from(main.querySelectorAll('button, input[type="submit"]')).find(b => /(?:get|check|show) processing time/i.test(read(b) || b.value))
    if (!button || button.disabled || new Set(fields).size !== 3) return {state: 'loading'}
    const job = {key, previous: panels()}
    window[ticket] = job
    const original = window.fetch
    const restore = () => {
        if (window.fetch === observe) window.fetch = original
    }
    function observe(...args) {
        const pending = original.apply(this, args)
        const url = new URL(args[0]?.url ?? args[0], location.href)
        if (url.origin !== location.origin || !url.pathname.startsWith('/processing-times')) return pending
        if ((args[1]?.method ?? args[0]?.method ?? 'GET').toUpperCase() !== 'POST') return pending
        pending.then(async response => {
            if (!response.ok || response.redirected || job !== window[ticket] || 'report' in job) return
            const type = response.headers.get('content-type') || ''
            if (!/application\/json|text\/x-component/i.test(type)) return
            const raw = await response.clone().text()
            const frames = /application\/json/i.test(type) ? [raw] : raw.split('\n')
            for (const frame of frames) {
                if (!frame.includes('"processingTime"')) continue
                let entry
                try {
                    entry = JSON.parse(frame.replace(/^[a-f\d]+:/i, ''))
                } catch {
                    continue
                }
                const data = entry?.data?.data ?? entry?.data ?? entry
                if (data && Object.hasOwn(data, 'processingTime')) {
                    job.report = data.processingTime
                    restore()
                    break
                }
            }
        }).catch(() => {})
        return pending
    }
    window.fetch = observe
    setTimeout(restore, 8000)
    button.click()
    return {state: 'requested'}
}
const job = window[ticket]
if (job?.key !== key) return {state: 'unavailable'}
const report = job.report
if (report === null) return {state: 'missing'}
if (report) {
    const part = report.subtypes?.length === 1 ? report.subtypes[0] : null
    const range = report.range?.length ? report.range : part?.range
    if (Array.isArray(range) && range.length && range.length <= 2) {
        const valid = range.every(p => Number.isFinite(p?.value) && p.value >= 0 && /^(days?|weeks?|months?|years?)$/i.test(p.unit))
        if (valid) {
            const value = range.map(p => `${p.value} ${p.unit}`).join(' – ')
            const date = report.publicationDate || part?.publicationDate
            return {state: 'result', selection, value, date: typeof date === 'string' ? date : ''}
        }
    }
}
for (const panel of panels()) {
    if (job.previous.includes(panel) || panel.length > 700) continue
    if (/no processing time|no data available|processing times? (?:is|are) not available/i.test(panel)) return {state: 'missing'}
    if (!/processing time|cases are completed within/i.test(panel) || /example|inquiry|prior to/i.test(panel)) continue
    const periods = panel.match(/\b\d+(?:\.\d+)?(?:\s*(?:–|-|to)\s*\d+(?:\.\d+)?)?\s*(?:months?|weeks?|days?|years?)\b/gi)
    if (periods?.length !== 1) continue
    const date = panel.match(/(?:published|publication date|data as of)\s*:?\s*([A-Za-z]+\s+\d{1,2},?\s+\d{4}|\d{1,2}\/\d{1,2}\/\d{4})/i)
    return {state: 'result', selection, value: periods[0], date: date?.[1] || ''}
}
return {state: 'loading'}
