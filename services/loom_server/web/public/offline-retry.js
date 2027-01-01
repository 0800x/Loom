// Reload the original navigation so the chat fragment stays in this tab.
// Never copy the target to a query string, the network or Cache Storage.
if (location.pathname === '/web/') {
  document.querySelector('main a').addEventListener('click', event => {
    event.preventDefault();
    location.reload();
  });
}
