const http = require('node:http');

// VidFast reports playback only to pages with a web address, and watchly:// is not one. This page sits between the two:
// it is served from this computer, holds the video frame, and passes the reports on.
const PAGE = `<!DOCTYPE html>
<html lang="en">
<title>Player</title>
<style>html, body, iframe { width: 100%; height: 100%; margin: 0; border: 0; background: #000; overflow: hidden; display: block }</style>
<iframe title="VidFast" allow="autoplay; fullscreen; encrypted-media; picture-in-picture" allowfullscreen></iframe>
<script>
  const frame = document.querySelector('iframe');
  const path = location.search.slice(1);
  if (/^[/](tv|movie)[/]\\d+/.test(path)) frame.src = 'https://vidfast.vc' + path + location.hash;
  addEventListener('message', (event) => {
    if (event.source === frame.contentWindow) parent.postMessage(event.data, 'watchly://app');
    else if (event.source === parent && event.origin === 'watchly://app') frame.contentWindow.postMessage(event.data, 'https://vidfast.vc');
  });
</script>
</html>`;

/// Resolves with the address of the page. The port is free to change on every start.
module.exports = function servePlayerFrame() {
  const server = http.createServer((_request, response) => {
    response.writeHead(200, {
      'Content-Type': 'text/html',
      'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; frame-src https://vidfast.vc https://*.vidfast.vc",
    });
    response.end(PAGE);
  });
  return new Promise((resolve, reject) => {
    server.on('error', reject);
    server.listen(0, '127.0.0.1', () => resolve(`http://127.0.0.1:${server.address().port}/?`));
  });
};
