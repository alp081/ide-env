// Open in any editor with vtsls configured. Tests:
//   - vtsls: hover, completion, jump-to-def, type narrowing
//   - biome: format-on-save, lint (`noUnusedVariables` etc.)

type Editor = {
  name: string;
  lsps: readonly string[];
};

const editors: readonly Editor[] = [
  { name: "vscode", lsps: ["vtsls", "rust-analyzer"] },
  { name: "neovim", lsps: ["vtsls", "rust_analyzer", "basedpyright"] },
  { name: "helix", lsps: ["vtsls", "rust-analyzer", "basedpyright"] },
] as const;

function describe(editor: Editor): string {
  return `${editor.name} drives ${editor.lsps.length} LSP(s)`;
}

// biome / tsc should both flag this — `unusedHelper` is never referenced.
function unusedHelper(value: string): string {
  return value.toUpperCase();
}

// Type-narrowing should make `e.lsps[0]` known to be `string | undefined`
// thanks to `noUncheckedIndexedAccess` in tsconfig.json.
for (const e of editors) {
  const first = e.lsps[0] ?? "<none>";
  console.log(`${describe(e)} — first: ${first}`);
}
