// Minimal tailwind config so tailwindcss-language-server activates on
// `*.tsx` and gives class-name completion / hover.
/** @type {import('tailwindcss').Config} */
export default {
  content: ["./**/*.{ts,tsx,js,jsx}"],
  theme: { extend: {} },
  plugins: [],
};
