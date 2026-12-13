// Sets the color theme before the first paint, from the visitor's stored choice or the system
// preference. Docsy inlines this script in the head; it is a file here so the page's
// Content-Security-Policy needs no inline script.
(function () {
  const themeKey = 'td-color-theme';
  const storedTheme = localStorage.getItem(themeKey);
  let theme = storedTheme || (window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');

  if (theme === 'auto') {
    theme = window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }

  document.documentElement.setAttribute('data-bs-theme', theme);
})();
