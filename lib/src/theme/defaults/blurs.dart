/// Tailwind's blur scale, in logical pixels of Gaussian standard deviation,
/// which is what the CSS `blur()` argument is. `DEFAULT` is a bare
/// `backdrop-blur`.
const Map<String, double> blurs = {
  'none': 0,
  'xs': 4,
  'sm': 8,
  'DEFAULT': 8,
  'md': 12,
  'lg': 16,
  'xl': 24,
  '2xl': 40,
  '3xl': 64,
};
