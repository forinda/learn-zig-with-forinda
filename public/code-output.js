// Marks output blocks (```text) that hold a compiler error, so the page shows them as one (src/styles/docs.css,
// .compiler-error): Zig's errors start a line with `error:` or `file:line:column: error:`. Without JavaScript they
// stay plain output. A MutationObserver covers pages swapped in by fragment navigation. Remove when a fence can
// carry its kind: https://github.com/forinda/clarusjs/issues/1191
const ERROR = /(^|\n)(\S+:\d+:\d+: )?error: /

function mark() {
  for (const block of document.querySelectorAll('div.code-block.language-text:not([data-output])')) {
    block.setAttribute('data-output', '')
    if (ERROR.test(block.querySelector('code')?.textContent ?? '')) block.classList.add('compiler-error')
  }
}

mark()
new MutationObserver(mark).observe(document.body, { childList: true, subtree: true })
