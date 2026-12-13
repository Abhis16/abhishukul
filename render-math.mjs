import { readFileSync, writeFileSync } from "node:fs";
import renderMathInElement from "katex/contrib/auto-render";
import { parseHTML } from "linkedom";

const page = process.argv[2];
const { document, Node } = parseHTML(readFileSync(page, "utf8"));
// Give KaTeX's auto-render extension the DOM it normally gets from the browser.
Object.assign(globalThis, { document, Node });
renderMathInElement(document.querySelector("article"), {
  errorCallback(message, error) {
    throw new Error(message, { cause: error });
  },
});
writeFileSync(page, document.toString());
