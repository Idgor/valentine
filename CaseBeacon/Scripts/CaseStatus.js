const text = node => (node?.innerText || '').trim()
const main = document.querySelector('main, #main, [role=main], .main-content') || document.body
const content = text(main)
if (submitted || manual || (send && document.caseStatusSent)) {
    const error = text(main.querySelector('[role=alert], .error, .errorMessage, .usa-error-message'))
    if (/invalid receipt number|receipt number (?:(?:you )?entered )?(is (not valid|invalid)|was not found|does not exist)|could not find (your|the) case|cannot find (your|the) case/i.test(error + '\n' + content)) {
        return {state: 'absent'}
    }
    if (/temporarily unavailable|technical difficulties|please try again later|system error/i.test(content)) return {state: 'unavailable'}
    const headings = main.querySelectorAll('.rows.text-center h1, .text-center h1, h1, h2, [role=heading]')
    for (const h of headings) {
        const title = text(h)
        if (!title || /case status online|check (your )?case status|related tools|^welcome|error|unavailable/i.test(title)) continue
        const p = h.nextElementSibling?.matches('p') ? h.nextElementSibling : h.parentElement?.querySelector('p')
        if (!p) continue
        const body = text(p)
        const numbers = body.match(/\b[a-zA-Z]{3}[\s-]?[\d*]{10}(?!\d)/g) || []
        if (numbers.some(n => n.toUpperCase().replace(/[\s-]/g, '') !== receipt)) continue
        if (!numbers.length && (!submitted || !h.closest('.rows.text-center, .case-status-result, #caseStatusResult, [data-testid="case-status-result"]'))) continue
        if (body && !/enter (a |your )?receipt number/i.test(body)) return {state:'result', title, body}
    }
    for (const paragraph of main.querySelectorAll('.conditionalLanding p, .caseStatusSection p, #caseStatusResult p')) {
        const body = text(paragraph)
        const numbers = body.match(/\b[a-zA-Z]{3}[\s-]?[\d*]{10}(?!\d)/g) || []
        if (paragraph.getClientRects().length && /^(on|as of) [a-z]+ \d{1,2}, \d{4}\b/i.test(body) &&
            numbers.length === 1 && numbers[0].toUpperCase().replace(/[\s-]/g, '') === receipt) {
            return {state: 'result', title: 'USCIS case update', body}
        }
    }
    return {state:'wait'}
}
const visible = node => node.getClientRects().length > 0 && getComputedStyle(node).visibility === 'visible'
const fields = Array.from(document.querySelectorAll('input')).filter(node =>
    ['text', 'tel'].includes(node.type) && visible(node) && !node.readOnly &&
    !node.closest('header, nav, [role=search]') && !node.matches('[autocomplete=username], [name=q]')
)
const receiptFields = fields.filter(field => {
    const labels = Array.from(field.labels || [], text)
    const ids = (field.getAttribute('aria-labelledby') || '').split(/\s+/)
    const hints = [field.id, field.name, field.placeholder, field.getAttribute('aria-label'), ...labels]
    for (const id of ids) hints.push(text(document.getElementById(id)))
    return /receipt|case[\s_-]*(number|num|no\b)/i.test(hints.join(' '))
})
const local = fields.filter(field => main.contains(field))
const statusForm = /case status/i.test(content) && /receipt number/i.test(content)
const input = receiptFields.length === 1 ? receiptFields[0] :
    !receiptFields.length && statusForm && local.length === 1 ? local[0] : null
if (!input || input.matches(':disabled')) return {state: 'fieldMissing'}
const form = input.form
const sameSite = address => new URL(address, location.href).origin === location.origin
if (form && !sameSite(form.action)) return {state: 'unavailable'}
const isCheck = node => {
    const labels = [text(node), node.value, node.title, node.alt, node.getAttribute('aria-label'), node.id]
    return node.name === 'initCaseSearch' || labels.some(label =>
        /^check(my|your)?(case)?status(btn|button)?$/i.test(String(label || '').replace(/[^a-z]/gi, ''))
    )
}
const actionSelector = 'button, input[type=submit], input[type=button], input[type=image], [role=button], .usa-button'
if (send && !document.caseStatusWatching) {
    document.caseStatusWatching = true
    document.addEventListener('click', event => {
        const action = event.target.closest(actionSelector)
        if (action && isCheck(action)) document.caseStatusSent = true
    }, true)
    form?.addEventListener('submit', () => { document.caseStatusSent = true }, true)
}
if (input.value !== receipt) {
    const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set
    setter.call(input, receipt)
    for (const event of ['input', 'change']) input.dispatchEvent(new Event(event, {bubbles: true}))
    return {state: 'filled'}
}
if (!send) return {state: 'filled'}
const section = input.closest('section, [role=group], .caseStatusSection')
const controls = Array.from(document.querySelectorAll(actionSelector)).filter(node => {
    if (!visible(node) || node.matches('[type=reset]') || node.closest('nav, [role=search]')) return false
    if (node.matches('a[href]') && !node.getAttribute('href').startsWith('#')) return false
    const owner = node.form || node.closest('form')
    if (owner) return owner === form
    return isCheck(node) && (section?.contains(node) || (main.contains(input) && main.contains(node)))
})
const checks = controls.filter(isCheck).filter(node =>
    !controls.some(other => other !== node && node.contains(other))
)
const candidates = checks.length ? checks : controls.filter(node =>
    form && node.form === form && node.type === 'submit' && /^(submit|search)?$/i.test(text(node) || node.value || '')
)
if (!candidates.length) return {state: 'buttonMissing'}
if (candidates.length !== 1) return {state: 'buttonAmbiguous'}
const submit = candidates[0]
if (submit.closest(':disabled, [aria-disabled=true], [inert]') || !input.validity.valid) return {state: 'buttonDisabled'}
if (submit.hasAttribute('formaction') && !sameSite(submit.formAction)) return {state: 'unavailable'}
document.caseStatusSent = true
submit.click()
return {state: 'sent'}
