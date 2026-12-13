// The 404 page's Search button focuses the search box. It is a file, not an onclick attribute,
// so the page's Content-Security-Policy needs no inline script.
document.querySelectorAll('[data-focus-search]').forEach((button) => {
  button.addEventListener('click', (event) => {
    event.preventDefault();
    const input = document.querySelector('.td-search__input');
    if (input) {
      input.focus();
    }
  });
});
