const notice = document.title + '\n' + (document.body?.innerText || '').slice(0, 1800)
if (/sorry,? you have been blocked|access denied|request blocked|you do not have permission to access|error 1020/i.test(notice)) {
    return {state: 'blocked'}
}
const challengeFrames = 'iframe[src*="challenges.cloudflare.com"], iframe[src*="recaptcha"][title], iframe[src*="hcaptcha"]'
const verification = document.querySelector('#challenge-form, #challenge-running') ||
    Array.from(document.querySelectorAll(challengeFrames)).some(frame => {
        const rect = frame.getBoundingClientRect()
        return rect.width > 0 && rect.height > 0 && getComputedStyle(frame).visibility !== 'hidden'
    })
if (verification || /verify (you are|that you are) human|complete the captcha|just a moment/i.test(notice)) {
    return {state: 'challenge'}
}
if (httpStatus === 403 || httpStatus === 401 || /attention required|403 forbidden/i.test(document.title)) {
    return {state: 'blocked'}
}
if (httpStatus >= 400) return {state: 'unavailable'}
