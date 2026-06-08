// Open in any editor with vtsls + tailwindcss-language-server. Tests:
//   - vtsls: TSX support, hover, completion
//   - tailwindcss-language-server: completion on class names + hover shows
//     the resolved CSS (e.g. hover `rounded-lg` → border-radius: 0.5rem)
//   - biome: format-on-save (`className` lists get wrapped)

type ButtonProps = {
  label: string;
  variant?: "primary" | "ghost";
  onClick?: () => void;
};

export function Button({ label, variant = "primary", onClick }: ButtonProps) {
  const base =
    "inline-flex items-center justify-center rounded-lg px-4 py-2 text-sm font-medium transition-colors";
  const styles =
    variant === "primary"
      ? "bg-indigo-600 text-white hover:bg-indigo-500"
      : "bg-transparent text-indigo-600 hover:bg-indigo-50";

  return (
    <button type="button" onClick={onClick} className={`${base} ${styles}`}>
      {label}
    </button>
  );
}
