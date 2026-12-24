(() => {
    if (document.querySelector('#challenge-form, #challenge-running, iframe[src*="challenges.cloudflare.com"]') ||
        /just a moment|verify (?:you are|that you are) human|security check/i.test(document.title)) {
        return {verification: true};
    }
    const page = document.documentElement.cloneNode(true);
    page.querySelectorAll('script, style, iframe, form, input, textarea, noscript').forEach(node => {
        node.remove();
    });
    return {html: page.outerHTML};
})();
