// Minimal ambient JSX declaration so that `Component.tsx` type-checks
// without pulling in `@types/react` (and without forcing an `npm install`
// step on apprentices). vtsls / tsc both consume this file as part of the
// project (it's matched by tsconfig's `include`).
//
// The runtime never executes — `tsconfig.json` sets `"jsx": "preserve"`
// and `"noEmit": true`. We only care that the editor accepts `<button …>`
// as valid JSX so the tailwindcss-language-server demo on `className` works.
declare namespace JSX {
  interface IntrinsicElements {
    // Any tag name → an attribute bag. Sufficient for the demo; not a
    // real type system for HTML elements.
    [tag: string]: Record<string, unknown> & { children?: unknown };
  }
  interface Element {}
  interface ElementClass {}
  interface ElementAttributesProperty {}
}
